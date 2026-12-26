#!/usr/bin/env python3
"""Matchmaking and leaderboard server for Armored Core 4 and Armored Core: For Answer (Python standard library only).

Matchmaking: a host lists its match, searchers fetch the list. The server then brings the two together over UDP, so that
no player has to forward a port, and passes the match's datagrams on where the players cannot reach each other (ac4_relay.py).
Leaderboards: win/loss results, counted only when the players of a match report outcomes that agree. Only RANKED MATCH counts there: its
players are put together by the server (class Queue), and each time they are, one match counts. Matches of two and of more have a
leaderboard each. Every counted match, ranked or not, is in the pilots' statistics.
Who played is for the host to say (vouches): only the pilots its game played with can report. The reports have to agree on the match's length
and on the AP every pilot had left. A ranked match between pilots on one address counts for the statistics only, and the more often the
same pilots meet, the fewer points it gives.
The games watch each other in the match, and a report says whose game did what no game can do (caught). Such a match does not count, every
one of its pilots is told, and it is written down for whoever runs the server, who decides what comes of it (ac4_admin.py caught).
Whoever runs the server can ban a pilot, take a result back and give a pilot a new key: ac4_admin.py.
Server list: a server can keep the list of all servers (ac4_directory.py), which the games show with their ping.

Each listing, ranking and pilot page belongs to one game: "ac4" (what a client that names none gets)
or "acfa". A listing made with rematch: true is a room that stays for several matches: its results are
counted round after round, each once every player of the round has reported.

Run:  python ac4_server.py [--port 8080] [--relay-port 8080] [--db leaderboard.db] [--trust-proxy]
API (JSON):
  POST   /v1/players                 {name}                      -> {player_id, key, name}   (no two pilots have one name: a taken
                                                                 one gets a number, "Heero 2")
  POST   /v1/matches      (X-Key)    {port, name, rules, max_players, version, game, rematch, relay, sealed: 2, vouches, host_ping}
                                                                 -> {id, ttl, relay, room_key}
                                                                 (host_ping: the host's own to this server, in milliseconds, as its game
                                                                 measured it; the list passes it on. Older games send none)
  PUT    /v1/matches/<id> (X-Key)    {players, open, host_ping}  heartbeat (host), keeps the listing alive; open: false hides it
                                    {playing, round}             (a host that listed with vouches: true, as each match begins) the pilots in
                                                                 it but the host, by the ids PEER gave for them, and the number of the match,
                                                                 from 1: reports are taken from them and the host alone
  DELETE /v1/matches/<id> (X-Key)                                host removes the listing
  GET    /v1/matches?version=V&game=G (X-Key)                    -> [{id, host, port, name, rules, players, max_players, host_name, host_ping, key}]
                                                                 (no host_ping: the host's game did not send one)
                                                                 (relay: true: the match is joined through ac4_relay.py only; the reply
                                                                 has the host's token for it, and the list does not show the address.
                                                                 room_key and key: what the games make the match's keys with, see
                                                                 ac4_relay.py; key is this player's own for that match)
  POST   /v1/relay        (X-Key)    {sealed: 2}                 -> {token}: a searching player's, for ac4_relay.py
  (sealed: 2 says the game seals its matches. A game that does not is told to update: its matches could be read and changed on the way.)
  POST   /v1/matches/<id>/join (X-Key) {password}                a joining player registers (needed to report a result). A private room
                                                                 is listed with private: true, without a key, and only for games that
                                                                 ask with ?private=1; its host got the password when listing it, and
                                                                 the reply to the right password has the key. With meet: true the reply
                                                                 also has {own_room, own_key, members: [{room, key, player}]}: what the
                                                                 pilots of a room reach each other with (ac4_relay.py, enter)
  POST   /v1/matches/<id>/host (X-Key) {host_ping}               a pilot who is in the room, and whom the games have made its host because
                                                                 the host has left, takes the listing over: the same id, the same
                                                                 password, the same results -> {ttl, room_key, round, password}
                                                                 (409: the host is still there, ask again; 410: the room is over)
  POST   /v1/matches/<id>/result (X-Key) {outcome: "win"|"loss"|"draw", kills, deaths, seconds, ap, players, shots, parts, schematic, others,
                                                                 place, caught}
                                                                 each player reports; counted when the reports agree (players: how many
                                                                 were in the round; parts: the names of the parts of the AC used;
                                                                 others: [outcome, ap] of every other pilot, as this copy saw them;
                                                                 place: the pilot's place in the match, the same on every copy;
                                                                 caught: [place, cheat] of who was seen cheating)
                                                                 -> {status, again: "yes" (say it again in a few seconds: the others'
                                                                 reports are not in), caught: <cheat>, who: "you"|"other"}
  POST   /v1/ranked       (X-Key)    {game, version, rules, size, sealed: 2} -> {ticket}: waits for opponents of about the same
                                                                 rating who asked for the same
  GET    /v1/ranked/<ticket> (X-Key)                             -> {state: "wait"} | {state: "host"}: list the match, with ranked: <ticket>
                                                                 | {state: "join", id, key}: join that match. Asked every few seconds:
                                                                 who stops asking has left
  DELETE /v1/ranked/<ticket> (X-Key)                             stops waiting
  GET    /v1/leaderboard?limit=N&game=G&board=duel|multi         -> [{rank, name, rating, wins, losses}] (duel: matches of two)
  GET    /v1/pilots/<name>?limit=N&game=G                        -> one pilot's totals and recent matches
  GET    /v1/pilots/<name>/statistics?game=G                     -> shots, average AP left on a win, the parts and schematics used most
  POST   /v1/servers                 {address} or {port}         a server asks to be on the list (only where it is kept: ac4_directory.py)
  GET    /v1/servers                                             -> [{name, address, fingerprint}]
  GET    /v1/about                                               -> {name, listed}: what the list says of this server
  GET    /v1/health

It is meant to stand on the open internet, so it takes nothing on trust. Hosts' addresses are shown to registered players only;
requests, connections, listings and registrations are limited for each address; a connection that dawdles is cut off; and a
report that says more than its match allows is refused.
"""
import argparse, collections, os, hashlib, ipaddress, json, re, secrets, socket, sqlite3, sys, threading, time, unicodedata
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs, unquote
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))   # (python -I leaves it out)
from ac4_relay import Relay
import ac4_directory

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
TAKE_OVER_TTL = 120     # seconds a room whose host has left waits for the pilot who hosts it next
GAMES = ("ac4", "acfa")
MAX_PLAYERS = 8
MAX_ROOM_VISITORS = 64  # pilots a rematch room, or one whose host counts its players, remembers
JOIN_TIME = 15          # seconds a pilot who joined may need until the host's game counts them
# The most a report may say. AP: the head, core, arms and legs with the most of it, in the regulation where they have the most (Armored
# Core 4: 1.60, For Answer: 1.10). Armored Core 4 has one life for each pilot (report() allows kills by it); For Answer has matches with respawning.
STATS = {"ac4": {"kills": 1, "deaths": 1, "seconds": 86400, "ap": 53660},
         "acfa": {"kills": 99, "deaths": 99, "seconds": 86400, "ap": 59178}}
