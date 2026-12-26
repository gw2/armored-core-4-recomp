"""Tests for ac4_relay.py: python -I server/test_relay.py (a server on this PC, over plain HTTP and UDP on free ports)."""
import json, os, socket, struct, sys, tempfile, threading, time, unittest, urllib.request, urllib.error
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hashlib, hmac
import ac4_relay as r, ac4_server


class Peer:
    """A player's side, as relay_core.cpp of the games does it, without the direct way."""
    def __init__(self, port, token, mine=0):
        self.server, self.token = ("127.0.0.1", port), bytes.fromhex(token)
        self.s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.s.bind(("127.0.0.1", mine))
        self.s.settimeout(0.4)
        self.cookie = bytes(8)

    def send(self, kind, body, size=0):
        d = r.MAGIC + bytes([kind]) + body
        self.s.sendto(d + bytes(max(0, size - len(d))), self.server)

    def get(self, *kinds):
        """The next datagram of one of these kinds (None: none comes)."""
        end = time.monotonic() + 0.8
        while time.monotonic() < end:
            try:
                d = self.s.recv(2048)
            except (TimeoutError, ConnectionResetError):
                return None
            if d[4] in kinds:
                return d[4], d[5:]
        return None

    def here(self):
        for _ in range(2):
            nonce = os.urandom(8)
            self.send(r.HERE, self.token + nonce + self.cookie + struct.pack(">IH", 0x0A000005, 5003), r.HERE_SIZE)
            got = self.get(r.COOKIE, r.SEEN)
            if not got or got[1][:8] != nonce:
                return None
            if got[0] == r.SEEN:
                return struct.unpack(">IH", got[1][8:14])
            self.cookie = got[1][8:16]
        return None

    def call(self, match):
        self.send(r.CALL, self.token + bytes.fromhex(match), r.CALL_SIZE)

    def peer(self):
        got = self.get(r.PEER, r.NO)
        if not got or got[0] == r.NO:
            return got
        b = got[1]
        return dict(token=b[:16], match=b[16:22].hex(), key=b[26:42], who=b[42:58], side=b[58], at=struct.unpack(">IH", b[59:65]), local=struct.unpack(">IH", b[65:71]))


class RelayTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.srv, self.store = ac4_server.serve(0, os.path.join(self.tmp.name, "t.db"), host="127.0.0.1", relay_port=0)
        self.relay = self.srv.relay
        self.base = "http://127.0.0.1:%d" % self.srv.server_address[1]
        threading.Thread(target=self.srv.serve_forever, daemon=True).start()
        self.peers = []

    def tearDown(self):
        for p in self.peers:
            p.s.close()
        self.srv.shutdown(); self.srv.server_close(); self.relay.close(); self.store.db.close(); self.tmp.cleanup()

    def ask(self, method, path, body=None, key=None):
        if method == "POST" and path in ("/v1/matches", "/v1/relay") and isinstance(body, dict) and "sealed" not in body:
            body = dict(body, sealed=2)
        q = urllib.request.Request(self.base + path, method=method, data=json.dumps(body).encode() if body is not None else None, headers={"X-Key": key} if key else {})
        try:
            with urllib.request.urlopen(q) as a:
                return a.status, json.load(a)
        except urllib.error.HTTPError as e:
            with e:
                return e.code, json.load(e)

    def key(self, name):
        return self.ask("POST", "/v1/players", {"name": name})[1]["key"]

    def peer(self, token, mine=0):
        p = Peer(self.relay.port, token, mine)
        self.peers.append(p)
        return p

    def pair(self):
        """A host with a listed match and a player, both known to the server."""
        c, m = self.ask("POST", "/v1/matches", {"port": 5003, "relay": True, "version": "4"}, self.key("Host"))
        self.assertEqual(c, 201)
        host = self.peer(m["relay"])
        player = self.peer(self.ask("POST", "/v1/relay", {}, self.key("Player"))[1]["token"])
        self.assertIsNotNone(host.here()); self.assertIsNotNone(player.here())
        return m["id"], host, player

    def connected(self):
        mid, host, player = self.pair()
        player.call(mid)
        return mid, host, player, host.peer(), player.peer()

    def test_two_players_are_brought_together(self):
        mid, host, player, h, p = self.connected()
        self.assertEqual((h["match"], p["match"], h["side"], p["side"]), (mid, mid, 1, 0))
        self.assertNotEqual(h["key"], p["key"])
        self.assertEqual(p["who"], bytes(16)); self.assertNotEqual(h["who"], bytes(16))   # (the host learns who it is, the player nothing)
        self.assertEqual(h["at"], (0x7F000001, player.s.getsockname()[1])); self.assertEqual(p["at"], (0x7F000001, host.s.getsockname()[1]))
        self.assertEqual(h["local"], (0x0A000005, 5003))           # (the same public address: they share a router)
        player.send(r.PASS, p["key"] + b"hello")
        self.assertEqual(host.get(r.PASS), (r.PASS, h["key"] + b"hello"))
        host.send(r.PASS, h["key"] + b"back")
        self.assertEqual(player.get(r.PASS), (r.PASS, p["key"] + b"back"))

    def test_keys_come_over_https_only(self):
        hk, pk, ok = self.key("Host"), self.key("Player"), self.key("Other")
        _, m = self.ask("POST", "/v1/matches", {"port": 5003, "relay": True, "version": "4"}, hk)
        room_key = bytes.fromhex(m["room_key"])
        self.assertEqual(len(room_key), 32)
        mine = [x for x in self.ask("GET", "/v1/matches?version=4", None, pk)[1] if x["id"] == m["id"]][0]
        theirs = [x for x in self.ask("GET", "/v1/matches?version=4", None, ok)[1] if x["id"] == m["id"]][0]
        self.assertNotEqual(mine["key"], theirs["key"])            # (every player has a key of their own)
        self.assertNotIn("room_key", mine)
        host = self.peer(m["relay"])
        player = self.peer(self.ask("POST", "/v1/relay", {}, pk)[1]["token"])
        self.assertIsNotNone(host.here()); self.assertIsNotNone(player.here())
        player.call(m["id"])
        h, p = host.peer(), player.peer()
        # the host works out the player's key from its room's key and the id PEER brought: the same the list gave the player
        self.assertEqual(hmac.digest(room_key, h["who"], hashlib.sha256).hex(), mine["key"])
        # and nothing that went over UDP holds it, nor the room's key
        for d in (h, p):
            for v in d.values():
                if isinstance(v, bytes):
                    self.assertNotIn(v, (room_key, bytes.fromhex(mine["key"])))
        # a listing made again has another room key
        _, m2 = self.ask("POST", "/v1/matches", {"port": 5004, "relay": True, "version": "4"}, hk)
        self.assertNotEqual(m2["room_key"], m["room_key"])

    def test_the_list_hides_the_address(self):
        _, m = self.ask("POST", "/v1/matches", {"port": 5003, "relay": True, "version": "4"}, self.key("Host"))
        listed = self.ask("GET", "/v1/matches?version=4", None, self.key("Looker"))[1]
        self.assertEqual([(x["id"], x["host"], x["port"]) for x in listed], [(m["id"], "", 0)])

    def test_tokens_need_an_account(self):
        self.assertEqual(self.ask("POST", "/v1/relay", {})[0], 401)
        self.assertEqual(self.ask("POST", "/v1/relay", {}, "nope")[0], 401)

    def test_no_answer_without_a_token(self):
        _, host, _ = self.pair()
        stranger = self.peer("00" * 16)
        self.assertIsNone(stranger.here())
        for kind in range(12):
            for size in (0, 4, 16, 59, 91, 1400):
                stranger.send(kind, os.urandom(size))
        self.assertIsNone(stranger.get(*range(256)))
        self.assertIsNotNone(host.here())

    def test_an_address_has_to_be_proven(self):
        """Whoever writes somebody else's address on a HERE gets one answer sent there, smaller than the HERE, and nothing more."""
        token = self.ask("POST", "/v1/relay", {}, self.key("Player"))[1]["token"]
        p = self.peer(token)
        p.send(r.HERE, p.token + bytes(8) + bytes(8) + bytes(6), r.HERE_SIZE)
        kind, body = p.get(*range(256))
        self.assertEqual(kind, r.COOKIE); self.assertLess(len(body) + 5, r.HERE_SIZE)
        self.assertIsNone(self.relay.players[p.token].at)
        other = self.peer(token)                                   # (the cookie is good for the address it was sent to only)
        other.cookie = body[8:16]
        other.send(r.HERE, p.token + bytes(8) + other.cookie + bytes(6), r.HERE_SIZE)
        self.assertEqual(other.get(*range(256))[0], r.COOKIE)
        self.assertIsNone(self.relay.players[p.token].at)

    def test_keys_belong_to_their_side(self):
        _, host, player, h, p = self.connected()
        thief = self.peer("00" * 16)
        thief.send(r.PASS, p["key"] + b"mine")                     # (the right key from another address)
        host.send(r.PASS, p["key"] + b"mine")                      # (the other side's key)
        self.assertIsNone(host.get(r.PASS)); self.assertIsNone(player.get(r.PASS))

    def test_a_new_port_is_followed(self):
        _, host, player, h, p = self.connected()
        moved = self.peer(player.token.hex())
        self.assertIsNotNone(moved.here())
        self.assertEqual(host.peer()["at"][1], moved.s.getsockname()[1])
        moved.send(r.PASS, p["key"] + b"here now")
        self.assertEqual(host.get(r.PASS), (r.PASS, h["key"] + b"here now"))

    def test_calls_that_cannot_be(self):
        mid, host, player = self.pair()
        player.call("00" * 6)
        self.assertEqual(player.get(r.NO)[1][-1], r.UNKNOWN_MATCH)
        host.call(mid)                                             # (a host calls nobody)
        self.assertIsNone(host.get(r.NO, r.PEER))
        _, m = self.ask("POST", "/v1/matches", {"port": 5003, "relay": True}, self.key("Late"))
        player.call(m["id"])
        self.assertEqual(player.get(r.NO)[1][-1], r.HOST_AWAY)

    def test_limits(self):
        mid, host, player, h, p = self.connected()
        for i in range(r.PASS_PER_SECOND * 3):
            player.send(r.PASS, p["key"] + b"x" * 10)
        time.sleep(0.3)
        self.assertLessEqual(self.relay.passed, r.PASS_PER_SECOND * 2)
        player.send(r.PASS, p["key"] + bytes(r.MAX_DATA + 1))
        for _ in range(r.CHANNELS_PER_MATCH_AND_IP):
            q = self.peer(self.ask("POST", "/v1/relay", {}, self.key("More"))[1]["token"])
            q.here(); q.call(mid)
            last = q.peer()
        self.assertEqual(last[1][-1], r.TOO_MANY)

    def test_everything_is_forgotten(self):
        _, host, player, h, p = self.connected()
        with self.relay.lock:
            for x in self.relay.players.values():
                x.until = 0
            self.relay.swept = -10
            self.relay.sweep()
            self.assertEqual([len(x) for x in (self.relay.players, self.relay.by_owner, self.relay.hosts, self.relay.channels, self.relay.keys)], [0] * 5)
        player.send(r.PASS, p["key"] + b"late")
        self.assertIsNone(host.get(r.PASS))

    def room_of_three(self):
        """A host and two players who have joined its room, as the games do it: (match, host, its key), then for each player (peer, key, the join's reply)."""
        hkey = self.key("Host")
        _, m = self.ask("POST", "/v1/matches", {"port": 5003, "relay": True, "rematch": True, "vouches": True, "max_players": 4, "version": "6"}, hkey)
        host = self.peer(m["relay"]); self.assertIsNotNone(host.here())
        out = []
        for name in ("Second", "Third"):
            k = self.key(name)
            p = self.peer(self.ask("POST", "/v1/relay", {}, k)[1]["token"]); self.assertIsNotNone(p.here())
            c, j = self.ask("POST", "/v1/matches/%s/join" % m["id"], {"meet": True}, k)
            self.assertEqual(c, 200)
            out.append((p, k, j))
        return (m, host, hkey), *out

    def test_the_players_of_a_room_meet(self):
        (m, host, hkey), (b, bkey, bj), (c, ckey, cj) = self.room_of_three()
        self.assertEqual(bj["members"], [])                        # (the first to come: only the host is there, and it is no member of these)
        self.assertEqual([x["room"] for x in cj["members"]], [bj["own_room"]])
        c.call(bj["own_room"])
        pc, pb = c.peer(), b.peer()
        self.assertEqual((pc["side"], pb["side"], pb["match"]), (0, 1, bj["own_room"]))
        self.assertEqual(hmac.digest(bytes.fromhex(bj["own_key"]), pb["who"], hashlib.sha256).hex(), cj["members"][0]["key"])   # (both have the same key)
        c.send(r.PASS, pc["key"] + b"hello"); self.assertEqual(b.get(r.PASS)[1][16:], b"hello")
        self.assertNotIn("members", self.ask("POST", "/v1/matches/%s/join" % m["id"], {}, ckey)[1])   # (a game that does not ask is told nothing new)
        self.ask("POST", "/v1/relay", {}, bkey)                    # (who searches again is in no room, and cannot be reached there)
        self.assertEqual(self.ask("POST", "/v1/matches/%s/join" % m["id"], {"meet": True}, ckey)[1]["members"], [])
        d = self.peer(self.ask("POST", "/v1/relay", {}, self.key("Late"))[1]["token"]); d.here(); d.call(bj["own_room"])
        self.assertEqual(d.peer()[1][-1], r.UNKNOWN_MATCH)

    def test_a_player_takes_the_room_over(self):
        (m, host, hkey), (b, bkey, bj), (c, ckey, cj) = self.room_of_three()
        c.call(bj["own_room"]); pc, pb = c.peer(), b.peer()
        take = lambda k: self.ask("POST", "/v1/matches/%s/host" % m["id"], {"host_ping": 7}, k)
        self.assertEqual(take(bkey)[0], 409)                       # (the host is there)
        stranger = self.key("Stranger")
        self.assertEqual(take(stranger)[0], 404)
        self.ask("DELETE", "/v1/matches/" + m["id"], None, hkey)
        self.assertEqual(self.listed(), [])
        code, t = take(bkey)
        self.assertEqual((code, t["room_key"], t["round"]), (200, m["room_key"], 0))
        self.assertEqual(take(bkey)[0], 200)                       # (an answer that was lost)
        self.assertEqual(take(ckey)[0], 409)                       # (one host)
        self.assertEqual(self.ask("PUT", "/v1/matches/" + m["id"], {"players": 2, "open": True}, hkey)[0], 403)
        self.assertEqual(self.ask("PUT", "/v1/matches/" + m["id"], {"players": 2, "open": True}, bkey)[0], 200)
        shown = self.ask("GET", "/v1/matches", key=stranger)[1]
        self.assertEqual([(x["id"], x["host_name"], x["players"], x["host_ping"]) for x in shown], [(m["id"], "Second", 2, 7)])
        c.send(r.PASS, pc["key"] + b"still here"); self.assertEqual(b.get(r.PASS)[1][16:], b"still here")   # (nothing between them was cut)
        d = self.peer(self.ask("POST", "/v1/relay", {}, stranger)[1]["token"]); d.here(); d.call(m["id"])
        pd, pb = d.peer(), b.peer()                                # (a newcomer comes to the new host, with the key of the list)
        self.assertEqual((pd["match"], pb["match"], pb["side"]), (m["id"], m["id"], 1))
        self.assertEqual(hmac.digest(bytes.fromhex(t["room_key"]), pb["who"], hashlib.sha256).hex(), shown[0]["key"])
        j = self.ask("POST", "/v1/matches/%s/join" % m["id"], {"meet": True}, stranger)[1]
        self.assertEqual([x["room"] for x in j["members"]], [cj["own_room"]])   # (the new host is reached as the host)

    def test_a_room_whose_host_crashed_is_taken_over(self):
        (m, host, hkey), (b, bkey, bj), (c, ckey, cj) = self.room_of_three()
        with self.relay.lock:
            self.relay.hosts[m["id"]].heard -= r.HOST_QUIET + 1
        self.assertEqual(self.ask("POST", "/v1/matches/%s/host" % m["id"], {}, ckey)[0], 200)
        # results go on in the same room: the new host says who plays, with the next number
        ids = lambda k: self.relay.player_id(self.store.auth(k)[0]).hex()
        self.assertEqual(self.ask("PUT", "/v1/matches/" + m["id"], {"playing": [ids(bkey)], "round": 1}, ckey)[0], 200)
        say = lambda k, o, ap, other: self.ask("POST", "/v1/matches/%s/result" % m["id"], {"outcome": o, "kills": int(o == "win"), "deaths": int(o != "win"), "seconds": 5, "ap": ap, "players": 2, "others": [other]}, k)[1]["status"]
        say(bkey, "win", 100, ["loss", 0])
        self.assertEqual(say(ckey, "loss", 0, ["win", 100]), "counted")

    def test_nobody_takes_a_room_too_late_or_from_elsewhere(self):
        (m, host, hkey), (b, bkey, bj), (c, ckey, cj) = self.room_of_three()
        self.ask("DELETE", "/v1/matches/" + m["id"], None, hkey)
        self.ask("POST", "/v1/relay", {}, bkey)                    # (left the room, and searches)
        self.assertEqual(self.ask("POST", "/v1/matches/%s/host" % m["id"], {}, bkey)[0], 409)
        with self.store.lock:
            self.store.matches[m["id"]]["closed"] -= ac4_server.TAKE_OVER_TTL + 1
        self.assertEqual(self.ask("POST", "/v1/matches/%s/host" % m["id"], {}, ckey)[0], 410)

    def listed(self):
        return [m["id"] for m in self.ask("GET", "/v1/matches", key=self.key("Looker"))[1]]

    def test_a_room_ends_when_its_host_goes_quiet(self):
        mid, host, player = self.pair()
        hkey = self.ask("POST", "/v1/players", {"name": "Quiet"})[1]["key"]
        _, m = self.ask("POST", "/v1/matches", {"port": 5003, "relay": True}, hkey)
        self.assertIsNotNone(self.peer(m["relay"]).here())
        self.assertEqual(sorted(self.listed()), sorted([mid, m["id"]]))
        with self.relay.lock:                                      # (the second host's game stopped saying HERE long enough ago)
            self.relay.hosts[m["id"]].heard -= r.HOST_QUIET + 1
        self.assertEqual(self.listed(), [mid])                     # (the first one, still heard, stays)
        self.assertEqual(self.ask("PUT", "/v1/matches/" + m["id"], {"players": 1}, hkey)[0], 410)

    def test_a_room_whose_host_never_says_here_ends(self):
        hkey = self.key("Silent")
        _, m = self.ask("POST", "/v1/matches", {"port": 5003, "relay": True}, hkey)
        self.assertEqual(self.listed(), [m["id"]])                 # (a host is given the time to say HERE first)
        with self.relay.lock:
            self.relay.hosts[m["id"]].since -= r.HOST_QUIET + 1
        self.assertEqual(self.listed(), [])

    def test_a_room_ends_when_another_game_has_its_port(self):
        mid, host, player, h, p = self.connected()
        port = host.s.getsockname()[1]
        host.s.close()                                             # (the host's game is closed, and a new one gets the same port)
        self.peers.remove(host)
        nkey = self.key("Newcomer")
        _, m = self.ask("POST", "/v1/matches", {"port": 5003, "relay": True}, nkey)
        new = self.peer(m["relay"], port)
        self.assertIsNotNone(new.here())
        self.assertEqual(self.listed(), [m["id"]])                 # (the dead room is gone at once, the new one is there)
        player.send(r.PASS, p["key"] + b"to the old room")        # (nothing of the dead room reaches the new game)
        self.assertIsNone(new.get(r.PASS))
        player.call(mid)
        self.assertEqual(player.get(r.NO, r.PEER)[1][-1], r.HOST_AWAY)
        self.assertIsNone(new.get(r.PEER))
        player.call(m["id"])                                       # (and the new room can be joined)
        self.assertEqual(player.peer()["match"], m["id"])
        self.assertEqual(new.peer()["match"], m["id"])

    def test_a_searcher_on_a_dead_room_s_port(self):
        mid, host, player = self.pair()
        port = host.s.getsockname()[1]
        host.s.close()
        self.peers.remove(host)
        searcher = self.peer(self.ask("POST", "/v1/relay", {}, self.key("Searcher"))[1]["token"], port)
        self.assertIsNotNone(searcher.here())
        self.assertEqual(self.listed(), [])                        # (the room it would have found is its own port's dead one)
        searcher.call(mid)
        self.assertEqual(searcher.get(r.NO, r.PEER)[1][-1], r.HOST_AWAY)


if __name__ == "__main__":
    unittest.main()
