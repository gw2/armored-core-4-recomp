#!/usr/bin/env python3
"""Checks a running matchmaking server end to end, through the address players use:
    python -I check_server.py https://mygame.duckdns.org
    python -I check_server.py https://192.168.1.20 --fingerprint "AB12 CD34 ..."      (a server with a self-signed certificate)
The certificate is checked with the system's trusted authorities, as the game does (--cafile adds another, for tests). There is no
check over plain HTTP: the games do not use it.
It signs up two test pilots (CheckHost, CheckJoin), lists, joins and reports a match for each game, and reads the leaderboard
and a pilot page. Their results stay in the server's rankings: run it against a test database, or expect the two names there.
"""
import argparse, hashlib, http.client, json, ssl, sys, urllib.error, urllib.request


def pinned(expected):
    """HTTPS to a server with this fingerprint and no other: checked before anything is sent."""
    ctx = ssl.create_default_context()
    ctx.check_hostname, ctx.verify_mode = False, ssl.CERT_NONE

    class Connection(http.client.HTTPSConnection):
        def connect(self):
            super().connect()
            seen = hashlib.sha256(self.sock.getpeercert(True)).hexdigest()
            if seen != expected:
                self.close()
                raise OSError("the server has another certificate: " + seen.upper())

    class Handler(urllib.request.HTTPSHandler):
        def https_open(self, req):
            return self.do_open(lambda host, **k: Connection(host, context=ctx, timeout=k.get("timeout")), req)
    return Handler()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("base", help="the server's address, with https://")
    ap.add_argument("--fingerprint", help="the fingerprint of the server's self-signed certificate")
    ap.add_argument("--cafile", help="also trust this certificate authority (a test proxy's own)")
    a = ap.parse_args()
    base = a.base.rstrip("/")
    if not base.startswith("https://"):
        ap.error("the address must begin with https://")
    if a.fingerprint:
        https = pinned(a.fingerprint.replace(" ", "").replace(":", "").lower())
    else:
        https = urllib.request.HTTPSHandler(context=ssl.create_default_context(cafile=a.cafile))
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), https)

    def call(method, path, body=None, key=None):
        if method == "POST" and path in ("/v1/matches", "/v1/relay") and isinstance(body, dict):
            body = dict(body, sealed=2)
        req = urllib.request.Request(base + path, method=method, data=json.dumps(body).encode() if body is not None else None)
        if key:
            req.add_header("X-Key", key)
        try:
            with opener.open(req, timeout=10) as r:
                return r.status, json.load(r)
        except urllib.error.HTTPError as e:
            with e:
                return e.code, json.load(e)

    try:
        assert call("GET", "/v1/health") == (200, {"ok": True}), "health"
        host = call("POST", "/v1/players", {"name": "CheckHost"})[1]["key"]
        join = call("POST", "/v1/players", {"name": "CheckJoin"})[1]["key"]
        for game in ("ac4", "acfa"):
            m = call("POST", "/v1/matches", {"port": 5003, "version": "1", "game": game}, host)[1]["id"]
            listed = [x for x in call("GET", "/v1/matches?version=1&game=" + game, key=join)[1] if x["id"] == m]
            assert listed, "the match is not listed"
            assert call("POST", "/v1/matches/%s/join" % m, None, join)[0] == 200, "join"
            call("POST", "/v1/matches/%s/result" % m, {"outcome": "win"}, host)
            status = call("POST", "/v1/matches/%s/result" % m, {"outcome": "loss"}, join)[1].get("status")
            assert status == "counted", "result: %s" % status
            assert any(r["name"] == "CheckHost" for r in call("GET", "/v1/leaderboard?limit=100&game=" + game)[1]), "leaderboard"
            assert call("GET", "/v1/pilots/CheckJoin?game=" + game)[0] == 200, "pilot page"
            print("%s: listed, joined, result counted, on the leaderboard; the host was seen as %s" % (game, listed[0]["host"]))
    except (OSError, AssertionError, KeyError, ValueError) as e:
        print("FAILED:", e)
        return 1
    print("OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