MOST_SHOTS = 100000     # (a match's shots: more than any AC carries, with respawning)
MOST_PARTS = 40         # (the names of an AC's parts)
QUEUE_TTL = 15          # seconds a waiting player may stay silent
GROUP_TTL = 90          # seconds from being put together until the match is listed
MAX_WAITING = 1000
CLOSE_RATING, WIDER_EACH_SECOND = 100, 10    # how far apart ratings may be, and how much further with each second waited
PASSWORD_LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"    # (none that look alike)
PASSWORD_LENGTH = 6
PASSWORD_TRIES = 6      # a minute, for one address and room
SERVER_CALLS = 10       # registrations with the server list a minute, from one address
BOARDS = ("duel", "multi")
CLOCK_SLACK = 60        # seconds a match may claim beyond the time since it was listed
MATCH_SLACK = 10        # ... and beyond the time since its host said that it begins
LENGTH_SLACK = 5        # seconds two reports of one match may differ by (two games' own were always the same, on one PC)
AP_SLACK = 5000         # AP a pilot may have left on one copy more than on another: about one hit, the last one on its way (the same)
FULL_POINTS = 3         # ranked matches between the same opponents that give all their points, within SAME_OPPONENT; each one more gives half
SAME_OPPONENT = 86400   # of the one before
NAME_RE = re.compile(r"[\w .\-]{1,24}")
TEXT_RE = re.compile(r"[^\w .\-]")
PART_RE = re.compile(r"[\x20-\x7e]{1,32}")     # (what an AC's part or schematic is called; no quotes, brackets or backslashes: PLAIN_RE)
CHEAT_RE = re.compile(r"[a-z]{1,16}")
MOST_CAUGHT = 64        # (what one report may have seen: eight pilots, and a handful of cheats)
PLAIN_RE = re.compile(r'["\\{}\[\]<>]')


def plain(value, n):
    return TEXT_RE.sub("", str(value))[:n]


def name_key(name):
    """What makes two names the same: not capitals, nor letters and spaces that only look different."""
    return " ".join(unicodedata.normalize("NFKC", name).casefold().split())


def whole(value, low, high, default):
    """A number from a client's JSON, kept between low and high (default if it is not a whole number)."""
    return max(low, min(high, value)) if isinstance(value, int) and not isinstance(value, bool) else default


