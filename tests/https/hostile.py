"""What a hostile client can try on a running server, over HTTPS and UDP as from the internet:
    python -I tests/https/hostile.py <address> [--port 443] [--fingerprint ...]      (tools/run_tests.ps1 -Hostile runs it, after all else)
    python -I tests/https/hostile.py --count      how many checks it makes (DECLARED), and runs none
It uses up this PC's address's sign-ups on that server for an hour and its requests for a minute, and signs up pilots called HostileMany:
they play no match, so no ranking shows them, but they stay in its database until they are taken out: their ids are printed. Its two
players, HostileOne and HostileTwo, are signed up once and kept (work/hostile_pilots.json)."""
import argparse, hashlib, http.client, json, os, random, socket, ssl, sys, time

DECLARED = 36           # (tools/run_tests.ps1 fails a run that gives another number of results: keep it right)
if sys.argv[1:] == ["--count"]:
    print(DECLARED)
    sys.exit(0)
sys.stdout.reconfigure(errors="backslashreplace")   # (what a server answers may be anything)
PACE = 0.35             # seconds between two requests, but for the flood: the server takes 240 a minute, and another test may have just used some
ap = argparse.ArgumentParser()
ap.add_argument("host"); ap.add_argument("--port", type=int, default=443); ap.add_argument("--fingerprint", default="")
a = ap.parse_args()
pin = a.fingerprint.replace(" ", "").lower()
failed = 0
last = 0.0
served = []             # when each request was answered, but for those turned away (429)


def check(name, ok, got=""):
    global failed
    failed += not ok
    print("%s  %s%s" % ("ok    " if ok else "FAILED", name, "" if ok else "   (%s)" % (got,)), flush=True)


def context(low=ssl.TLSVersion.TLSv1_2, high=ssl.TLSVersion.MAXIMUM_SUPPORTED):
    c = ssl.create_default_context()
    if pin:
        c.check_hostname, c.verify_mode = False, ssl.CERT_NONE
    c.minimum_version, c.maximum_version = low, high
    return c


def connect(ctx=None):
    s = (ctx or context()).wrap_socket(socket.create_connection((a.host, a.port), 10), server_hostname=a.host)
    if pin and hashlib.sha256(s.getpeercert(True)).hexdigest() != pin:
        sys.exit("another certificate")
    return s


def ask(method, path, body=None, key=None, raw=None, headers=None, pace=PACE):
    global last
    time.sleep(max(0, last + pace - time.monotonic()))
    last = time.monotonic()
    c = http.client.HTTPSConnection(a.host, a.port, context=context(), timeout=15)
    c.sock = connect()
    h = dict(headers or {})
    if key:
        h["X-Key"] = key
    try:
        c.request(method, path, raw if raw is not None else json.dumps(body).encode() if body is not None else None, h)
        r = c.getresponse()
        data = r.read()
        if r.status != 429:
            served.append(time.monotonic())
        try:
            return r.status, json.loads(data)
        except ValueError:
            return r.status, data[:80]
    except (OSError, http.client.HTTPException) as e:
        return 0, type(e).__name__
    finally:
        c.close()


def raw(data, wait=8):
    """The first line of the answer to these bytes ("" : the connection was closed without one)."""
    s = connect()
    s.settimeout(wait)
    try:
        s.sendall(data)
        return s.recv(4096).split(b"\r\n")[0].decode("latin-1")
    except OSError as e:
        return type(e).__name__
    finally:
        s.close()


check("the server answers", ask("GET", "/v1/health") == (200, {"ok": True}), ask("GET", "/v1/health"))

# --- the encryption
import warnings
warnings.simplefilter("ignore")
for name, v in (("1.0", ssl.TLSVersion.TLSv1), ("1.1", ssl.TLSVersion.TLSv1_1)):
    ctx = context(v, v)
    ctx.set_ciphers("ALL:@SECLEVEL=0")
    try:
        connect(ctx).close()
        check("TLS %s is refused" % name, False, "accepted")
    except OSError as e:                # (the server's own refusal, not a connection that failed for another reason)
        check("TLS %s is refused" % name, getattr(e, "reason", "") == "TLSV1_ALERT_PROTOCOL_VERSION", repr(e))
for name, v in (("1.2", ssl.TLSVersion.TLSv1_2), ("1.3", ssl.TLSVersion.TLSv1_3)):
    s = connect(context(v, v)); got = s.cipher(); s.close()
    check("TLS %s: forward secrecy and authenticated encryption" % name, got[0].startswith(("TLS_", "ECDHE-")) and ("GCM" in got[0] or "CHACHA20" in got[0]), got)
