"""Brings the players of a listed match together without anybody forwarding a port (part of ac4_server.py; standard library only).

A player's router lets in only what answers something the player sent. So both players talk to this server over UDP, and it tells each
where the other is. Both then send to each other at the same moment, which most routers take for an answer, and the match goes directly
from one to the other. Where that does not work, the server passes the match's datagrams on.

What the players say to each other is sealed by the games (tunnel_core.h): this server passes it on but cannot read or change it. The keys
are made by the two games together, mixed with a key that this server gives both over HTTPS (never over UDP): the host gets its room's
key with its listing (room_key), the player gets the match's key with the list (match_key = HMAC-SHA256(room key, the player's id)), and
PEER tells the host the player's id. So who only sees the traffic, here or on the way, has nothing to read; only a server that sits in the
middle on purpose could, and the games' keys still do not come from here alone.

The players of a room are brought together with each other too, not only with its host (enter), so that they keep each other when the
host leaves: each of them has a small room of its own, known to this server and those players only, which the ones who come later CALL.
When the host has left, one of them takes its place (take_over), on the address and the channels it has already.

Nothing is taken on trust, as everything here comes from the open internet:
  - Only who has a token gets an answer. Tokens are given out over HTTPS, to registered players.
  - An address counts as a player's only after a cookie sent to it has come back from it, so nobody can have traffic sent to others.
  - Datagrams are passed on only between the two players of a channel, each with a key of their own, so many a second and no larger
    than the game's are. No answer is larger than what it answers.

Datagrams (big-endian, after the four letters ACN2 and a type):
  1 HERE    token 16, nonce 8, cookie 8, local address 4, local port 2, zeros up to kHereSize      player, every few seconds
  2 COOKIE  nonce 8, cookie 8                                                                      to a HERE without the right cookie
  3 SEEN    nonce 8, the player's address 4 and port 2                                             to a HERE with it
  4 CALL    token 16, match 6, zeros up to kCallSize                                               a player who wants to join
  5 PEER    token 16, match 6, channel 4, key 16, player id 16, side 1, address 4, port 2, address 4, port 2    to both players
                                                     (the player id: to the host; zeros to the player)
  6 PASS    key 16, data                                                                           both ways, through this server
  7 NO      token 16, match 6, reason 1                                                            to a CALL that cannot be answered
(8 and 9 are between the players themselves: relay_core.h of the games.)
"""
import collections, hashlib, hmac, ipaddress, secrets, socket, struct, threading, time

MAGIC = b"ACN2"                # (2: the games seal the match, with keys from room_key/match_key)
HERE, COOKIE, SEEN, CALL, PEER, PASS, NO = range(1, 8)
HERE_SIZE = 64
CALL_SIZE = 96                 # (PEER, its answer, is smaller)
MAX_DATA = 1300
TOKEN_TTL = 120                # seconds a token lives without a HERE (once it has been used)
TOKEN_UNUSED_TTL = 60          # ... and before its first
CHANNEL_TTL = 60               # seconds a channel lives without a datagram or a CALL
HOST_QUIET = 20                # seconds without a HERE after which a host's game counts as gone (it sends one every 5)
COOKIE_SECONDS = 30
MAX_TOKENS = 4000
MAX_CHANNELS = 2000
CHANNELS_PER_MATCH = 16
CHANNELS_PER_PLAYER = 50       # (a search goes to every listed room)
CHANNELS_PER_MATCH_AND_IP = 8
MAX_MEMBERS = 8                # (of a room, told to one who joins it)
PASS_PER_SECOND = 600          # datagrams of one side of a channel
PASS_BYTES_PER_SECOND = 150000
UNKNOWN_MATCH, TOO_MANY, HOST_AWAY = 1, 2, 3


