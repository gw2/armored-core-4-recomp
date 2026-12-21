#!/usr/bin/env python3
"""Matchmaking and leaderboard server for Armored Core 4 and Armored Core: For Answer (Python standard library only).

Matchmaking: a host lists its match, searchers fetch the list. The server then brings the two together over UDP, so that
no player has to forward a port, and passes the match's datagrams on where the players cannot reach each other (ac4_relay.py).
Leaderboards: win/loss results, counted only when the players of a match report outcomes that agree.

Each listing, ranking and pilot page belongs to one game: "ac4" (what a client that names none gets)
or "acfa". A listing made with rematch: true is a room that stays for several matches: its results are
counted round after round, each once every player of the round has reported.

Run:  python ac4_server.py [--port 8080] [--relay-port 8080] [--db leaderboard.db] [--trust-proxy]
API (JSON):
  POST   /v1/players                 {name}                      -> {player_id, key}
  POST   /v1/matches      (X-Key)    {port, name, rules, max_players, version, game, rematch, relay, sealed: 2} -> {id, ttl, relay, room_key}
  PUT    /v1/matches/<id> (X-Key)    {players, open}             heartbeat (host), keeps the listing alive; open: false hides it
  DELETE /v1/matches/<id> (X-Key)                                host removes the listing
  GET    /v1/matches?version=V&game=G (X-Key)                    -> [{id, host, port, name, rules, players, max_players, host_name, key}]
                                                                 (relay: true: the match is joined through ac4_relay.py only; the reply
                                                                 has the host's token for it, and the list does not show the address.
                                                                 room_key and key: what the games make the match's keys with, see
                                                                 ac4_relay.py; key is this player's own for that match)
  POST   /v1/relay        (X-Key)    {sealed: 2}                 -> {token}: a searching player's, for ac4_relay.py
  (sealed: 2 says the game seals its matches. A game that does not is told to update: its matches could be read and changed on the way.)
  POST   /v1/matches/<id>/join (X-Key)                           a joining player registers (needed to report a result)
  POST   /v1/matches/<id>/result (X-Key) {outcome: "win"|"loss"|"draw", kills, deaths, seconds, ap, players} each player reports;
                                                                 counted when the reports agree (players: how many were in the round)
  GET    /v1/leaderboard?limit=N&game=G                          -> [{rank, name, rating, wins, losses}]
  GET    /v1/pilots/<name>?limit=N&game=G                        -> one pilot's totals and recent matches
  GET    /v1/health

It is meant to stand on the open internet, so it takes nothing on trust. Hosts' addresses are shown to registered players only;
requests, connections, listings and registrations are limited for each address; a connection that dawdles is cut off; and a
report that says more than its match allows is refused.
"""
import argparse, collections, os, hashlib, ipaddress, json, re, secrets, socket, sqlite3, sys, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))   # (python -I leaves it out)
from ac4_relay import Relay

SEALED = 2              # the games' match traffic is sealed (tunnel_core.h): older games are refused
TOO_OLD = "update the game: this server takes only games that keep their matches private"
MATCH_TTL = 60          # seconds a listing lives without a heartbeat (one through the relay ends sooner when its host's game is gone)
RESULT_TTL = 3600       # seconds a finished match accepts reports
ROUND_TTL = 180         # seconds a rematch room waits for the rest of a round's reports
MAX_BODY = 4096
QUIET_TIMEOUT = 10      # seconds a connection may send nothing
CONNECTION_LIFE = 30    # seconds a connection may last in all
MAX_CONNECTIONS = 256
MAX_CONNECTIONS_PER_IP = 16
REQUESTS_PER_IP_MINUTE = 240
MAX_LISTINGS = 2000
GAMES = ("ac4", "acfa")
MAX_PLAYERS = 8
MAX_ROOM_VISITORS = 64  # pilots a rematch room, or one whose host counts its players, remembers
JOIN_TIME = 15          # seconds a pilot who joined may need until the host's game counts them
# The most a report may say. AP: the head, core, arms and legs with the most of it, in the regulation where they have the most (Armored
# Core 4: 1.60, For Answer: 1.10). Armored Core 4 reports matches of two only, with one life each; For Answer has matches with respawning.
STATS = {"ac4": {"kills": 1, "deaths": 1, "seconds": 86400, "ap": 53660},
         "acfa": {"kills": 99, "deaths": 99, "seconds": 86400, "ap": 59178}}