for ciphers in ("AES128-SHA", "AES256-GCM-SHA384", "ECDHE-RSA-AES128-SHA", "ECDHE-ECDSA-AES128-SHA"):
    ctx = context(high=ssl.TLSVersion.TLSv1_2)
    try:
        ctx.set_ciphers(ciphers + ":@SECLEVEL=0"); s = connect(ctx); print("note    an old cipher is accepted in TLS 1.2:", s.cipher()[0]); s.close()
    except (ssl.SSLError, OSError):
        pass
p = socket.create_connection((a.host, a.port), 10); p.settimeout(8)
p.sendall(b"GET /v1/health HTTP/1.1\r\nHost: x\r\n\r\n")
try:
    got = p.recv(4096)
except OSError:
    got = b""
p.close()
check("plain HTTP gets no page", b'{"ok"' not in got, got[:60])

# --- who may do what
kept = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "work", "hostile_pilots.json")
try:
    with open(kept) as f:
        pilots = json.load(f)
except (OSError, ValueError):
    pilots = {}
mine = pilots.setdefault("%s:%d" % (a.host, a.port), {})
got = {}
for name in ("HostileOne", "HostileTwo"):
    if not mine.get(name) or ask("GET", "/v1/matches", None, mine[name])[0] == 401:
        got[name] = ask("POST", "/v1/players", {"name": name})
        mine[name] = got[name][1].get("key") if got[name][0] == 201 else None
os.makedirs(os.path.dirname(kept), exist_ok=True)
with open(kept, "w") as f:
    json.dump(pilots, f)
key, key2 = mine["HostileOne"], mine["HostileTwo"]
check("two pilots of its own", bool(key and key2), {n: g[0] for n, g in got.items()})
for method, path in (("GET", "/v1/matches"), ("POST", "/v1/matches"), ("POST", "/v1/relay"), ("PUT", "/v1/matches/000000000000"), ("POST", "/v1/matches/000000000000/result")):
    check("%s %s needs a key" % (method, path), ask(method, path, {} if method != "GET" else None)[0] == 401 and ask(method, path, {} if method != "GET" else None, "x' OR 1=1 --")[0] == 401)
m = ask("POST", "/v1/matches", {"port": 5003, "relay": True, "version": "hostile", "sealed": 2}, key)[1]
check("a listed match", "relay" in m, m)
mid = m.get("id", "0")
check("the list gives neither the host's address nor its token", all(x["host"] == "" and x["port"] == 0 and "relay" not in x for x in ask("GET", "/v1/matches?version=hostile", None, key2)[1]))
check("the list gives the room's key to nobody else", all("room_key" not in x and x.get("key") != m.get("room_key") for x in ask("GET", "/v1/matches?version=hostile", None, key2)[1]))
check("a game that does not seal its matches is refused", ask("POST", "/v1/matches", {"port": 5003, "relay": True, "version": "hostile"}, key)[0] == 426 and ask("POST", "/v1/relay", {}, key)[0] == 426)
check("another pilot cannot change it", ask("PUT", "/v1/matches/" + mid, {"players": 2}, key2)[0] == 403)
check("another pilot cannot remove it", ask("DELETE", "/v1/matches/" + mid, None, key2)[0] == 403)
check("who is not in it cannot report", ask("POST", "/v1/matches/%s/result" % mid, {"outcome": "win"}, key2)[0] == 404)
check("an impossible result is refused", ask("POST", "/v1/matches/%s/result" % mid, {"outcome": "win", "kills": 10 ** 9}, key)[0] == 400)
old = ask("POST", "/v1/matches", {"port": 5003, "version": "spoof", "sealed": 2}, key, headers={"X-Forwarded-For": "8.8.8.8", "X-Real-IP": "8.8.8.8", "Forwarded": "for=8.8.8.8"})[1]
listed = ask("GET", "/v1/matches?version=spoof", None, key2)[1]
check("an address written on a request is not believed", [x["host"] for x in listed if x["id"] == old.get("id")] not in ([], ["8.8.8.8"]), listed)
for x in (mid, old.get("id")):
    ask("DELETE", "/v1/matches/%s" % x, None, key)

