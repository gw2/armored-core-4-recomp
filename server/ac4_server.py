#!/usr/bin/env python3
"""AC4 matchmaking and leaderboard server (Python standard library only).

Matchmaking: a host lists its match, searchers fetch the list. The server never carries game
traffic; it only introduces players (the game then connects directly, as ONLINE does by address).
Leaderboards: win/loss results, counted only when both players of a match report the same outcome.

Run:  python ac4_server.py [--port 8080] [--db leaderboard.db] [--trust-proxy]
API (JSON):
  POST   /v1/players                 {name}                      -> {player_id, key}
  POST   /v1/matches      (X-Key)    {port, name, rules, max_players, version} -> {id, ttl}
  PUT    /v1/matches/<id> (X-Key)    {players}                   heartbeat (host), keeps the listing alive
  DELETE /v1/matches/<id> (X-Key)                                host removes the listing
  GET    /v1/matches?version=V                                   -> [{id, host, port, name, rules, players, max_players, host_name}]
  POST   /v1/matches/<id>/join (X-Key)                           a joining player registers (needed to report a result)
  POST   /v1/matches/<id>/result (X-Key) {outcome: "win"|"loss"} each player reports; counted when two reports agree
  GET    /v1/leaderboard?limit=N                                 -> [{rank, name, rating, wins, losses}]
  GET    /v1/pilots/<name>?limit=N                               -> one pilot's totals and recent matches
  GET    /v1/health
"""
import argparse, os, hashlib, json, re, secrets, sqlite3, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

MATCH_TTL = 60          # seconds a listing lives without a heartbeat
RESULT_TTL = 3600       # seconds a finished match accepts reports
MAX_BODY = 4096
NAME_RE = re.compile(r"^[\w .\-]{1,24}$")
TEXT_RE = re.compile(r"[^\w .\-]")


def plain(value, n):
    return TEXT_RE.sub("", str(value))[:n]
MAX_LISTINGS_PER_IP = 3
REGISTER_PER_IP_HOUR = 20


