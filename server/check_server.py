#!/usr/bin/env python3
"""Checks a running matchmaking server end to end, through the address players use:
    python -I check_server.py https://your.domain.example
    python -I check_server.py http://192.168.1.20:8080
An https:// address is checked with the system's trusted authorities, as the game does (--cafile adds another, for tests).
It signs up two test pilots (CheckHost, CheckJoin), lists, joins and reports a match for each game, and reads the leaderboard
and a pilot page. Their results stay in the server's rankings: run it against a test database, or expect the two names there.
"""
import argparse, json, ssl, sys, urllib.error, urllib.request


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("base", help="the server's address, with http:// or https://")
    ap.add_argument("--cafile", help="also trust this certificate authority (a test proxy's own)")
    a = ap.parse_args()
    base = a.base.rstrip("/")
    ctx = ssl.create_default_context(cafile=a.cafile) if a.cafile else ssl.create_default_context()
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), urllib.request.HTTPSHandler(context=ctx))

    def call(method, path, body=None, key=None):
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