MAX_LISTINGS_PER_IP = 3
MAX_PING = 9999             # milliseconds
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
DISAGREE = "disagreement: not counted"
CHEATING = "not counted: cheating was seen"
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
            CREATE INDEX IF NOT EXISTS history_match ON history(match_id);
            CREATE INDEX IF NOT EXISTS players_key ON players(key_hash);
            CREATE INDEX IF NOT EXISTS players_name ON players(name COLLATE NOCASE);
            CREATE TABLE IF NOT EXISTS ranked(player_id TEXT, game TEXT, board TEXT, rating INTEGER DEFAULT 1000,
                wins INTEGER DEFAULT 0, losses INTEGER DEFAULT 0, draws INTEGER DEFAULT 0, kills INTEGER DEFAULT 0,
                deaths INTEGER DEFAULT 0, seconds INTEGER DEFAULT 0, best_ap INTEGER DEFAULT 0, PRIMARY KEY(player_id, game, board));
            CREATE TABLE IF NOT EXISTS statistics(player_id TEXT, game TEXT, shots INTEGER DEFAULT 0, ap_on_wins INTEGER DEFAULT 0,
                wins_with_ap INTEGER DEFAULT 0, PRIMARY KEY(player_id, game));
            CREATE TABLE IF NOT EXISTS used(player_id TEXT, game TEXT, kind TEXT, name TEXT, count INTEGER DEFAULT 0,
                PRIMARY KEY(player_id, game, kind, name));
            CREATE TABLE IF NOT EXISTS caught(match_id TEXT, player_id TEXT, seen_by TEXT, cheat TEXT, game TEXT, at REAL,
                PRIMARY KEY(match_id, player_id, seen_by, cheat));
            CREATE TABLE IF NOT EXISTS scores(player_id TEXT, game TEXT, rating INTEGER DEFAULT 1000,
                wins INTEGER DEFAULT 0, losses INTEGER DEFAULT 0, draws INTEGER DEFAULT 0, kills INTEGER DEFAULT 0,
                deaths INTEGER DEFAULT 0, seconds INTEGER DEFAULT 0, best_ap INTEGER DEFAULT 0, PRIMARY KEY(player_id, game));
        """)
        self._upgrade()
        self.matches = {}      # id -> dict (in memory: listings are short-lived)
        self.relay = None      # (ac4_relay.Relay: tells when the game of a listing through it is gone)
        self.tries = Limiter(PASSWORD_TRIES, 60)
        self.queue = Queue(self.rating_of)
        self.reports = {}      # round id -> {player_id: (outcome, {kills, deaths, seconds, ap})}
        self.registrations = Limiter(REGISTER_PER_IP_HOUR, 3600)
        self.all_registrations = Limiter(REGISTER_PER_HOUR, 3600)

    def _upgrade(self):
        """Databases from before the server knew two games kept Armored Core 4's totals in the players table."""
        version = self.db.execute("PRAGMA user_version").fetchone()[0]
        if version < 1:
            have = self._columns("players")
            old = [c if c in have else "0" for c in ("draws", "kills", "deaths", "seconds", "best_ap")]
            self.db.execute("INSERT OR IGNORE INTO scores SELECT id,'ac4',rating,wins,losses,%s FROM players WHERE wins+losses+%s>0"
                            % (",".join(old), old[0]))
            if "game" not in self._columns("history"):
                self.db.execute("ALTER TABLE history ADD COLUMN game TEXT DEFAULT 'ac4'")
            self.db.execute("PRAGMA user_version=1")
            self.db.commit()
        if version < 2:
            self._upgrade_names_and_results()

    def _columns(self, table):
        return {r[1] for r in self.db.execute("PRAGMA table_info(%s)" % table)}

    def _upgrade_names_and_results(self):
        """Databases from before pilots' names were unique, and before a result could be taken back: of the pilots with one name the oldest
        keeps it. What a result changed is written down with it from now on (change: the rating; NULL: a result from before that)."""
        for table, columns in (("players", ("name_key TEXT", "banned REAL DEFAULT 0", "test INTEGER DEFAULT 0")),
                               ("history", ("board TEXT DEFAULT ''", "change INTEGER", "shots INTEGER", "flown TEXT"))):
            have = self._columns(table)
            for column in columns:
                if column.split()[0] not in have:
                    self.db.execute("ALTER TABLE %s ADD COLUMN %s" % (table, column))
        self.db.execute("UPDATE players SET name_key=NULL")
        self.db.execute("CREATE UNIQUE INDEX IF NOT EXISTS players_one_name ON players(name_key)")
        everybody = self.db.execute("SELECT id,name FROM players ORDER BY created, rowid").fetchall()
        again = []
        for pid, name in everybody:                                  # (first who keeps a name, so that no number takes somebody else's)
            try:
                self.db.execute("UPDATE players SET name_key=? WHERE id=?", (name_key(name), pid))
            except sqlite3.IntegrityError:
                again.append((pid, name))
        for pid, name in again:
            free = self._free_name(name)
            self.db.execute("UPDATE players SET name=?, name_key=? WHERE id=?", (free, name_key(free), pid))
            print("pilot %s: the name '%s' was taken, now '%s'" % (pid, name, free), flush=True)
        self.db.execute("PRAGMA user_version=2")
        self.db.commit()

    def _free_name(self, name):
        """This name, or with the first number behind it that makes it nobody's."""
        free, n = name, 1
        while self.db.execute("SELECT 1 FROM players WHERE name_key=?", (name_key(free),)).fetchone():
            n += 1
            free = "%s %d" % (name[:23 - len(str(n))].rstrip(), n)
        return free

    # -- players --
    def register(self, name, ip):
        if not self.registrations.allow(who(ip)):
            raise ApiError(429, "too many registrations from this address")
        if not self.all_registrations.allow("everybody"):
            raise ApiError(503, "too many new players, try again later")
        with self.lock:
            pid, key = secrets.token_hex(8), secrets.token_urlsafe(24)
            name = self._free_name(name)
            self.db.execute("INSERT INTO players(id,name,name_key,key_hash,created) VALUES(?,?,?,?,?)",
                            (pid, name, name_key(name), hashlib.sha256(key.encode()).hexdigest(), time.time()))
            self.db.commit()
            return pid, key, name

    def auth(self, key):
        if not key:
            raise ApiError(401, "missing X-Key")
        with self.lock:
            row = self.db.execute("SELECT id,name,banned FROM players WHERE key_hash=?",
                                  (hashlib.sha256(key.encode()).hexdigest(),)).fetchone()
        if not row:
            raise ApiError(401, "unknown key")
        if row[2]:
            raise ApiError(403, "this pilot is banned from this server")
        return row[:2]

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
        ranked = body.get("ranked")
        if ":" in ip:          # (the game connects over IPv4 only: nobody could join)
            raise ApiError(400, "this server needs to be reached over IPv4 to list a match")
        with self.lock:
            self.expire()
            if sum(1 for v in self.matches.values() if who(v["ip"]) == who(ip) and not v["closed"]) >= MAX_LISTINGS_PER_IP:
                raise ApiError(429, "too many listings from this address")
            group = self.queue.group_of(ranked, pid, game) if ranked is not None else None
            if group and group.match:
                raise ApiError(409, "that match is listed already")
            if len(self.matches) >= MAX_LISTINGS:
                raise ApiError(503, "the list is full, try again later")
            mid = secrets.token_hex(6)
            self.matches[mid] = dict(
                id=mid, host_id=pid, host_name=pname, ip=ip, port=port,
                name=plain(body.get("name", ""), 32), rules=plain(body.get("rules", ""), 32),
                version=plain(body.get("version", ""), 16), max_players=whole(body.get("max_players"), 2, MAX_PLAYERS, 2),
                players=1, participants={pid}, listed=time.time(), expires=time.time() + MATCH_TTL, closed=0, finished=0,
                counted=False, joined={}, game=game, rematch=body.get("rematch") is True, relay=body.get("relay") is True, open=True, round=0, round_at=0,
                ranked=group is not None, vouches=body.get("vouches") is True, playing=None, settled=False, cheats={}, ips={pid: {who(ip)}},
                password="".join(secrets.choice(PASSWORD_LETTERS) for _ in range(PASSWORD_LENGTH)) if body.get("private") is True and not group else "")
            self.matches[mid]["ping"] = whole(body.get("host_ping"), 0, MAX_PING, None)
            if group:                                                    # (who plays is settled: nobody else can join it or see it)
                v = self.matches[mid]
                v["participants"], v["max_players"], v["rematch"] = set(group.pids), len(group.pids), False
                group.match = mid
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
                if told == 1 and not v["rematch"] and not v["ranked"]:                   # nobody else is there: who had joined has left, and has no part in the match
                    gone = {p for p, at in v["joined"].items() if time.time() - at > JOIN_TIME}
                    v["participants"] -= gone
                    for p in gone:
                        del v["joined"][p]
            v["ping"] = whole(body.get("host_ping"), 0, MAX_PING, v["ping"])
            if isinstance(body.get("open"), bool):
                v["open"] = body["open"]
            if v["vouches"] and "playing" in body:
                self._begin(v, body["playing"], body.get("round"))

    def _begin(self, v, playing, number):
        """The host's game says who is in the match that begins (told again until it is answered: the same number is the same match)."""
        if not isinstance(playing, list) or not isinstance(number, int) or isinstance(number, bool) or number < 1:
            raise ApiError(400, "playing: the pilots' ids, round: the match's number")
        if number <= v["round"]:
            return
        there = {self.relay.player_id(p).hex(): p for p in v["participants"] if p != v["host_id"]}
        pids = {there.get(i) for i in playing if isinstance(i, str)}
        if not pids or None in pids or len(pids) != len(playing) or len(pids) >= v["max_players"]:
            raise ApiError(400, "not the pilots of this match")
        v["playing"], v["settled"], v["cheats"] = pids | {v["host_id"]}, False, {}
        v["round"], v["round_at"] = number, time.time()
        self.reports.pop(v["id"], None)

    def remove(self, mid, pid):
        with self.lock:
            v = self.host_match(mid, pid)
            v["closed"] = v["closed"] or time.time()
            v["finished"] = v["finished"] or v["closed"]
            v["expires"] = 0

    def take_over(self, mid, pid, pname, ip, body):
        """The host has left, and this pilot's game hosts the room now. What the server knows of it stays as it was."""
        with self.lock:
            self.expire()
            v = self.matches.get(mid)
            if not v or pid not in v["participants"]:
                raise ApiError(404, "no such match for this player")
            if v["host_id"] != pid:
                if v["ranked"] and v["playing"]:                         # (a ranked room is over with its one match)
                    raise ApiError(410, "listing closed")
                if v["closed"] and time.time() - v["closed"] > TAKE_OVER_TTL:
                    raise ApiError(410, "listing closed")
                if not v["relay"] or not v["closed"] and not self.relay.host_gone(mid):
                    raise ApiError(409, "the host is still there")
                if not self.relay.take_over(mid, pid):
                    raise ApiError(409, "not in this room")
                v.update(host_id=pid, host_name=pname, ip=ip, closed=0, finished=0, open=False, ping=None)   # (open: its first heartbeat says)
                v["joined"].pop(pid, None)
            elif v["closed"]:
                raise ApiError(410, "listing closed")
            v["ping"] = whole(body.get("host_ping"), 0, MAX_PING, v["ping"])
            v["expires"] = time.time() + MATCH_TTL
            return {"ttl": MATCH_TTL, "round": v["round"], **({"password": v["password"]} if v["password"] else {})}

    def password(self, mid):
        with self.lock:
            return self.matches[mid]["password"]

    def list_matches(self, version, game, private=False):
        with self.lock:
            self.expire()
            return [dict(id=v["id"], host="" if v["relay"] else v["ip"], port=0 if v["relay"] else v["port"], name=v["name"], rules=v["rules"],
                         players=v["players"], max_players=v["max_players"], host_name=v["host_name"], version=v["version"],
                         **({"private": True} if v["password"] else {}), **({} if v["ping"] is None else {"host_ping": v["ping"]}))
                    for v in self.matches.values()
                    if v["game"] == game and v["open"] and not v["ranked"] and (private or not v["password"]) and not v["closed"] and v["players"] < v["max_players"] and (not version or v["version"] == version)]

    def join(self, mid, pid, password=None, ip=""):
        """True if the player gets the match's key with this (the others came with the list)."""
        with self.lock:
            v = self.matches.get(mid)
            if not v:
                raise ApiError(404, "no such match")
            if v["ranked"] and pid not in v["participants"]:
                raise ApiError(403, "a ranked match is for the players the server put together")
            if v["closed"] and pid not in v["participants"]:
                raise ApiError(410, "listing closed")
            if v["password"] and pid not in v["participants"]:
                if not self.tries.allow((mid, who(ip))):
                    raise ApiError(429, "too many wrong passwords, wait a minute")
                if not isinstance(password, str) or not secrets.compare_digest(password.strip().upper().encode("utf-8", "replace"), v["password"].encode()):
                    raise ApiError(403, "wrong password")
            # (pilots come and go in a rematch room, so who has been there says nothing about who is there now: its host counts them)
            full = len(v["participants"]) >= (MAX_ROOM_VISITORS if v["rematch"] or v["counted"] else v["max_players"])
            if not v["rematch"] and v["counted"]:                        # (its host counts: who left has made room)
                full = full or v["players"] >= v["max_players"]
            if full and pid not in v["participants"]:
                raise ApiError(409, "match is full")
            v["participants"].add(pid)
            v["ips"].setdefault(pid, set()).add(who(ip))
            if pid != v["host_id"]:
                v["joined"][pid] = time.time()
            if not v["rematch"]:                                         # a full match leaves the list
                v["players"] = min(v["players"] + 1, v["max_players"]) if v["counted"] else max(v["players"], len(v["participants"]))
            return bool(v["password"]) and v["relay"]

    def report(self, mid, pid, outcome, body=None, ip=""):
        if outcome not in ("win", "loss", "draw"):
            raise ApiError(400, "outcome must be win, loss or draw")
        body = body or {}
        with self.lock:
            self.expire()
            v = self.matches.get(mid)
            if not v or pid not in v["participants"]:
                raise ApiError(404, "no such match for this player")
            if v["vouches"] and not v["playing"]:
                raise ApiError(409, "the host has not said who plays")
            if v["vouches"] and pid not in v["playing"]:
                raise ApiError(403, "the host says this pilot did not play")
            if ip:
                v["ips"].setdefault(pid, set()).add(who(ip))
            most = dict(STATS[v["game"]])
            if v["game"] == "ac4":                                       # (one life each)
                most["kills"] = v["max_players"] - 1
            stats = {k: whole(body.get(k), 0, 10 ** 9, 0) for k in most}
            shots = whole(body.get("shots"), 0, 10 ** 9, 0)
            if shots > MOST_SHOTS:
                raise ApiError(400, "no match has so many shots")
            if any(stats[k] > most[k] for k in most):
                raise ApiError(400, "no match ends like that")
            if stats["seconds"] > time.time() - v["listed"] + CLOCK_SLACK:
                raise ApiError(400, "the match was not listed for that long")
            if v["vouches"] and stats["seconds"] > time.time() - v["round_at"] + MATCH_SLACK:
                raise ApiError(400, "the match did not last that long")
            stats.update(shots=shots, parts=part_names(body.get("parts")), schematic=(part_names([body.get("schematic")]) or [""])[0],
                         others=others_seen(body.get("others"), v["max_players"]), **cheating_seen(body))
            if v["vouches"]:
                return self._report_vouched(v, pid, outcome, stats)
            if v["rematch"]:
                return self._report_round(v, pid, outcome, stats, whole(body.get("players"), 2, MAX_PLAYERS, 2))
            if self.db.execute("SELECT 1 FROM counted WHERE match_id=?", (mid,)).fetchone():
                return "already counted"
            if not v["finished"]:
                v["finished"] = time.time(); v["closed"] = v["closed"] or v["finished"]
            reps = self.reports.setdefault(mid, {})
            reps[pid] = (outcome, stats)
            if v["ranked"]:
                return self._settle(mid, v, reps, len(v["participants"]))
            return self._settle(mid, v, reps, whole(body.get("players"), 2, v["max_players"], 2))

    def _report_vouched(self, v, pid, outcome, stats):
        """A match whose host has said who plays: every one of them reports once, and nobody else."""
        rid = "%s#%d" % (v["id"], v["round"]) if v["rematch"] else v["id"]
        if v["cheats"]:                                                  # (who comes later is told too, and may have seen it as well)
            reps = self.reports.setdefault(v["id"], {})
            reps.setdefault(pid, (outcome, stats))
            self._write_down(rid, v, reps)
            return CHEATING
        if v["settled"]:
            return "already counted" if self.db.execute("SELECT 1 FROM counted WHERE match_id=?", (rid,)).fetchone() else DISAGREE
        if v["ranked"] and v["playing"] != v["participants"]:
            return "not counted: not everybody who was put together played"
        if not v["rematch"] and not v["finished"]:
            v["finished"] = time.time(); v["closed"] = v["closed"] or v["finished"]
        reps = self.reports.setdefault(v["id"], {})
        if pid in reps:
            return WAITING
        reps[pid] = (outcome, stats)
        status = self._settle(rid, v, reps, len(v["playing"]))
        if status != WAITING:
            v["settled"] = True
            if status != CHEATING:
                self.reports.pop(v["id"], None)
        return status

    def _write_down(self, rid, v, reps):
        """Who was seen cheating, by whom. A report names a place in the match; whose it is, every pilot's own report says."""
        pids, v["cheats"] = v["playing"] or v["participants"], {}
        self.db.execute("DELETE FROM caught WHERE match_id=?", (rid,))   # (a later report can show that it was somebody else, or not certain)
        for seen_by, (_, st) in reps.items():
            for place, cheat in st["caught"]:
                others = [p for p in pids if p != seen_by]
                there = others if len(others) == 1 else [p for p in others if p in reps and reps[p][1]["place"] == place]
                missing = [p for p in others if p not in reps]
                if not there and len(missing) == 1 and all(r[1]["place"] is not None for r in reps.values()):
                    there = missing                                      # (everybody else is somewhere else)
                who_did = there[0] if len(there) == 1 else ""            # ("": not known, or two pilots say that they were there)
                v["cheats"].setdefault(who_did, cheat)
                self.db.execute("INSERT OR IGNORE INTO caught VALUES(?,?,?,?,?,?)", (rid, who_did, seen_by, cheat, v["game"], time.time()))
        self.db.commit()

    def about_report(self, mid, pid, status):
        """What the pilot's game is told besides the status of its report."""
        with self.lock:
            v = self.matches.get(mid)
            if not v:
                return {}
            if status == WAITING and v["vouches"]:                       # (elsewhere a second report could be taken for the next match's)
                return {"again": "yes"}
            if status != CHEATING or not v["cheats"]:
                return {}
            own = v["cheats"].get(pid)
            return {"caught": own or next(iter(v["cheats"].values())), "who": "you" if own else "other"}

    def _report_round(self, v, pid, outcome, stats, size):
        """A room that stays for several matches. A report belongs to the round in hand, or starts the next one when that
        round is settled, already has this pilot's report, or has waited too long for the others."""
        now = time.time()
        reps = self.reports.get(v["id"])
        if not reps or pid in reps or now - v["round_at"] > ROUND_TTL:
            v["round"] += 1
            v["round_at"] = now
            v["cheats"] = {}
            reps = self.reports[v["id"]] = {}
        reps[pid] = (outcome, stats)
        status = self._settle("%s#%d" % (v["id"], v["round"]), v, reps, size)
        if status != WAITING:
            self.reports.pop(v["id"], None)
        return status

    def _settle(self, rid, v, reps, size):
        """Counts a round once its reports are in and agree: in the pilots' statistics, and on the leaderboard if it was ranked."""
        if any(st["caught"] for _, st in reps.values()):
            self._write_down(rid, v, reps)
            return CHEATING
        game, side = v["game"], {o: [p for p, (got, _) in reps.items() if got == o] for o in ("win", "loss", "draw")}
        if size == 2 and (len(side["win"]) > 1 or len(side["loss"]) > 1):
            return DISAGREE
        if len(reps) < size:
            return WAITING
        if sum(st["kills"] for _, st in reps.values()) > sum(st["deaths"] for _, st in reps.values()):
            return DISAGREE                                # (every kill is somebody's death)
        if not same_match(reps):
            return DISAGREE
        board = ("duel" if size == 2 else "multi") if v["ranked"] else ""
        shared = board and self._share_an_address(v, list(reps))
        if shared:
            board = ""
        if len(side["draw"]) == len(reps):
            change = {p: 0 for p in reps}                  # everybody reports a draw: no rating change
        elif side["win"] and side["loss"] and not side["draw"]:
            change = self._rating_changes(game, board, side["win"], side["loss"]) if board else {p: 0 for p in reps}
        else:
            return DISAGREE
        names = {p: self.db.execute("SELECT name FROM players WHERE id=?", (p,)).fetchone()[0] for p in reps}
        for p, (outcome, st) in reps.items():
            self.db.execute("INSERT OR IGNORE INTO scores(player_id,game) VALUES(?,?)", (p, game))
            add = ("%s=%s+1, kills=kills+?, deaths=deaths+?, seconds=seconds+?, best_ap=MAX(best_ap,?)" % ((COLUMN[outcome],) * 2))
            sums = (st["kills"], st["deaths"], st["seconds"], st["ap"])
            self.db.execute("UPDATE scores SET " + add + " WHERE player_id=? AND game=?", sums + (p, game))
            if board:
                self._row(p, game, board)
                self.db.execute("UPDATE ranked SET rating=rating+?, " + add + " WHERE player_id=? AND game=? AND board=?",
                                (change[p],) + sums + (p, game, board))
            self._use(p, game, outcome, st)
            # (the pilots on the other side; in a draw, everybody else)
            others = [q for q in reps if q != p and (outcome == "draw" or reps[q][0] != outcome)]
            opponent = names[others[0]] + (" +%d" % (len(others) - 1) if len(others) > 1 else "")
            self.db.execute("INSERT INTO history(match_id,player_id,opponent,outcome,kills,deaths,seconds,ap,at,game,board,change,shots,flown) "
                            "VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                            (rid, p, opponent, outcome, st["kills"], st["deaths"], st["seconds"], st["ap"], time.time(), game, board, change[p],
                             st["shots"], json.dumps({"parts": st["parts"], "schematic": st["schematic"]})))
        self.db.execute("INSERT INTO counted VALUES(?,?)", (rid, time.time()))
        self.db.commit()
        return "counted, but not rated: pilots on one address" if shared else "counted"

    def _share_an_address(self, v, pids):
        """Whether two pilots of a match are on one address. (Not asked of the server's own test pilots, ac4_admin.py: they play on one PC.)"""
        if all(self.db.execute("SELECT test FROM players WHERE id=?", (p,)).fetchone()[0] for p in pids):
            return False
        seen = set()
        for p in pids:
            ips = v["ips"].get(p, set())
            if ips & seen:
                return True
            seen |= ips
        return False

    def _met(self, game, board, a, b):
        """How many ranked matches these two have had against each other lately."""
        return self.db.execute("SELECT COUNT(*) FROM history x JOIN history y ON y.match_id=x.match_id AND y.player_id=? WHERE x.player_id=? AND x.game=? "
                               "AND x.board=? AND x.at>? AND (x.outcome!=y.outcome OR x.outcome='draw')",
                               (b, a, game, board, time.time() - SAME_OPPONENT)).fetchone()[0]

    def _use(self, pid, game, outcome, st):
        """The statistics that no ranking needs: shots, the AP left on wins, what was flown."""
        won = int(outcome == "win" and st["ap"] > 0)
        self.db.execute("INSERT OR IGNORE INTO statistics(player_id,game) VALUES(?,?)", (pid, game))
        self.db.execute("UPDATE statistics SET shots=shots+?, ap_on_wins=ap_on_wins+?, wins_with_ap=wins_with_ap+? WHERE player_id=? AND game=?",
                        (st["shots"], st["ap"] * won, won, pid, game))
        for kind, names in (("part", st["parts"]), ("schematic", [st["schematic"]] if st["schematic"] else [])):
            for name in names:
                self.db.execute("INSERT INTO used VALUES(?,?,?,?,1) ON CONFLICT DO UPDATE SET count=count+1", (pid, game, kind, name))

    def _row(self, pid, game, board):
        self.db.execute("INSERT OR IGNORE INTO ranked(player_id,game,board) VALUES(?,?,?)", (pid, game, board))

    def rating_of(self, pid, game, board):
        with self.lock:
            r = self.db.execute("SELECT rating FROM ranked WHERE player_id=? AND game=? AND board=?", (pid, game, board)).fetchone()
        return r[0] if r else 1000

    def _rating_changes(self, game, board, winners, losers):
        """Elo between the two sides' average ratings. What the winners gain, the losers lose between them."""
        def average(side):
            return sum(self.rating_of(p, game, board) for p in side) / len(side)
        expected = 1 / (1 + 10 ** ((average(losers) - average(winners)) / 400))
        met = max(self._met(game, board, w, l) for w in winners for l in losers)
        delta = round(24 * (1 - expected) * 0.5 ** max(0, met + 1 - FULL_POINTS))
        change = {p: delta for p in winners}
        change.update({p: -round(delta * len(winners) / len(losers)) for p in losers})
        return change

    # -- ranked matches --
    def ranked_wait(self, pid, body):
        game = game_of(body.get("game"))
        size = body.get("size")
        if size not in (2, 4, 8) or isinstance(size, bool):
            raise ApiError(400, "size must be 2, 4 or 8")
        with self.lock:
            return self.queue.enter(pid, game, (plain(body.get("version", ""), 48), plain(body.get("rules", ""), 32)), size)

    def ranked_state(self, ticket, pid):
        with self.lock:
            self.expire()
            g = self.queue.ask(ticket, pid)
            if not g:
                return {"state": "wait"}
            if g.pids[0] == pid:
                return {"state": "host"}
            v = self.matches.get(g.match) if g.match else None
            if g.match and (not v or v["closed"]):       # (the host has left before the match: this player looks on)
                self.queue.again(g, pid)
                return {"state": "wait"}
            return {"state": "join", "id": g.match} if g.match else {"state": "wait"}

    def ranked_leave(self, ticket, pid):
        with self.lock:
            self.queue.leave(ticket, pid)

    def profile(self, name, limit, game):
        with self.lock:
            return self._profile(name, limit, game)

    def _pilot(self, name, game):
        """The id of the pilot of this name, who has played this game."""
        r = self.db.execute("SELECT id FROM players JOIN scores s ON s.player_id=id AND s.game=? WHERE name_key=? AND s.wins+s.losses+s.draws>0",
                            (game, name_key(name))).fetchone()
        if not r:
            raise ApiError(404, "no such pilot")
        return r[0]

    def _profile(self, name, limit, game):
        pid = self._pilot(name, game)
        n, w, l, d, k, de, sec, ap = self.db.execute("SELECT name,s.wins,s.losses,s.draws,s.kills,s.deaths,s.seconds,s.best_ap FROM players JOIN scores s ON player_id=id "
                                                     "WHERE id=? AND game=?", (pid, game)).fetchone()
        hist = self.db.execute("SELECT opponent,outcome,kills,deaths,seconds,ap,at FROM history WHERE player_id=? AND game=? "
                               "ORDER BY at DESC, rowid DESC LIMIT ?", (pid, game, limit)).fetchall()
        return dict(name=n, rating=self.rating_of(pid, game, "duel"), rating_multi=self.rating_of(pid, game, "multi"), wins=w, losses=l, draws=d,
                    battles=w + l + d, kills=k, deaths=de, seconds=sec, best_ap=ap,
                    recent=[dict(opponent=o, outcome=oc, kills=ki, deaths=dt, seconds=s, ap=a, at=int(t)) for o, oc, ki, dt, s, a, t in hist])

    def statistics(self, name, game):
        """What a pilot has done in all matches that counted, ranked or not."""
        with self.lock:
            p = self._profile(name, 0, game)
            pid = self._pilot(name, game)
            shots, ap, wins = self.db.execute("SELECT shots,ap_on_wins,wins_with_ap FROM statistics WHERE player_id=? AND game=?",
                                              (pid, game)).fetchone() or (0, 0, 0)
            def most(kind):
                return [dict(name=n, count=c) for n, c in self.db.execute(
                    "SELECT name,count FROM used WHERE player_id=? AND game=? AND kind=? ORDER BY count DESC, name LIMIT 5", (pid, game, kind))]
            return dict(name=p["name"], battles=p["battles"], wins=p["wins"], losses=p["losses"], draws=p["draws"], kills=p["kills"],
                        deaths=p["deaths"], shots=shots, average_ap=round(ap / wins) if wins else 0, parts=most("part"), schematics=most("schematic"))

    def leaderboard(self, limit, game, board="duel"):
        with self.lock:
            rows = self.db.execute("SELECT name,s.rating,s.wins,s.losses,s.draws,s.kills,s.deaths,s.seconds,s.best_ap FROM ranked s "
                                   "JOIN players ON id=s.player_id WHERE s.game=? AND s.board=? AND s.wins+s.losses+s.draws>0 AND NOT COALESCE(banned,0) "
                                   "ORDER BY s.rating DESC, s.wins DESC LIMIT ?", (game, board, limit)).fetchall()
        return [dict(rank=i + 1, name=n, rating=r, wins=w, losses=l, draws=d, battles=w + l + d, kills=k, deaths=de,
                     seconds=sec, best_ap=ap) for i, (n, r, w, l, d, k, de, sec, ap) in enumerate(rows)]