class Store:
    def __init__(self, path):
        self.lock = threading.RLock()
        self.db = sqlite3.connect(path, check_same_thread=False)
        self.db.executescript("""
            CREATE TABLE IF NOT EXISTS players(id TEXT PRIMARY KEY, name TEXT, key_hash TEXT,
                rating INTEGER DEFAULT 1000, wins INTEGER DEFAULT 0, losses INTEGER DEFAULT 0, created REAL);
            CREATE TABLE IF NOT EXISTS counted(match_id TEXT PRIMARY KEY, at REAL);
            CREATE TABLE IF NOT EXISTS history(match_id TEXT, player_id TEXT, opponent TEXT, outcome TEXT,
                kills INTEGER, deaths INTEGER, seconds INTEGER, ap INTEGER, at REAL);
            CREATE INDEX IF NOT EXISTS history_player ON history(player_id, at);
        """)
        for col in ("draws", "kills", "deaths", "seconds", "best_ap"):   # (the statistics of the game's result screen)
            try:
                self.db.execute("ALTER TABLE players ADD COLUMN %s INTEGER DEFAULT 0" % col)
            except sqlite3.OperationalError:
                pass
        self.matches = {}      # id -> dict (in memory: listings are short-lived)
        self.reports = {}      # match_id -> {player_id: outcome}
        self.stats = {}        # match_id -> {player_id: {kills, deaths, seconds, ap}}
        self.registered = {}   # ip -> [timestamps]

    # -- players --
    def register(self, name, ip):
        now = time.time()
        with self.lock:
            hist = [t for t in self.registered.get(ip, []) if now - t < 3600]
            if len(hist) >= REGISTER_PER_IP_HOUR:
                raise ApiError(429, "too many registrations from this address")
            self.registered[ip] = hist + [now]
            pid, key = secrets.token_hex(8), secrets.token_urlsafe(24)
            self.db.execute("INSERT INTO players(id,name,key_hash,created) VALUES(?,?,?,?)",
                            (pid, name, hashlib.sha256(key.encode()).hexdigest(), now))
            self.db.commit()
            return pid, key

    def auth(self, key):
        if not key:
            raise ApiError(401, "missing X-Key")
        row = self.db.execute("SELECT id,name FROM players WHERE key_hash=?",
                              (hashlib.sha256(key.encode()).hexdigest(),)).fetchone()
        if not row:
            raise ApiError(401, "unknown key")
        return row

    # -- matches --
    def expire(self):
        now = time.time()
        for mid in [m for m, v in self.matches.items() if v["expires"] < now]:
            v = self.matches[mid]
            if v["finished"]:
                if now - v["finished"] > RESULT_TTL:
                    del self.matches[mid]
            elif not v["closed"]:
                v["closed"] = now          # listing gone, but results are still accepted
                v["finished"] = now

    def create_match(self, pid, pname, ip, body):
        port = body.get("port")
        if not isinstance(port, int) or not 1 <= port <= 65535:
            raise ApiError(400, "port must be 1..65535")
        with self.lock:
            self.expire()
            if sum(1 for v in self.matches.values() if v["ip"] == ip and not v["closed"]) >= MAX_LISTINGS_PER_IP:
                raise ApiError(429, "too many listings from this address")
            mid = secrets.token_hex(6)
            self.matches[mid] = dict(
                id=mid, host_id=pid, host_name=pname, ip=ip, port=port,
                name=plain(body.get("name", ""), 32), rules=plain(body.get("rules", ""), 32),
                version=plain(body.get("version", ""), 16), max_players=max(2, min(4, int(body.get("max_players", 2)))),
                players=1, participants={pid}, expires=time.time() + MATCH_TTL, closed=0, finished=0)
            return mid

    def host_match(self, mid, pid):
        v = self.matches.get(mid)
        if not v:
            raise ApiError(404, "no such match")
        if v["host_id"] != pid:
            raise ApiError(403, "not your match")
        return v

    def list_matches(self, version):
        with self.lock:
            self.expire()
            return [dict(id=v["id"], host=v["ip"], port=v["port"], name=v["name"], rules=v["rules"],
                         players=v["players"], max_players=v["max_players"], host_name=v["host_name"], version=v["version"])
                    for v in self.matches.values()
                    if not v["closed"] and v["players"] < v["max_players"] and (not version or v["version"] == version)]

    def join(self, mid, pid):
        with self.lock:
            v = self.matches.get(mid)
            if not v:
                raise ApiError(404, "no such match")
            if len(v["participants"]) >= v["max_players"] and pid not in v["participants"]:
                raise ApiError(409, "match is full")
            v["participants"].add(pid)
            v["players"] = max(v["players"], len(v["participants"]))  # a full match leaves the list

    def report(self, mid, pid, outcome, stats=None):
        if outcome not in ("win", "loss", "draw"):
            raise ApiError(400, "outcome must be win, loss or draw")
        stats = {k: max(0, min(999999, int((stats or {}).get(k, 0)))) if isinstance((stats or {}).get(k, 0), int) else 0
                 for k in ("kills", "deaths", "seconds", "ap")}
        with self.lock:
            self.expire()
            v = self.matches.get(mid)
            if not v or pid not in v["participants"]:
                raise ApiError(404, "no such match for this player")
            if self.db.execute("SELECT 1 FROM counted WHERE match_id=?", (mid,)).fetchone():
                return "already counted"
            if not v["finished"]:
                v["finished"] = time.time(); v["closed"] = v["closed"] or v["finished"]
            reps = self.reports.setdefault(mid, {})
            reps[pid] = outcome
            self.stats.setdefault(mid, {})[pid] = stats
            wins = [p for p, o in reps.items() if o == "win"]
            losses = [p for p, o in reps.items() if o == "loss"]
            draws = [p for p, o in reps.items() if o == "draw"]
            if len(wins) == 1 and len(losses) == 1:      # two players agree: one won, one lost
                self._count(mid, wins[0], losses[0])
                return "counted"
            if len(draws) == 2 and not wins and not losses:   # both report a draw: no rating change
                self._count(mid, None, None, draws)
                return "counted"
            if len(wins) > 1 or len(losses) > 1:
                return "disagreement: not counted"
            return "waiting for the other player"

    def _history(self, mid, pid, other, outcome):
        st = self.stats.get(mid, {}).get(pid, {})
        row = self.db.execute("SELECT name FROM players WHERE id=?", (other,)).fetchone() if other else None
        self.db.execute("INSERT INTO history VALUES(?,?,?,?,?,?,?,?,?)",
                        (mid, pid, row[0] if row else "", outcome, st.get("kills", 0), st.get("deaths", 0),
                         st.get("seconds", 0), st.get("ap", 0), time.time()))

    def profile(self, name, limit):
        r = self.db.execute("SELECT id,name,rating,wins,losses,draws,kills,deaths,seconds,best_ap FROM players "
                            "WHERE name=? COLLATE NOCASE AND wins+losses+draws>0 ORDER BY rating DESC LIMIT 1", (name,)).fetchone()
        if not r:
            raise ApiError(404, "no such pilot")
        pid, n, rating, w, l, d, k, de, sec, ap = r
        hist = self.db.execute("SELECT opponent,outcome,kills,deaths,seconds,ap,at FROM history WHERE player_id=? "
                               "ORDER BY at DESC LIMIT ?", (pid, limit)).fetchall()
        return dict(name=n, rating=rating, wins=w, losses=l, draws=d, battles=w + l + d, kills=k, deaths=de, seconds=sec, best_ap=ap,
                    recent=[dict(opponent=o, outcome=oc, kills=ki, deaths=dt, seconds=s, ap=a, at=int(t)) for o, oc, ki, dt, s, a, t in hist])

    def _add_stats(self, mid, pid):
        st = self.stats.get(mid, {}).get(pid, {})
        self.db.execute("UPDATE players SET kills=kills+?, deaths=deaths+?, seconds=seconds+?, best_ap=MAX(best_ap,?) WHERE id=?",
                        (st.get("kills", 0), st.get("deaths", 0), st.get("seconds", 0), st.get("ap", 0), pid))

    def _count(self, mid, winner, loser, drawn=()):
        if not winner:
            for p in drawn:
                self.db.execute("UPDATE players SET draws=draws+1 WHERE id=?", (p,))
                self._add_stats(mid, p)
                self._history(mid, p, next((o for o in drawn if o != p), None), "draw")
            self.db.execute("INSERT INTO counted VALUES(?,?)", (mid, time.time()))
            self.db.commit()
            return
        w = self.db.execute("SELECT rating FROM players WHERE id=?", (winner,)).fetchone()[0]
        l = self.db.execute("SELECT rating FROM players WHERE id=?", (loser,)).fetchone()[0]
        exp = 1 / (1 + 10 ** ((l - w) / 400))
        delta = round(24 * (1 - exp))
        self.db.execute("UPDATE players SET rating=rating+?, wins=wins+1 WHERE id=?", (delta, winner))
        self.db.execute("UPDATE players SET rating=rating-?, losses=losses+1 WHERE id=?", (delta, loser))
        self._add_stats(mid, winner)
        self._add_stats(mid, loser)
        self._history(mid, winner, loser, "win")
        self._history(mid, loser, winner, "loss")
        self.db.execute("INSERT INTO counted VALUES(?,?)", (mid, time.time()))
        self.db.commit()

    def leaderboard(self, limit):
        rows = self.db.execute("SELECT name,rating,wins,losses,draws,kills,deaths,seconds,best_ap FROM players "
                               "WHERE wins+losses+draws>0 ORDER BY rating DESC, wins DESC LIMIT ?", (limit,)).fetchall()
        return [dict(rank=i + 1, name=n, rating=r, wins=w, losses=l, draws=d, battles=w + l + d, kills=k, deaths=de,
                     seconds=sec, best_ap=ap) for i, (n, r, w, l, d, k, de, sec, ap) in enumerate(rows)]


