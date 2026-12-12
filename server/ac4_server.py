#!/usr/bin/env python3
"""Matchmaking and leaderboard server for Armored Core 4 and Armored Core: For Answer (Python standard library only).

Matchmaking: a host lists its match, searchers fetch the list. The server never carries game
traffic; it only introduces players (the game then connects directly, as ONLINE does by address).
Leaderboards: win/loss results, counted only when the players of a match report outcomes that agree.

Each listing, ranking and pilot page belongs to one game: "ac4" (what a client that names none gets)
or "acfa". A listing made with rematch: true is a room that stays for several matches: its results are
counted round after round, each once every player of the round has reported.

Run:  python ac4_server.py [--port 8080] [--db leaderboard.db] [--trust-proxy]
API (JSON):
  POST   /v1/players                 {name}                      -> {player_id, key}
  POST   /v1/matches      (X-Key)    {port, name, rules, max_players, version, game, rematch} -> {id, ttl}
  PUT    /v1/matches/<id> (X-Key)    {players, open}             heartbeat (host), keeps the listing alive; open: false hides it
  DELETE /v1/matches/<id> (X-Key)                                host removes the listing
  GET    /v1/matches?version=V&game=G                            -> [{id, host, port, name, rules, players, max_players, host_name}]
  POST   /v1/matches/<id>/join (X-Key)                           a joining player registers (needed to report a result)
  POST   /v1/matches/<id>/result (X-Key) {outcome: "win"|"loss"|"draw", kills, deaths, seconds, ap, players} each player reports;
                                                                 counted when the reports agree (players: how many were in the round)
  GET    /v1/leaderboard?limit=N&game=G                          -> [{rank, name, rating, wins, losses}]
  GET    /v1/pilots/<name>?limit=N&game=G                        -> one pilot's totals and recent matches
  GET    /v1/health
"""
import argparse, os, hashlib, json, re, secrets, sqlite3, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

MATCH_TTL = 60          # seconds a listing lives without a heartbeat
RESULT_TTL = 3600       # seconds a finished match accepts reports
ROUND_TTL = 180         # seconds a rematch room waits for the rest of a round's reports
MAX_BODY = 4096
GAMES = ("ac4", "acfa")
MAX_PLAYERS = 8
MAX_ROOM_VISITORS = 64  # pilots a rematch room remembers
STATS = ("kills", "deaths", "seconds", "ap")
NAME_RE = re.compile(r"^[\w .\-]{1,24}$")
TEXT_RE = re.compile(r"[^\w .\-]")


def plain(value, n):
    return TEXT_RE.sub("", str(value))[:n]


def whole(value, low, high, default):
    """A number from a client's JSON, kept between low and high (default if it is not a whole number)."""
    return max(low, min(high, value)) if isinstance(value, int) and not isinstance(value, bool) else default


MAX_LISTINGS_PER_IP = 3
REGISTER_PER_IP_HOUR = 20


WAITING = "waiting for the other player"
COLUMN = {"win": "wins", "loss": "losses", "draw": "draws"}