class Group:
    """Players put together for one ranked match. The first one hosts it."""
    def __init__(self, game, pids):
        self.game, self.pids, self.match, self.since = game, pids, None, time.monotonic()


class Queue:
    """RANKED MATCH: who waits for one, and who was put together with whom. (Its methods are called with the store's lock held.)"""
    def __init__(self, rating_of):
        self.rating_of = rating_of
        self.waiting = {}      # ticket -> {pid, kind: (game, (version, rules), size), rating, since, heard, group}

    def enter(self, pid, game, version, size):
        self.sweep()
        for t in [t for t, w in self.waiting.items() if w["pid"] == pid and w["kind"][0] == game]:
            del self.waiting[t]                                  # (one place in the queue for a player: the last one asked for)
        if len(self.waiting) >= MAX_WAITING:
            raise ApiError(503, "too many players are waiting, try again later")
        ticket, now = secrets.token_hex(8), time.monotonic()
        self.waiting[ticket] = dict(pid=pid, kind=(game, version, size), rating=self.rating_of(pid, game, "duel" if size == 2 else "multi"),
                                    since=now, heard=now, group=None)
        return ticket

    def mine(self, ticket, pid):
        w = self.waiting.get(ticket) if isinstance(ticket, str) else None
        if not w or w["pid"] != pid:
            raise ApiError(404, "not waiting any more")
        return w

    def ask(self, ticket, pid):
        """The group this player was put into, or None."""
        w = self.mine(ticket, pid)
        w["heard"] = time.monotonic()
        self.sweep()
        if not w["group"]:
            self.put_together(w)
        return w["group"]

    def put_together(self, w):
        now, size = time.monotonic(), w["kind"][2]
        def near(o):                                             # (whoever of the two has waited longer is the less choosy)
            return abs(o["rating"] - w["rating"]) <= CLOSE_RATING + WIDER_EACH_SECOND * (now - min(o["since"], w["since"]))
        others = sorted((o for o in self.waiting.values() if o is not w and not o["group"] and o["kind"] == w["kind"] and near(o)),
                        key=lambda o: (abs(o["rating"] - w["rating"]), o["since"]))[:size - 1]
        if len(others) < size - 1:
            return
        chosen = sorted(others + [w], key=lambda o: o["since"])
        group = Group(w["kind"][0], [o["pid"] for o in chosen])
        for o in chosen:
            o["group"] = group

    def group_of(self, ticket, pid, game):
        """For the host's listing."""
        g = self.mine(ticket, pid)["group"]
        if not g or g.pids[0] != pid or g.game != game:
            raise ApiError(403, "not the host of a ranked match")
        return g

    def again(self, group, pid=None):
        """The group came to nothing: its players wait on."""
        for w in self.waiting.values():
            if w["group"] is group and pid in (None, w["pid"]):
                w["group"] = None

    def leave(self, ticket, pid):
        w = self.mine(ticket, pid)
        del self.waiting[ticket]
        if w["group"] and not w["group"].match:
            self.again(w["group"])

    def sweep(self):
        now = time.monotonic()
        for t, w in list(self.waiting.items()):
            if now - w["heard"] > QUEUE_TTL:
                del self.waiting[t]
                if w["group"] and not w["group"].match:
                    self.again(w["group"])
        for g in {id(w["group"]): w["group"] for w in self.waiting.values() if w["group"]}.values():
            if not g.match and now - g.since > GROUP_TTL:        # (its host never listed it: the host goes, the others wait on)
                for t in [t for t, w in self.waiting.items() if w["group"] is g and w["pid"] == g.pids[0]]:
                    del self.waiting[t]
                self.again(g)