class ApiError(Exception):
    def __init__(self, code, msg):
        super().__init__(msg)
        self.code, self.msg = code, msg


def make_handler(store, trust_proxy):
    class H(BaseHTTPRequestHandler):
        server_version = "ac4-server"

        def log_message(self, *a):
            pass

        def ip(self):
            if trust_proxy and self.headers.get("X-Forwarded-For"):
                return self.headers["X-Forwarded-For"].split(",")[0].strip()
            return self.client_address[0]

        def send(self, code, obj):
            data = json.dumps(obj).encode()
            self.send_response(code)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def body(self):
            n = int(self.headers.get("Content-Length") or 0)
            if n > MAX_BODY:
                raise ApiError(413, "body too large")
            if not n:
                return {}
            try:
                b = json.loads(self.rfile.read(n))
            except ValueError:
                raise ApiError(400, "bad JSON")
            if not isinstance(b, dict):
                raise ApiError(400, "body must be an object")
            return b

        def handle_any(self, method):
            try:
                u = urlparse(self.path)
                parts = [p for p in u.path.split("/") if p]
                q = parse_qs(u.query)
                if parts[:1] != ["v1"]:
                    raise ApiError(404, "not found")
                parts = parts[1:]
                key = self.headers.get("X-Key")
                if method == "GET" and parts == ["health"]:
                    return self.send(200, {"ok": True})
                if method == "GET" and parts == ["leaderboard"]:
                    return self.send(200, store.leaderboard(max(1, min(100, int((q.get("limit") or ["50"])[0])))))
                if method == "GET" and len(parts) == 2 and parts[0] == "pilots":
                    return self.send(200, store.profile(parts[1], max(1, min(50, int((q.get("limit") or ["10"])[0])))))
                if method == "GET" and parts == ["matches"]:
                    return self.send(200, store.list_matches((q.get("version") or [""])[0]))
                if method == "POST" and parts == ["players"]:
                    name = str(self.body().get("name", "")).strip()
                    if not NAME_RE.match(name):
                        raise ApiError(400, "name: 1-24 letters, digits, space . _ -")
                    pid, k = store.register(name, self.ip())
                    return self.send(201, {"player_id": pid, "key": k})
                pid, pname = store.auth(key)
                if method == "POST" and parts == ["matches"]:
                    return self.send(201, {"id": store.create_match(pid, pname, self.ip(), self.body()), "ttl": MATCH_TTL})
                if len(parts) >= 2 and parts[0] == "matches":
                    mid = parts[1]
                    if len(parts) == 2 and method == "PUT":
                        v = store.host_match(mid, pid)
                        b = self.body()
                        with store.lock:
                            if v["closed"]:
                                raise ApiError(410, "listing closed")
                            v["expires"] = time.time() + MATCH_TTL
                            if isinstance(b.get("players"), int):
                                v["players"] = max(1, min(v["max_players"], b["players"]))
                        return self.send(200, {"ttl": MATCH_TTL})
                    if len(parts) == 2 and method == "DELETE":
                        v = store.host_match(mid, pid)
                        with store.lock:
                            v["closed"] = v["closed"] or time.time()
                            v["finished"] = v["finished"] or v["closed"]
                            v["expires"] = 0
                        return self.send(200, {"ok": True})
                    if len(parts) == 3 and parts[2] == "join" and method == "POST":
                        store.join(mid, pid)
                        return self.send(200, {"ok": True})
                    if len(parts) == 3 and parts[2] == "result" and method == "POST":
                        return self.send(200, {"status": store.report(mid, pid, (b := self.body()).get("outcome"), b)})
                raise ApiError(404, "not found")
            except ApiError as e:
                self.send(e.code, {"error": e.msg})
            except Exception as e:  # never leak internals
                self.send(500, {"error": "server error"})
                print("error:", repr(e))

        do_GET = lambda self: self.handle_any("GET")
        do_POST = lambda self: self.handle_any("POST")
        do_PUT = lambda self: self.handle_any("PUT")
        do_DELETE = lambda self: self.handle_any("DELETE")

    return H


def serve(port=8080, db="leaderboard.db", trust_proxy=False, host="0.0.0.0"):
    store = Store(db)
    srv = ThreadingHTTPServer((host, port), make_handler(store, trust_proxy))
    return srv, store


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=int(os.environ.get("AC4_PORT", "8080")))
    ap.add_argument("--db", default=os.environ.get("AC4_DB", "leaderboard.db"))
    ap.add_argument("--trust-proxy", action="store_true", default=os.environ.get("AC4_TRUST_PROXY") == "1", help="take the client address from X-Forwarded-For (only behind your own proxy)")
    a = ap.parse_args()
    srv, _ = serve(a.port, a.db, a.trust_proxy)
    print(f"ac4 server on port {a.port}, database {a.db}", flush=True)
    srv.serve_forever()