class Player:
    def __init__(self, token, pid, match):
        self.token, self.pid, self.match = token, pid, match       # match: the one it hosts (None: a player who searches)
        self.room = None                                           # the match whose room it has joined (enter)
        self.at = None                                             # (address, port) as seen from here, once proven
        self.heard = None                                          # when its last proven HERE came (None: none yet)
        self.since = time.monotonic()                              # when its token was given out
        self.gone = False                                          # another game has proven its address: this one is gone
        self.local = (0, 0)
        self.until = time.monotonic() + TOKEN_UNUSED_TTL
        self.channels = set()


class Channel:
    def __init__(self, number, match, joiner, host):
        self.number, self.match, self.sides = number, match, (joiner, host)
        self.keys = (secrets.token_bytes(16), secrets.token_bytes(16))
        self.until = time.monotonic() + CHANNEL_TTL
        self.second, self.count, self.size = [0, 0], [0, 0], [0, 0]


def ip_number(text):
    return int(ipaddress.IPv4Address(text))


class Relay:
    def __init__(self, port=8080, host="0.0.0.0"):
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        if hasattr(socket, "SIO_UDP_CONNRESET"):
            self.sock.ioctl(socket.SIO_UDP_CONNRESET, False)
        self.sock.setsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF, 1 << 20)
        self.sock.bind((host, port))
        self.port = self.sock.getsockname()[1]
        self.lock = threading.Lock()
        self.secret = secrets.token_bytes(32)
        self.players, self.by_owner = {}, {}                       # token -> Player; (player id, match) -> Player
        self.by_at = {}                                            # (address, port) -> the Player that has proven it
        self.hosts = {}                                            # match -> Player
        self.channels, self.keys = {}, {}                          # (joiner token, match) -> Channel; key -> (Channel, side)
        self.number = 0
        self.swept = 0
        self.passed = 0
        self.closing = False
        self.thread = threading.Thread(target=self.run, daemon=True)
        self.thread.start()

    def close(self):
        self.closing = True
        try:                                                       # (wakes the thread: a close alone does not, on Linux)
            self.sock.sendto(b"", ("127.0.0.1", self.port))
        except OSError:
            pass
        self.thread.join(2)
        self.sock.close()

    # -- for the HTTPS side --
    def room_key(self, match):
        """The key of a listed match's room (32 bytes), for its host. The same for as long as this server runs."""
        return hmac.digest(self.secret, b"room " + match.encode(), hashlib.sha256)

    def player_id(self, pid):
        """The id PEER gives a host for this player (16 bytes): it tells nothing of the player."""
        return hmac.digest(self.secret, b"player " + str(pid).encode(), hashlib.sha256)[:16]

    def match_key(self, match, pid):
        """The key of this player and this match (32 bytes), what the host works out from its room's key and the player's id."""
        return hmac.digest(self.room_key(match), self.player_id(pid), hashlib.sha256)

    def token(self, pid, match=None):
        """The token of a player who searches, or (match) of a listed match's host. Empty: too many."""
        with self.lock:
            self.sweep()
            player = self.by_owner.get((pid, match))
            if not player:
                if len(self.players) >= MAX_TOKENS:
                    return ""
                player = Player(secrets.token_bytes(16), pid, match)
                self.players[player.token] = self.by_owner[pid, match] = player
                if match:
                    self.hosts[match] = player
            if not match:
                self.leave_room(player)                            # (who searches is in no room any more)
            player.until = max(player.until, time.monotonic() + TOKEN_UNUSED_TTL)
            return player.token.hex()

    def own_room(self, match, pid):
        """The room of its own that a player has in a match's room, for the others there: its id and its key."""
        what = match.encode() + b" " + str(pid).encode()
        return hmac.digest(self.secret, b"own room " + what, hashlib.sha256)[:6].hex(), hmac.digest(self.secret, b"own key " + what, hashlib.sha256)

    def leave_room(self, player):
        if player.room:
            own = self.own_room(player.room, player.pid)[0]
            if self.hosts.get(own) is player:
                del self.hosts[own]
        player.room = None

    def enter(self, match, pid):
        """A player has joined this match's room: what its game needs to reach the others there, and to be reached by those who come later."""
        with self.lock:
            player = self.by_owner.get((pid, None))
            if not player:
                return {}
            if player.room != match:
                self.leave_room(player)
            player.room = match
            own, key = self.own_room(match, pid)
            self.hosts[own] = player
            me, now, members = self.player_id(pid), time.monotonic(), []
            for p in self.players.values():
                if p is player or p.room != match or p.match or p.gone or not p.at or now - p.heard > HOST_QUIET:
                    continue
                room, theirs = self.own_room(match, p.pid)
                members.append({"room": room, "key": hmac.digest(theirs, me, hashlib.sha256).hex(), "player": self.player_id(p.pid).hex()})
            return {"own_room": own, "own_key": key.hex(), "members": members[:MAX_MEMBERS]}

    def take_over(self, match, pid):
        """This player hosts the match from now on, whose host has left: those who look for the room are brought to it. False: it is not there."""
        with self.lock:
            player = self.by_owner.get((pid, None))
            if not player or player.room != match or player.gone or not player.at or time.monotonic() - player.heard > HOST_QUIET:
                return False
            del self.by_owner[pid, None]                           # (searching again, it gets another token)
            self.by_owner[pid, match] = self.hosts[match] = player
            player.match = match
            return True

    def host_gone(self, match):
        """Whether the game that listed this match is gone: it has stopped saying HERE (or never did), or another game has
        proven its address and port (a port belongs to one program at a time, so the one that had it is gone)."""
        with self.lock:
            host = self.hosts.get(match)
            if not host:
                return True
            return host.gone or time.monotonic() - (host.heard or host.since) > HOST_QUIET

    # -- the UDP side --
    def run(self):
        while not self.closing:
            try:
                data, at = self.sock.recvfrom(2048)
            except OSError:
                if self.closing:
                    return
                continue
            try:
                self.arrived(data, at)
            except Exception as e:                                 # (one datagram's trouble must not end them all)
                print("relay error:", repr(e), flush=True)

    def send(self, kind, body, at):
        try:
            self.sock.sendto(MAGIC + bytes([kind]) + body, at)
        except OSError:
            pass

    def sweep(self):
        now = time.monotonic()
        if now - self.swept < 5:
            return
        self.swept = now
        for where in [w for w, c in self.channels.items() if c.until < now]:
            self.drop(where)
        for token, p in list(self.players.items()):
            if p.until < now:
                for where in list(p.channels):
                    self.drop(where)
                del self.players[token]
                if self.by_owner.get((p.pid, p.match)) is p:
                    del self.by_owner[p.pid, p.match]
                if p.at and self.by_at.get(p.at) is p:
                    del self.by_at[p.at]
                self.leave_room(p)
                if self.hosts.get(p.match) is p:
                    del self.hosts[p.match]

    def drop(self, where):
        c = self.channels.pop(where, None)
        if c:
            for key in c.keys:
                self.keys.pop(key, None)
            for p in c.sides:
                p.channels.discard(where)

    def leave(self, player):
        """A player whose address is no longer its own: nothing more is sent there for it, and its channels end."""
        for where in list(player.channels):
            self.drop(where)
        if player.at and self.by_at.get(player.at) is player:
            del self.by_at[player.at]
        player.at = None

    def cookie(self, token, at, period):
        return hmac.digest(self.secret, token + at[0].encode() + struct.pack(">HQ", at[1], period), "sha256")[:8]

    def arrived(self, data, at):
        if len(data) < 21 or data[:4] != MAGIC:
            return
        kind, first = data[4], data[5:21]
        with self.lock:
            if kind == PASS:
                return self.on_pass(first, data, at)
            player = self.players.get(first)
            if not player:
                return
            if kind == HERE and len(data) == HERE_SIZE:
                self.on_here(player, data, at)
            elif kind == CALL and len(data) == CALL_SIZE:
                self.on_call(player, data[21:27], at)

    def on_here(self, player, data, at):
        nonce, cookie = data[21:29], data[29:37]
        now = time.monotonic()
        period = int(now / COOKIE_SECONDS)
        if not any(hmac.compare_digest(cookie, self.cookie(player.token, at, p)) for p in (period, period - 1)):
            return self.send(COOKIE, nonce + self.cookie(player.token, at, period), at)
        moved = player.at != at
        if moved:
            before = self.by_at.get(at)
            if before and before is not player:                    # (that game is gone: its port is another's now)
                self.leave(before)
                before.gone = True
            if player.at and self.by_at.get(player.at) is player:
                del self.by_at[player.at]
            self.by_at[at] = player
        player.at = at
        player.heard = now
        player.gone = False
        player.local = struct.unpack(">IH", data[37:43])
        player.until = now + TOKEN_TTL
        self.send(SEEN, nonce + struct.pack(">IH", ip_number(at[0]), at[1]), at)
        if moved:                                                  # (a router gave the player another port: the others have to know)
            for where in player.channels:
                self.tell(self.channels[where])
        self.sweep()

    def on_call(self, player, match, at):
        if player.match or player.at != at:
            return
        where = (player.token, match)
        c = self.channels.get(where)
        if not c:
            host = self.hosts.get(match.hex())
            if not host:
                return self.send(NO, player.token + match + bytes([UNKNOWN_MATCH]), at)
            if not host.at:
                return self.send(NO, player.token + match + bytes([HOST_AWAY]), at)
            guests = [self.channels[w].sides[0] for w in host.channels if self.channels[w].sides[1] is host]
            same_ip = sum(1 for g in guests if g.at and g.at[0] == at[0])
            if (len(self.channels) >= MAX_CHANNELS or len(player.channels) >= CHANNELS_PER_PLAYER or
                    len(guests) >= CHANNELS_PER_MATCH or same_ip >= CHANNELS_PER_MATCH_AND_IP):
                return self.send(NO, player.token + match + bytes([TOO_MANY]), at)
            self.number = self.number % 0xFFFFFF + 1
            c = self.channels[where] = Channel(self.number, match, player, host)
            for side, key in enumerate(c.keys):
                self.keys[key] = (c, side)
            player.channels.add(where)
            host.channels.add(where)
        c.until = time.monotonic() + CHANNEL_TTL
        self.tell(c)

    def tell(self, c):
        """Tells both players where the other is. Their addresses at home only if they share a router: nobody else could use them."""
        if not all(p.at for p in c.sides):
            return
        neighbours = c.sides[0].at[0] == c.sides[1].at[0]
        for side in (0, 1):
            me, other = c.sides[side], c.sides[1 - side]
            local = other.local if neighbours else (0, 0)
            who = self.player_id(c.sides[0].pid) if side == 1 else bytes(16)
            self.send(PEER, me.token + c.match + struct.pack(">I", c.number) + c.keys[side] + who + bytes([side]) +
                      struct.pack(">IH", ip_number(other.at[0]), other.at[1]) + struct.pack(">IH", *local), me.at)

    def on_pass(self, key, data, at):
        found = self.keys.get(key)
        if not found or len(data) > 21 + MAX_DATA:
            return
        c, side = found
        me, other = c.sides[side], c.sides[1 - side]
        if me.at != at or not other.at:
            return
        now = time.monotonic()
        if c.second[side] != int(now):
            c.second[side], c.count[side], c.size[side] = int(now), 0, 0
        c.count[side] += 1
        c.size[side] += len(data)
        if c.count[side] > PASS_PER_SECOND or c.size[side] > PASS_BYTES_PER_SECOND:
            return
        c.until = now + CHANNEL_TTL
        self.passed += 1
        self.send(PASS, c.keys[1 - side] + data[21:], other.at)
