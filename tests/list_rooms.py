"""Matches on the running matchmaking server's list, for tests of the CUSTOM MATCH list (tests\\ac4_match_list_test.ps1): nobody plays in them.
    python -I tests/list_rooms.py <address> <file>
<file> holds how many there shall be (0 to 2; a third is the host copy's: the server takes three from one address). They come and go as the file
changes, and all go when it says 0 or is gone: then this ends. The first says its host's ping is 9999 ms, the most there is, and its host has the widest name a pilot can have; the second says none, as an older
game. They are listed by pilots of this test's own, kept in work/hostile_pilots.json with the hostile client's."""
import http.client, json, os, ssl, sys, time

host, wanted = sys.argv[1:3]
kept = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "work", "hostile_pilots.json")


def ask(method, path, body=None, key=None):
    c = http.client.HTTPSConnection(host, 443, context=ssl.create_default_context(), timeout=15)
    try:
        c.request(method, path, None if body is None else json.dumps(body).encode(), {"X-Key": key} if key else {})
        r = c.getresponse()
        return r.status, json.loads(r.read())
    finally:
        c.close()


pilots = json.load(open(kept)) if os.path.exists(kept) else {}
mine = pilots.setdefault(host + ":443", {})


def pilot(name):
    key = mine.get(name)
    if not key or ask("GET", "/v1/matches", None, key)[0] == 401:
        code, r = ask("POST", "/v1/players", {"name": name})
        if code != 201:
            sys.exit("no pilot to list matches with: %s %s" % (code, r))
        key = mine[name] = r["key"]
        json.dump(pilots, open(kept, "w"))
    return key


keys = [pilot("W" * 24), pilot("HostileOne")]
rooms, beat, end = [], time.monotonic(), time.monotonic() + 900
try:
    while time.monotonic() < end:
        try:
            n = int(open(wanted).read().strip() or 0)
        except (OSError, ValueError):
            n = 0
        while len(rooms) < n:
            code, r = ask("POST", "/v1/matches", dict({"port": 5003, "version": "5", "max_players": 2, "relay": True, "sealed": 2}, **({} if rooms else {"host_ping": 9999})), keys[len(rooms)])
            if code != 201:
                sys.exit("not listed: %s %s" % (code, r))
            rooms.append(r["id"])
            print("listed", r["id"], flush=True)
        while len(rooms) > n:
            ask("DELETE", "/v1/matches/" + rooms[-1], None, keys[len(rooms) - 1])
            print("removed", rooms.pop(), flush=True)
        if not n:
            break
        if time.monotonic() - beat > 20:
            beat = time.monotonic()
            for x, key in zip(rooms, keys):
                ask("PUT", "/v1/matches/" + x, {}, key)
        time.sleep(0.2)
finally:
    for x, key in zip(rooms, keys):
        ask("DELETE", "/v1/matches/" + x, None, key)