def part_names(value):
    """The names of parts or schematics in a report, each once; what is none is left out."""
    if not isinstance(value, list):
        return []
    out = []
    for name in value[:MOST_PARTS]:
        if isinstance(name, str) and PART_RE.fullmatch(name):
            name = PLAIN_RE.sub("", name).strip()
            if name and name not in out:
                out.append(name)
    return out


def others_seen(value, places):
    """The other pilots of a match as a report has them, [(outcome, AP left)], or None: a game from before 2026-12-23 does not say."""
    if value is None:
        return None
    if not isinstance(value, list) or not 1 <= len(value) < places or not all(
            isinstance(o, list) and len(o) == 2 and isinstance(o[0], str) and o[0] in COLUMN and isinstance(o[1], int) and not isinstance(o[1], bool) for o in value):
        raise ApiError(400, "others: [outcome, ap] of every other pilot")
    return [tuple(o) for o in value]


def cheating_seen(body):
    """A report's place, or None, and [(place, cheat)] of who was seen cheating."""
    def is_place(p):
        return isinstance(p, int) and not isinstance(p, bool) and 0 <= p < MAX_PLAYERS
    place, caught = body.get("place"), body.get("caught", [])
    if place is not None and not is_place(place):
        raise ApiError(400, "place: a number from 0")
    if not isinstance(caught, list) or len(caught) > MOST_CAUGHT or not all(
            isinstance(c, list) and len(c) == 2 and is_place(c[0]) and c[0] != place and isinstance(c[1], str) and CHEAT_RE.fullmatch(c[1]) for c in caught):
        raise ApiError(400, "caught: [place, cheat] of another pilot")
    return {"place": place, "caught": [tuple(c) for c in caught]}