class Store:
    def __init__(self, path):
        self.lock = threading.RLock()
        self.db = sqlite3.connect(path, check_same_thread=False)
        self.db.executescript("""
            CREATE TABLE IF NOT EXISTS players(id TEXT PRIMARY KEY, name TEXT, key_hash TEXT,
                rating INTEGER DEFAULT 1000, wins INTEGER DEFAULT 0, losses INTEGER DEFAULT 0, created REAL);
            CREATE TABLE IF NOT EXISTS counted(match_id TEXT PRIMARY KEY, at REAL);
            CREATE TABLE IF NOT EXISTS history(match_id TEXT, player_id TEXT, opponent TEXT, outcome TEXT,
                kills INTEGER, deaths INTEGER, seconds INTEGER, ap INTEGER, at REAL, game TEXT DEFAULT 'ac4');
            CREATE INDEX IF NOT EXISTS history_player ON history(player_id, at);
            CREATE TABLE IF NOT EXISTS scores(player_id TEXT, game TEXT, rating INTEGER DEFAULT 1000,
                wins INTEGER DEFAULT 0, losses INTEGER DEFAULT 0, draws INTEGER DEFAULT 0, kills INTEGER DEFAULT 0,
                deaths INTEGER DEFAULT 0, seconds INTEGER DEFAULT 0, best_ap INTEGER DEFAULT 0, PRIMARY KEY(player_id, game));
        """)
        self._upgrade()
        self.matches = {}      # id -> dict (in memory: listings are short-lived)
        self.reports = {}      # round id -> {player_id: (outcome, {kills, deaths, seconds, ap})}
        self.registered = {}   # ip -> [timestamps]

    def _upgrade(self):
        """Databases from before the server knew two games kept Armored Core 4's totals in the players table."""
        if self.db.execute("PRAGMA user_version").fetchone()[0] >= 1:
            return
        have = {r[1] for r in self.db.execute("PRAGMA table_info(players)")}
        old = [c if c in have else "0" for c in ("draws", "kills", "deaths", "seconds", "best_ap")]
        self.db.execute("INSERT OR IGNORE INTO scores SELECT id,'ac4',rating,wins,losses,%s FROM players WHERE wins+losses+%s>0"
                        % (",".join(old), old[0]))
        if "game" not in {r[1] for r in self.db.execute("PRAGMA table_info(history)")}:
            self.db.execute("ALTER TABLE history ADD COLUMN game TEXT DEFAULT 'ac4'")
        self.db.execute("PRAGMA user_version=1")
        self.db.commit()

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
                    self.reports.pop(mid, None)
            elif not v["closed"]:
                v["closed"] = now          # listing gone, but results are still accepted
                v["finished"] = now

    def create_match(self, pid, pname, ip, body):
        port = body.get("port")
        if not isinstance(port, int) or not 1 <= port <= 65535:
            raise ApiError(400, "port must be 1..65535")
        game = game_of(body.get("game"))
        with self.lock:
            self.expire()
            if sum(1 for v in self.matches.values() if v["ip"] == ip and not v["closed"]) >= MAX_LISTINGS_PER_IP:
                raise ApiError(429, "too many listings from this address")
            mid = secrets.token_hex(6)
            self.matches[mid] = dict(
                id=mid, host_id=pid, host_name=pname, ip=ip, port=port,
                name=plain(body.get("name", ""), 32), rules=plain(body.get("rules", ""), 32),
                version=plain(body.get("version", ""), 16), max_players=whole(body.get("max_players"), 2, MAX_PLAYERS, 2),
                players=1, participants={pid}, expires=time.time() + MATCH_TTL, closed=0, finished=0,
                game=game, rematch=body.get("rematch") is True, open=True, round=0, round_at=0)
            return mid

    def host_match(self, mid, pid):
        v = self.matches.get(mid)
        if not v:
            raise ApiError(404, "no such match")
        if v["host_id"] != pid:
            raise ApiError(403, "not your match")
        return v

    def list_matches(self, version, game):
        with self.lock:
            self.expire()
            return [dict(id=v["id"], host=v["ip"], port=v["port"], name=v["name"], rules=v["rules"],
                         players=v["players"], max_players=v["max_players"], host_name=v["host_name"], version=v["version"])
                    for v in self.matches.values()
                    if v["game"] == game and v["open"] and not v["closed"] and v["players"] < v["max_players"] and (not version or v["version"] == version)]

    def join(self, mid, pid):
        with self.lock:
            v = self.matches.get(mid)
            if not v:
                raise ApiError(404, "no such match")
            # (pilots come and go in a rematch room, so who has been there says nothing about who is there now: its host counts them)
            if len(v["participants"]) >= (MAX_ROOM_VISITORS if v["rematch"] else v["max_players"]) and pid not in v["participants"]:
                raise ApiError(409, "match is full")
            v["participants"].add(pid)
            if not v["rematch"]:
                v["players"] = max(v["players"], len(v["participants"]))  # a full match leaves the list

    def report(self, mid, pid, outcome, body=None):
        if outcome not in ("win", "loss", "draw"):
            raise ApiError(400, "outcome must be win, loss or draw")
        body = body or {}
        stats = {k: whole(body.get(k), 0, 999999, 0) for k in STATS}
        with self.lock:
            self.expire()
            v = self.matches.get(mid)
            if not v or pid not in v["participants"]:
                raise ApiError(404, "no such match for this player")
            if v["rematch"]:
                return self._report_round(v, pid, outcome, stats, whole(body.get("players"), 2, MAX_PLAYERS, 2))
            if self.db.execute("SELECT 1 FROM counted WHERE match_id=?", (mid,)).fetchone():
                return "already counted"
            if not v["finished"]:
                v["finished"] = time.time(); v["closed"] = v["closed"] or v["finished"]
            reps = self.reports.setdefault(mid, {})
            reps[pid] = (outcome, stats)
            return self._settle(mid, v["game"], reps, 2)

    def _report_round(self, v, pid, outcome, stats, size):
        """A room that stays for several matches. A report belongs to the round in hand, or starts the next one when that
        round is settled, already has this pilot's report, or has waited too long for the others."""
        now = time.time()
        reps = self.reports.get(v["id"])
        if not reps or pid in reps or now - v["round_at"] > ROUND_TTL:
            v["round"] += 1
            v["round_at"] = now
            reps = self.reports[v["id"]] = {}
        reps[pid] = (outcome, stats)
        status = self._settle("%s#%d" % (v["id"], v["round"]), v["game"], reps, size)
        if status != WAITING:
            self.reports.pop(v["id"], None)
        return status

    def _settle(self, rid, game, reps, size):
        """Counts a round once its reports are in and agree."""
        who = {o: [p for p, (got, _) in reps.items() if got == o] for o in ("win", "loss", "draw")}
        if size == 2 and (len(who["win"]) > 1 or len(who["loss"]) > 1):
            return "disagreement: not counted"
        if len(reps) < size:
            return WAITING
        if len(who["draw"]) == len(reps):
            change = {p: 0 for p in reps}                  # everybody reports a draw: no rating change
        elif who["win"] and who["loss"] and not who["draw"]:
            change = self._rating_changes(game, who["win"], who["loss"])
        else:
            return "disagreement: not counted"
        names = {p: self.db.execute("SELECT name FROM players WHERE id=?", (p,)).fetchone()[0] for p in reps}
        for p, (outcome, st) in reps.items():
            self._totals(p, game)
            self.db.execute("UPDATE scores SET rating=rating+?, %s=%s+1, kills=kills+?, deaths=deaths+?, seconds=seconds+?, "
                            "best_ap=MAX(best_ap,?) WHERE player_id=? AND game=?" % ((COLUMN[outcome],) * 2),
                            (change[p], st["kills"], st["deaths"], st["seconds"], st["ap"], p, game))
            # (the pilots on the other side; in a draw, everybody else)
            others = [q for q in reps if q != p and (outcome == "draw" or reps[q][0] != outcome)]
            opponent = names[others[0]] + (" +%d" % (len(others) - 1) if len(others) > 1 else "")
            self.db.execute("INSERT INTO history(match_id,player_id,opponent,outcome,kills,deaths,seconds,ap,at,game) VALUES(?,?,?,?,?,?,?,?,?,?)",
                            (rid, p, opponent, outcome, st["kills"], st["deaths"], st["seconds"], st["ap"], time.time(), game))
        self.db.execute("INSERT INTO counted VALUES(?,?)", (rid, time.time()))
        self.db.commit()
        return "counted"

    def _totals(self, pid, game):
        self.db.execute("INSERT OR IGNORE INTO scores(player_id,game) VALUES(?,?)", (pid, game))

    def _rating_changes(self, game, winners, losers):
        """Elo between the two sides' average ratings. What the winners gain, the losers lose between them."""
        def average(side):
            for p in side:
                self._totals(p, game)
            return sum(self.db.execute("SELECT rating FROM scores WHERE player_id=? AND game=?", (p, game)).fetchone()[0] for p in side) / len(side)
        expected = 1 / (1 + 10 ** ((average(losers) - average(winners)) / 400))
        delta = round(24 * (1 - expected))
        change = {p: delta for p in winners}
        change.update({p: -round(delta * len(winners) / len(losers)) for p in losers})
        return change

    def profile(self, name, limit, game):
        r = self.db.execute("SELECT id,name,s.rating,s.wins,s.losses,s.draws,s.kills,s.deaths,s.seconds,s.best_ap FROM players "
                            "JOIN scores s ON s.player_id=id AND s.game=? WHERE name=? COLLATE NOCASE AND s.wins+s.losses+s.draws>0 "
                            "ORDER BY s.rating DESC LIMIT 1", (game, name)).fetchone()
        if not r:
            raise ApiError(404, "no such pilot")
        pid, n, rating, w, l, d, k, de, sec, ap = r
        hist = self.db.execute("SELECT opponent,outcome,kills,deaths,seconds,ap,at FROM history WHERE player_id=? AND game=? "
                               "ORDER BY at DESC, rowid DESC LIMIT ?", (pid, game, limit)).fetchall()
        return dict(name=n, rating=rating, wins=w, losses=l, draws=d, battles=w + l + d, kills=k, deaths=de, seconds=sec, best_ap=ap,
                    recent=[dict(opponent=o, outcome=oc, kills=ki, deaths=dt, seconds=s, ap=a, at=int(t)) for o, oc, ki, dt, s, a, t in hist])

    def leaderboard(self, limit, game):
        rows = self.db.execute("SELECT name,s.rating,s.wins,s.losses,s.draws,s.kills,s.deaths,s.seconds,s.best_ap FROM scores s "
                               "JOIN players ON id=s.player_id WHERE s.game=? AND s.wins+s.losses+s.draws>0 "
                               "ORDER BY s.rating DESC, s.wins DESC LIMIT ?", (game, limit)).fetchall()
        return [dict(rank=i + 1, name=n, rating=r, wins=w, losses=l, draws=d, battles=w + l + d, kills=k, deaths=de,
                     seconds=sec, best_ap=ap) for i, (n, r, w, l, d, k, de, sec, ap) in enumerate(rows)]


class ApiError(Exception):
    def __init__(self, code, msg):
        super().__init__(msg)
        self.code, self.msg = code, msg


def game_of(value):
    if not value:
        return "ac4"       # (clients from before the server knew two games name none)
    if value not in GAMES:
        raise ApiError(400, "game must be " + " or ".join(GAMES))
    return value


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
                game = game_of((q.get("game") or [""])[0])
                if method == "GET" and parts == ["health"]:
                    return self.send(200, {"ok": True})
                if method == "GET" and parts == ["leaderboard"]:
                    return self.send(200, store.leaderboard(max(1, min(100, int((q.get("limit") or ["50"])[0]))), game))
                if method == "GET" and len(parts) == 2 and parts[0] == "pilots":
                    return self.send(200, store.profile(parts[1], max(1, min(50, int((q.get("limit") or ["10"])[0]))), game))
                if method == "GET" and parts == ["matches"]:
                    return self.send(200, store.list_matches((q.get("version") or [""])[0], game))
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
                            v["players"] = whole(b.get("players"), 1, v["max_players"], v["players"])
                            if isinstance(b.get("open"), bool):
                                v["open"] = b["open"]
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
