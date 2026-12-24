"""Ten pilots with a ranked match each, for the tests of LEADERBOARDS: a ranking has to be longer than the eight rows its screen shows.
    python -I tests/https/board_pilots.py <address> [ac4|acfa]      (tools/run_tests.ps1 runs it before those tests)
They are put together by the server's queue as any players are, under a version of their own, so no player ever meets one; one of the
matches is a draw. Signed up once and kept (work/board_pilots.json), they play only when they are not on that ranking. They stay there
until they are taken out of the server's database: they are called Board1 to Board10."""
import http.client, json, os, ssl, sys, time

host, game = sys.argv[1], (sys.argv[2:] or ["ac4"])[0]
NAMES = ["Board%d" % i for i in range(1, 11)]
KEPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "work", "board_pilots.json")


def ask(method, path, body=None, key=None):
    time.sleep(0.3)     # (the server takes 240 requests a minute)
    c = http.client.HTTPSConnection(host, 443, context=ssl.create_default_context(), timeout=15)
    c.request(method, path, None if body is None else json.dumps(body).encode(), {"X-Key": key} if key else {})
    r = c.getresponse()
    data = json.loads(r.read())
    if r.status >= 400:
        sys.exit("%s %s: %d %s" % (method, path, r.status, data))
    return data


there = {p["name"] for p in ask("GET", "/v1/leaderboard?limit=200&board=duel&game=" + game)}
if set(NAMES) <= there:
    print("the ranking has them already")
    sys.exit(0)
kept = json.load(open(KEPT)) if os.path.exists(KEPT) else {}
keys = kept.setdefault(host, {})
for n in NAMES:
    if n not in keys:
        new = ask("POST", "/v1/players", {"name": n})
        if new["name"] != n:
            sys.exit("%s is somebody else's name on that server: its key is in another copy of work/board_pilots.json, or `ac4_admin.py new-key %s` gives a new one" % (n, n))
        keys[n] = new["key"]
        os.makedirs(os.path.dirname(KEPT), exist_ok=True)
        with open(KEPT, "w") as f:
            json.dump(kept, f)
for i in range(0, 10, 2):
    if {NAMES[i], NAMES[i + 1]} <= there:
        continue
    want = {"game": game, "version": "board", "sealed": 2}
    ticket = {n: ask("POST", "/v1/ranked", dict(want, size=2), keys[n])["ticket"] for n in NAMES[i:i + 2]}
    state = lambda n: ask("GET", "/v1/ranked/" + ticket[n], None, keys[n])
    end = time.monotonic() + 60
    while True:
        states = {n: state(n)["state"] for n in ticket}
        hosts = [n for n in ticket if states[n] == "host"]
        if hosts:
            break
        if time.monotonic() > end:
            sys.exit("the server does not put them together: %s" % states)
        time.sleep(1)
    m = ask("POST", "/v1/matches", dict(want, port=5003, relay=True, max_players=2, ranked=ticket[hosts[0]]), keys[hosts[0]])["id"]
    other, = [n for n in ticket if n != hosts[0]]
    ask("POST", "/v1/matches/%s/join" % m, None, keys[other])
    outcomes = ("draw", "draw") if i == 4 else ("win", "loss")
    for n, o in zip(NAMES[i:i + 2], outcomes):
        said = ask("POST", "/v1/matches/%s/result" % m, {"outcome": o, "seconds": 5}, keys[n])
    if said["status"] != "counted":
        sys.exit("%s and %s: %s (they play from one address: `ac4_admin.py test-pilot <name> on` for each)" % (NAMES[i], NAMES[i + 1], said))
    print("%s and %s: %s" % (NAMES[i], NAMES[i + 1], said))