# --- malformed
check("a name that is not one", all(ask("POST", "/v1/players", {"name": n})[0] == 400 for n in ("<script>", "a" * 25, "", "a\nb", "‮evil")))
check("a body too large", ask("POST", "/v1/players", raw=b"x" * 20000)[0] in (413, 400, 0))
check("JSON a thousand levels deep", ask("POST", "/v1/players", raw=b"[" * 4000)[0] == 400)
check("not JSON, not an object", all(ask("POST", "/v1/players", raw=r)[0] == 400 for r in (b"{", b"[]", b"\xff\xfe", b"null", b"1")))
smuggle = b"POST /v1/players HTTP/1.1\r\nHost: " + a.host.encode() + b"\r\nContent-Length: 4\r\nTransfer-Encoding: chunked\r\n\r\n0\r\n\r\nGET /v1/health HTTP/1.1\r\nHost: x\r\n\r\n"
check("two lengths in one request", raw(smuggle).split(" ")[1:2] in (["400"], ["411"], ["501"]) or raw(smuggle) == "", raw(smuggle))
check("a path out of the API", all(ask("GET", q)[0] in (400, 401, 404) for q in ("/v1/../../etc/passwd", "/..%2f..%2fdata/leaderboard.db", "/v1/pilots/%00", "/", "/v1/pilots/x'%20OR%201=1--")))
rng, worst = random.Random(7), set()
for _ in range(60):
    path = "/v1/" + "/".join(rng.choice(("matches", "players", "pilots", "leaderboard", "relay", "result", "join", "%ff", "a" * 300, "'")) for _ in range(rng.randrange(1, 4)))
    body = rng.choice((b"", b'{"port": -1}', b'{"port": 1e99}', b'{"name": {}}', b'{"outcome": [1]}', b'{"players": true, "open": 3}', os.urandom(50)))
    worst.add(ask(rng.choice(("GET", "POST", "PUT", "DELETE")), path, key=rng.choice((None, key)), raw=body)[0])
check("60 random requests: never an error of the server's own", not any(s >= 500 for s in worst), worst)

# --- UDP
u = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
u.settimeout(1.5)
for _ in range(3000):
    u.sendto(random.choice((b"ACN1", b"ACN2", b"AFT3", b"ACT3", b"")) + bytes([rng.randrange(12)]) + os.urandom(rng.choice((0, 16, 59, 91, 500, 1300))), (a.host, a.port))
try:
    got = u.recv(2048)
except OSError:
    got = None
check("3000 datagrams without a token: not one answer", got is None, got)
token = bytes.fromhex(ask("POST", "/v1/relay", {"sealed": 2}, key)[1]["token"])
for size in (64,) * 3:
    u.sendto(b"ACN2\x01" + token + bytes(43), (a.host, a.port))
answers = []
try:
    while True:
        answers.append(u.recv(2048))
except OSError:
    pass
check("UDP works with a token", bool(answers), "no answer: is the port open for UDP?")
check("the answers are smaller than what was sent", bool(answers) and all(len(x) < 64 for x in answers))

# --- wearing it down
slow = [connect() for _ in range(60)]
for s in slow:
    s.sendall(b"POST /v1/players HTTP/1.1\r\nHost: x\r\n")
t = time.monotonic()
check("60 connections that dawdle: others are still served", ask("GET", "/v1/health")[0] == 200 and time.monotonic() - t < 5)
time.sleep(14)
gone = 0
for s in slow:
    s.settimeout(0.3)
    try:
        gone += s.recv(100) is not None       # (an answer such as 408, or the end)
    except (TimeoutError, ssl.SSLWantReadError):
        pass
    except OSError:
        gone += 1
    s.close()
check("and are cut off within 15 seconds", gone == 60, "%d of 60" % gone)
# (before the flood: after it every request is refused, whatever it asks for)
many = [ask("POST", "/v1/players", {"name": "HostileMany"}) for _ in range(25)]
new = [r["player_id"] for code, r in many if code == 201]
check("mass registration is turned away", len(new) <= 20 and all(m == (429, {"error": "too many registrations from this address"}) for m in many[len(new):]),
      sorted({(code, str(r.get("error")) if isinstance(r, dict) else r) for code, r in many}, key=str))
print("note    pilots signed up: " + " ".join(new), flush=True)
codes = [ask("GET", "/v1/health", pace=0)[0] for _ in range(260)]
# (the server's limit is 240 in any minute; one gets through now and then, as an earlier one turns a minute old. A second for the way there)
most = max(sum(1 for x in served if s <= x < s + 59) for s in served)
check("a flood from one address is turned away", set(codes) <= {200, 429} and 429 in codes and most <= 240, "%s, %d served in a minute" % (sorted(set(codes)), most))
print("note    the flood: %d of %d turned away, at most %d served in any minute" % (codes.count(429), len(codes), most), flush=True)
t = time.monotonic()
while (code := ask("GET", "/v1/health", pace=2)[0]) != 200 and time.monotonic() - t < 75:
    pass
check("and is served again a minute after it stops", code == 200, code)
print("%d FAILED" % failed if failed else "all passed")
sys.exit(bool(failed))