CLOCK_SLACK = 60        # seconds a match may claim beyond the time since it was listed
NAME_RE = re.compile(r"[\w .\-]{1,24}")
TEXT_RE = re.compile(r"[^\w .\-]")


def plain(value, n):
    return TEXT_RE.sub("", str(value))[:n]


def whole(value, low, high, default):
    """A number from a client's JSON, kept between low and high (default if it is not a whole number)."""
    return max(low, min(high, value)) if isinstance(value, int) and not isinstance(value, bool) else default


MAX_LISTINGS_PER_IP = 3
REGISTER_PER_IP_HOUR = 20
REGISTER_PER_HOUR = 500     # from all addresses together


def who(ip):
    """What the limits count as one address: an IPv6 customer has a whole /64."""
    try:
        a = ipaddress.ip_address(ip)
    except ValueError:
        return ip
    if a.version == 6:
        return str(a.ipv4_mapped or ipaddress.ip_network((a, 64), strict=False))
    return str(a)


class Limiter:
    """At most `most` calls to allow() for each key in `seconds`."""
    def __init__(self, most, seconds):
        self.most, self.seconds = most, seconds
        self.lock = threading.Lock()
        self.calls = {}        # key -> times, the oldest first
        self.swept = time.monotonic()

    def allow(self, key):
        now = time.monotonic()
        with self.lock:
            if now - self.swept > self.seconds:                 # (addresses that are no longer heard of are forgotten)
                self.calls = {k: t for k, t in self.calls.items() if now - t[-1] < self.seconds}
                self.swept = now
            times = self.calls.setdefault(key, collections.deque())
            while times and now - times[0] >= self.seconds:
                times.popleft()
            if len(times) >= self.most:
                return False
            times.append(now)
            return True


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
            CREATE INDEX IF NOT EXISTS players_key ON players(key_hash);
            CREATE INDEX IF NOT EXISTS players_name ON players(name COLLATE NOCASE);
            CREATE TABLE IF NOT EXISTS scores(player_id TEXT, game TEXT, rating INTEGER DEFAULT 1000,
                wins INTEGER DEFAULT 0, losses INTEGER DEFAULT 0, draws INTEGER DEFAULT 0, kills INTEGER DEFAULT 0,
                deaths INTEGER DEFAULT 0, seconds INTEGER DEFAULT 0, best_ap INTEGER DEFAULT 0, PRIMARY KEY(player_id, game));
        """)
        self._upgrade()
        self.matches = {}      # id -> dict (in memory: listings are short-lived)
        self.relay = None      # (ac4_relay.Relay: tells when the game of a listing through it is gone)
        self.reports = {}      # round id -> {player_id: (outcome, {kills, deaths, seconds, ap})}
        self.registrations = Limiter(REGISTER_PER_IP_HOUR, 3600)
        self.all_registrations = Limiter(REGISTER_PER_HOUR, 3600)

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
        if not self.registrations.allow(who(ip)):
            raise ApiError(429, "too many registrations from this address")
        if not self.all_registrations.allow("everybody"):
            raise ApiError(503, "too many new players, try again later")
        with self.lock:
            pid, key = secrets.token_hex(8), secrets.token_urlsafe(24)
            self.db.execute("INSERT INTO players(id,name,key_hash,created) VALUES(?,?,?,?)",
                            (pid, name, hashlib.sha256(key.encode()).hexdigest(), time.time()))
            self.db.commit()
            return pid, key

    def auth(self, key):
        if not key:
            raise ApiError(401, "missing X-Key")
        with self.lock:
            row = self.db.execute("SELECT id,name FROM players WHERE key_hash=?",
                                  (hashlib.sha256(key.encode()).hexdigest(),)).fetchone()
        if not row:
            raise ApiError(401, "unknown key")
        return row

    # -- matches --
    def expire(self):
        now = time.time()
        if self.relay:         # (a listing whose host's game is gone ends at once: nobody could join it)
            for v in self.matches.values():
                if v["relay"] and not v["closed"] and v["expires"] > 0 and self.relay.host_gone(v["id"]):
                    v["expires"] = 0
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
        if not isinstance(port, int) or isinstance(port, bool) or not 1 <= port <= 65535:
            raise ApiError(400, "port must be 1..65535")
        game = game_of(body.get("game"))
        if ":" in ip:          # (the game connects over IPv4 only: nobody could join)
            raise ApiError(400, "this server needs to be reached over IPv4 to list a match")
        with self.lock:
            self.expire()
            if sum(1 for v in self.matches.values() if who(v["ip"]) == who(ip) and not v["closed"]) >= MAX_LISTINGS_PER_IP:
                raise ApiError(429, "too many listings from this address")
            if len(self.matches) >= MAX_LISTINGS:
                raise ApiError(503, "the list is full, try again later")
            mid = secrets.token_hex(6)
            self.matches[mid] = dict(
                id=mid, host_id=pid, host_name=pname, ip=ip, port=port,
                name=plain(body.get("name", ""), 32), rules=plain(body.get("rules", ""), 32),
                version=plain(body.get("version", ""), 16), max_players=whole(body.get("max_players"), 2, MAX_PLAYERS, 2),
                players=1, participants={pid}, listed=time.time(), expires=time.time() + MATCH_TTL, closed=0, finished=0,
                counted=False, joined={}, game=game, rematch=body.get("rematch") is True, relay=body.get("relay") is True, open=True, round=0, round_at=0)
            return mid

    def host_match(self, mid, pid):
        """The match, for its host only. (Called with the lock held.)"""
        v = self.matches.get(mid)
        if not v:
            raise ApiError(404, "no such match")
        if v["host_id"] != pid:
            raise ApiError(403, "not your match")
        return v

    def heartbeat(self, mid, pid, body):
        with self.lock:
            self.expire()
            v = self.host_match(mid, pid)
            if v["closed"]:
                raise ApiError(410, "listing closed")
            v["expires"] = time.time() + MATCH_TTL
            told = whole(body.get("players"), 1, v["max_players"], None)
            if told:                                                 # (the host counts who is in its lobby: older games do not)
                v["players"], v["counted"] = told, True
                if told == 1 and not v["rematch"]:                   # nobody else is there: who had joined has left, and has no part in the match
                    gone = {p for p, at in v["joined"].items() if time.time() - at > JOIN_TIME}
                    v["participants"] -= gone
                    for p in gone:
                        del v["joined"][p]
            if isinstance(body.get("open"), bool):
                v["open"] = body["open"]

    def remove(self, mid, pid):
        with self.lock:
            v = self.host_match(mid, pid)
            v["closed"] = v["closed"] or time.time()
            v["finished"] = v["finished"] or v["closed"]
            v["expires"] = 0

    def list_matches(self, version, game):
        with self.lock:
            self.expire()
            return [dict(id=v["id"], host="" if v["relay"] else v["ip"], port=0 if v["relay"] else v["port"], name=v["name"], rules=v["rules"],
                         players=v["players"], max_players=v["max_players"], host_name=v["host_name"], version=v["version"])
                    for v in self.matches.values()
                    if v["game"] == game and v["open"] and not v["closed"] and v["players"] < v["max_players"] and (not version or v["version"] == version)]

    def join(self, mid, pid):
        with self.lock:
            v = self.matches.get(mid)
            if not v:
                raise ApiError(404, "no such match")
            if v["closed"] and pid not in v["participants"]:
                raise ApiError(410, "listing closed")
            # (pilots come and go in a rematch room, so who has been there says nothing about who is there now: its host counts them)
            full = len(v["participants"]) >= (MAX_ROOM_VISITORS if v["rematch"] or v["counted"] else v["max_players"])
            if not v["rematch"] and v["counted"]:                        # (its host counts: who left has made room)
                full = full or v["players"] >= v["max_players"]
            if full and pid not in v["participants"]:
                raise ApiError(409, "match is full")
            v["participants"].add(pid)
            if pid != v["host_id"]:
                v["joined"][pid] = time.time()
            if not v["rematch"]:                                         # a full match leaves the list
                v["players"] = min(v["players"] + 1, v["max_players"]) if v["counted"] else max(v["players"], len(v["participants"]))

    def report(self, mid, pid, outcome, body=None):
        if outcome not in ("win", "loss", "draw"):
            raise ApiError(400, "outcome must be win, loss or draw")
        body = body or {}
        with self.lock:
            self.expire()
            v = self.matches.get(mid)
            if not v or pid not in v["participants"]:
                raise ApiError(404, "no such match for this player")
            most = STATS[v["game"]]
            stats = {k: whole(body.get(k), 0, 10 ** 9, 0) for k in most}
            if any(stats[k] > most[k] for k in most):
                raise ApiError(400, "no match ends like that")
            if stats["seconds"] > time.time() - v["listed"] + CLOCK_SLACK:
                raise ApiError(400, "the match was not listed for that long")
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
        if sum(st["kills"] for _, st in reps.values()) > sum(st["deaths"] for _, st in reps.values()):
            return "disagreement: not counted"             # (every kill is somebody's death)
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
        with self.lock:
            return self._profile(name, limit, game)

    def _profile(self, name, limit, game):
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
        with self.lock:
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


def asked(query, name, most, default):
    """How many rows a request asks for."""
    text = (query.get(name) or [""])[0]
    if not text:
        return default
    if not re.fullmatch(r"[0-9]{1,6}", text):
        raise ApiError(400, name + " must be a number")
    return max(1, min(most, int(text)))


def make_handler(store, trust_proxy, relay):
    requests = Limiter(REQUESTS_PER_IP_MINUTE, 60)

    class H(BaseHTTPRequestHandler):
        server_version = "ac4-server"
        sys_version = ""
        timeout = QUIET_TIMEOUT

        def log_message(self, *a):
            pass

        def ip(self):
            """Who is asking. Behind a proxy that is the last entry of X-Forwarded-For, the one the proxy wrote itself: whatever comes
            before it was in the request already, so anybody can have written it."""
            if trust_proxy:
                said = ",".join(self.headers.get_all("X-Forwarded-For") or []).split(",")[-1].strip()
                try:
                    a = ipaddress.ip_address(said)
                    return str(getattr(a, "ipv4_mapped", None) or a)
                except ValueError:
                    pass
            return self.client_address[0]

        def send(self, code, obj):
            data = json.dumps(obj).encode()
            self.send_response(code)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def body(self):
            if self.headers.get("Transfer-Encoding"):
                raise ApiError(411, "send a Content-Length")
            lengths = self.headers.get_all("Content-Length") or ["0"]
            if len(lengths) != 1 or not re.fullmatch(r"[0-9]{1,9}", lengths[0].strip()):
                raise ApiError(400, "bad Content-Length")
            n = int(lengths[0])
            if n > MAX_BODY:
                raise ApiError(413, "body too large")
            if not n:
                return {}
            try:
                b = json.loads(self.rfile.read(n))
            except (ValueError, RecursionError):
                raise ApiError(400, "bad JSON")
            if not isinstance(b, dict):
                raise ApiError(400, "body must be an object")
            return b

        def handle_any(self, method):
            try:
                if not requests.allow(who(self.ip())):
                    raise ApiError(429, "too many requests from this address")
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
                    return self.send(200, store.leaderboard(asked(q, "limit", 100, 50), game))
                if method == "GET" and len(parts) == 2 and parts[0] == "pilots":
                    return self.send(200, store.profile(parts[1], asked(q, "limit", 50, 10), game))
                if method == "POST" and parts == ["players"]:
                    name = self.body().get("name")
                    name = name.strip() if isinstance(name, str) else ""
                    if not NAME_RE.fullmatch(name):
                        raise ApiError(400, "name: 1-24 letters, digits, space . _ -")
                    pid, k = store.register(name, self.ip())
                    return self.send(201, {"player_id": pid, "key": k})
                pid, pname = store.auth(key)
                if method == "GET" and parts == ["matches"]:         # (hosts' addresses: for players only)
                    listed = store.list_matches((q.get("version") or [""])[0], game)
                    for m in listed:
                        if not m["host"]:                            # (through the server: a key of this player's for it)
                            m["key"] = relay.match_key(m["id"], pid).hex()
                    return self.send(200, listed)
                if method == "POST" and parts == ["matches"]:
                    body = self.body()
                    if body.get("sealed") != SEALED:
                        raise ApiError(426, TOO_OLD)
                    mid = store.create_match(pid, pname, self.ip(), body)
                    reply = {"id": mid, "ttl": MATCH_TTL}
                    if body.get("relay") is True:
                        reply["relay"], reply["room_key"] = relay.token(pid, mid), relay.room_key(mid).hex()
                        if not reply["relay"]:
                            store.remove(mid, pid)
                            raise ApiError(503, "too many players online, try again later")
                    return self.send(201, reply)
                if method == "POST" and parts == ["relay"]:
                    if self.body().get("sealed") != SEALED:
                        raise ApiError(426, TOO_OLD)
                    token = relay.token(pid)
                    if not token:
                        raise ApiError(503, "too many players online, try again later")
                    return self.send(200, {"token": token})
                if len(parts) >= 2 and parts[0] == "matches":
                    mid = parts[1]
                    if len(parts) == 2 and method == "PUT":
                        store.heartbeat(mid, pid, self.body())
                        return self.send(200, {"ttl": MATCH_TTL})
                    if len(parts) == 2 and method == "DELETE":
                        store.remove(mid, pid)
                        return self.send(200, {"ok": True})
                    if len(parts) == 3 and parts[2] == "join" and method == "POST":
                        store.join(mid, pid)
                        return self.send(200, {"ok": True})
                    if len(parts) == 3 and parts[2] == "result" and method == "POST":
                        return self.send(200, {"status": store.report(mid, pid, (b := self.body()).get("outcome"), b)})
                raise ApiError(404, "not found")
            except ApiError as e:
                self.send(e.code, {"error": e.msg})
            except (TimeoutError, ConnectionError):
                self.close_connection = True                         # (gone or too slow: nobody to answer)
            except Exception as e:  # never leak internals
                print("error:", repr(e), flush=True)
                self.send(500, {"error": "server error"})

        do_GET = lambda self: self.handle_any("GET")
        do_POST = lambda self: self.handle_any("POST")
        do_PUT = lambda self: self.handle_any("PUT")
        do_DELETE = lambda self: self.handle_any("DELETE")

    return H


class Server(ThreadingHTTPServer):
    """Keeps the number and the life of connections within limits."""
    daemon_threads = True
    request_queue_size = 64
    per_ip = MAX_CONNECTIONS_PER_IP    # (None behind a proxy: every connection is the proxy's)

    def __init__(self, *args):
        self.open_lock = threading.Lock()
        self.open = {}         # socket -> (address, when it came)
        super().__init__(*args)

    def process_request(self, request, client_address):
        ip = who(client_address[0])
        with self.open_lock:
            full = len(self.open) >= MAX_CONNECTIONS or (
                self.per_ip is not None and sum(1 for a, _ in self.open.values() if a == ip) >= self.per_ip)
            if not full:
                self.open[request] = (ip, time.monotonic())
        if full:
            return self.shutdown_request(request)
        super().process_request(request, client_address)

    def shutdown_request(self, request):
        with self.open_lock:
            self.open.pop(request, None)
        super().shutdown_request(request)

    def service_actions(self):
        """(Called about twice a second.) Cuts off connections that have lasted too long, however busy they look."""
        now = time.monotonic()
        with self.open_lock:
            for request, (_, since) in self.open.items():
                if now - since > CONNECTION_LIFE:
                    try:
                        request.shutdown(socket.SHUT_RDWR)         # (its thread wakes up and closes it)
                    except OSError:
                        pass

    def handle_error(self, request, client_address):
        pass                   # (a connection that broke off; what goes wrong in a request is printed by the handler)


def serve(port=8080, db="leaderboard.db", trust_proxy=False, host="0.0.0.0", relay_port=None):
    store = Store(db)
    relay = Relay(port if relay_port is None else relay_port, host)
    store.relay = relay
    srv = Server((host, port), make_handler(store, trust_proxy, relay))
    srv.relay = relay
    if trust_proxy:
        srv.per_ip = None
    return srv, store


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=int(os.environ.get("AC4_PORT", "8080")))
    ap.add_argument("--relay-port", type=int, default=int(os.environ.get("AC4_RELAY_PORT") or os.environ.get("AC4_PORT", "8080")),
                    help="the UDP port players are brought together on; from outside it must have the number players type (443 if none)")
    ap.add_argument("--db", default=os.environ.get("AC4_DB", "leaderboard.db"))
    ap.add_argument("--trust-proxy", action="store_true", default=os.environ.get("AC4_TRUST_PROXY") == "1", help="take the client's address from the last entry of X-Forwarded-For (only behind your own proxy, and only if nothing else can reach this port)")
    a = ap.parse_args()
    srv, _ = serve(a.port, a.db, a.trust_proxy, relay_port=a.relay_port)
    print(f"ac4 server on port {a.port}, UDP {srv.relay.port}, database {a.db}", flush=True)
    srv.serve_forever()