def same_match(reps):
    """Whether the reports of a match tell of the same one: its length, and what every pilot had left as the others saw it. (The games list the
    pilots in an order of their own, each its own first: the others are compared sorted, by outcome and AP.)"""
    lengths = [st["seconds"] for _, st in reps.values()]
    if max(lengths) - min(lengths) > LENGTH_SLACK:
        return False
    for p, (_, st) in reps.items():
        if st["others"] is None:
            continue
        told, seen = sorted((o, s["ap"]) for q, (o, s) in reps.items() if q != p), sorted(st["others"])
        if len(told) != len(seen) or any(a != b or abs(x - y) > AP_SLACK for (a, x), (b, y) in zip(told, seen)):
            return False
    return True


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


def make_handler(store, trust_proxy, relay, directory=None, about=None):
    requests, tellings = Limiter(REQUESTS_PER_IP_MINUTE, 60), Limiter(SERVER_CALLS, 60)
    about = about or {"name": "", "listed": False}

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
                parts = [unquote(p, errors="replace") for p in u.path.split("/") if p]      # (a pilot's name can have spaces: %20)
                q = parse_qs(u.query)
                if parts[:1] != ["v1"]:
                    raise ApiError(404, "not found")
                parts = parts[1:]
                key = self.headers.get("X-Key")
                game = game_of((q.get("game") or [""])[0])
                if method == "GET" and parts == ["health"]:
                    return self.send(200, {"ok": True})
                if method == "GET" and parts == ["about"]:
                    return self.send(200, about)
                if parts == ["servers"] and method in ("GET", "POST"):
                    if not directory:
                        raise ApiError(404, "this server does not keep the list of servers")
                    if method == "GET":
                        return self.send(200, directory.listed())
                    if not tellings.allow(who(self.ip())):
                        raise ApiError(429, "too many registrations from this address")
                    body = self.body()
                    address = body.get("address")
                    if address is None:
                        address = "%s:%s" % (self.ip(), body.get("port"))
                    if not directory.tell(address, plain):
                        raise ApiError(400, "no server that wants to be listed answers at that address")
                    return self.send(200, {"ok": True})
                if method == "GET" and parts == ["leaderboard"]:
                    board = (q.get("board") or ["duel"])[0]
                    if board not in BOARDS:
                        raise ApiError(400, "board must be " + " or ".join(BOARDS))
                    return self.send(200, store.leaderboard(asked(q, "limit", 100, 50), game, board))
                if method == "GET" and len(parts) == 3 and parts[0] == "pilots" and parts[2] == "statistics":
                    return self.send(200, store.statistics(parts[1], game))
                if method == "GET" and len(parts) == 2 and parts[0] == "pilots":
                    return self.send(200, store.profile(parts[1], asked(q, "limit", 50, 10), game))
                if method == "POST" and parts == ["players"]:
                    name = self.body().get("name")
                    name = name.strip() if isinstance(name, str) else ""
                    if not NAME_RE.fullmatch(name):
                        raise ApiError(400, "name: 1-24 letters, digits, space . _ -")
                    pid, k, name = store.register(name, self.ip())
                    return self.send(201, {"player_id": pid, "key": k, "name": name})
                pid, pname = store.auth(key)
                if method == "GET" and parts == ["matches"]:         # (hosts' addresses: for players only)
                    listed = store.list_matches((q.get("version") or [""])[0], game, q.get("private") == ["1"])
                    for m in listed:
                        if not m["host"] and "private" not in m:                            # (through the server: a key of this player's for it)
                            m["key"] = relay.match_key(m["id"], pid).hex()
                    return self.send(200, listed)
                if method == "POST" and parts == ["matches"]:
                    body = self.body()
                    if body.get("sealed") != SEALED:
                        raise ApiError(426, TOO_OLD)
                    mid = store.create_match(pid, pname, self.ip(), body)
                    reply = {"id": mid, "ttl": MATCH_TTL}
                    if store.password(mid):
                        reply["password"] = store.password(mid)
                    if body.get("relay") is True:
                        reply["relay"], reply["room_key"] = relay.token(pid, mid), relay.room_key(mid).hex()
                        if not reply["relay"]:
                            store.remove(mid, pid)
                            raise ApiError(503, "too many players online, try again later")
                    return self.send(201, reply)
                if method == "POST" and parts == ["ranked"]:
                    body = self.body()
                    if body.get("sealed") != SEALED:
                        raise ApiError(426, TOO_OLD)
                    return self.send(201, {"ticket": store.ranked_wait(pid, body)})
                if len(parts) == 2 and parts[0] == "ranked" and method == "GET":
                    state = store.ranked_state(parts[1], pid)
                    if state["state"] == "join":
                        state["key"] = relay.match_key(state["id"], pid).hex()
                    return self.send(200, state)
                if len(parts) == 2 and parts[0] == "ranked" and method == "DELETE":
                    store.ranked_leave(parts[1], pid)
                    return self.send(200, {"ok": True})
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
                        keyed = store.join(mid, pid, (b := self.body()).get("password"), self.ip())
                        return self.send(200, {"ok": True, **({"key": relay.match_key(mid, pid).hex()} if keyed else {}),
                                               **(relay.enter(mid, pid) if b.get("meet") is True else {})})
                    if len(parts) == 3 and parts[2] == "host" and method == "POST":
                        reply = store.take_over(mid, pid, pname, self.ip(), self.body())
                        return self.send(200, dict(reply, room_key=relay.room_key(mid).hex()))
                    if len(parts) == 3 and parts[2] == "result" and method == "POST":
                        status = store.report(mid, pid, (b := self.body()).get("outcome"), b, self.ip())
                        return self.send(200, {"status": status, **store.about_report(mid, pid, status)})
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


def serve(port=8080, db="leaderboard.db", trust_proxy=False, host="0.0.0.0", relay_port=None, directory=None, about=None):
    store = Store(db)
    relay = Relay(port if relay_port is None else relay_port, host)
    store.relay = relay
    srv = Server((host, port), make_handler(store, trust_proxy, relay, directory, about))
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
    listing = ac4_directory.Settings(os.environ)
    own = (listing.address, plain(listing.name, 32).strip() or listing.address) if listing.address else None
    srv, _ = serve(a.port, a.db, a.trust_proxy, relay_port=a.relay_port, directory=ac4_directory.Directory(own) if listing.keeps else None,
                   about={"name": plain(listing.name, 32).strip(), "listed": listing.listed})
    if listing.listed and not listing.keeps:
        threading.Thread(target=ac4_directory.keep_telling, args=(listing,), daemon=True).start()
    print(f"ac4 server on port {a.port}, UDP {srv.relay.port}, database {a.db}", flush=True)
    srv.serve_forever()
