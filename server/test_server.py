"""Tests for ac4_server.py: python -I server/test_server.py (starts a server on a free port)."""
import http.client, json, os, socket, sqlite3, sys, tempfile, threading, time, unittest, urllib.request, urllib.error
sys.path.insert(0, os.path.dirname(__file__))
import ac4_server


def sealed(method, path, body):
    """What a game that seals its matches sends (older games are refused: test_an_old_game_is_told_to_update)."""
    if method == "POST" and path in ("/v1/matches", "/v1/relay") and isinstance(body, dict) and "sealed" not in body:
        return dict(body, sealed=2)
    return body


def call(base, method, path, body=None, key=None):
    body = sealed(method, path, body)
    req = urllib.request.Request(base + path, method=method, data=json.dumps(body).encode() if body is not None else None)
    if key:
        req.add_header("X-Key", key)
    try:
        with urllib.request.urlopen(req) as r:
            return r.status, json.load(r)
    except urllib.error.HTTPError as e:
        with e:
            return e.code, json.load(e)


class ServerTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.srv, self.store = ac4_server.serve(0, os.path.join(self.tmp.name, "t.db"), host="127.0.0.1")
        self.base = "http://127.0.0.1:%d" % self.srv.server_address[1]
        threading.Thread(target=self.srv.serve_forever, daemon=True).start()

    def tearDown(self):
        self.srv.shutdown(); self.srv.server_close(); self.srv.relay.close(); self.store.db.close(); self.tmp.cleanup()

    def listed(self, query=""):
        """The match list, as a registered player sees it."""
        if not getattr(self, "looker", None):
            self.looker = self.player("Looker")[1]
        return call(self.base, "GET", "/v1/matches" + query, None, self.looker)

    def player(self, name):
        c, r = call(self.base, "POST", "/v1/players", {"name": name})
        self.assertEqual(c, 201)
        return r["player_id"], r["key"]

    def test_list_heartbeat_remove(self):
        _, k = self.player("Host")
        c, m = call(self.base, "POST", "/v1/matches", {"port": 5003, "name": "m", "version": "1"}, k)
        self.assertEqual(c, 201)
        c, lst = self.listed()
        self.assertEqual([x["id"] for x in lst], [m["id"]])
        self.assertEqual(lst[0]["host"], "127.0.0.1"); self.assertEqual(lst[0]["port"], 5003)
        self.assertEqual(self.listed("?version=2")[1], [])
        self.assertEqual(call(self.base, "PUT", "/v1/matches/" + m["id"], {"players": 2}, k)[0], 200)
        self.assertEqual(self.listed()[1], [])          # full (2 of 2)
        self.assertEqual(call(self.base, "DELETE", "/v1/matches/" + m["id"], None, k)[0], 200)
        self.assertEqual(self.listed()[1], [])

    def test_join_fills_the_match(self):
        _, kh = self.player("Host")
        _, kj = self.player("Joiner")
        m = call(self.base, "POST", "/v1/matches", {"port": 5003, "version": "1"}, kh)[1]
        self.assertEqual(self.listed()[1][0]["players"], 1)
        self.assertEqual(call(self.base, "POST", "/v1/matches/" + m["id"] + "/join", None, kj)[0], 200)
        self.assertEqual(self.listed()[1], [])          # full: off the list
        self.assertEqual(call(self.base, "PUT", "/v1/matches/" + m["id"], {}, kh)[0], 200)  # (a plain heartbeat keeps it full)
        self.assertEqual(self.listed()[1], [])

    def test_a_host_that_counts_its_lobby(self):
        """Armored Core 4 since 2026-12-21 says how many are in its lobby: who leaves makes room, for the next one and in the results."""
        ac4_server.JOIN_TIME, before = 0, ac4_server.JOIN_TIME
        self.addCleanup(setattr, ac4_server, "JOIN_TIME", before)
        (_, kh), (_, ka), (_, kb) = self.player("Host"), self.player("Alice"), self.player("Bob")
        m = call(self.base, "POST", "/v1/matches", {"port": 5003, "sealed": 2}, kh)[1]
        path = "/v1/matches/" + m["id"]

        def places():
            return [(x["players"], x["max_players"]) for x in self.listed()[1]]
        self.assertEqual(call(self.base, "PUT", path, {"players": 1, "open": True}, kh)[0], 200)
        self.assertEqual(places(), [(1, 2)])
        self.assertEqual(call(self.base, "POST", path + "/join", None, ka)[0], 200)
        self.assertEqual(places(), [])                  # full, before the host has said so
        call(self.base, "PUT", path, {"players": 2}, kh)
        self.assertEqual(call(self.base, "POST", path + "/join", None, kb)[0], 409)
        call(self.base, "PUT", path, {"players": 1}, kh)     # Alice has left
        self.assertEqual(places(), [(1, 2)])
        self.assertEqual(call(self.base, "POST", path + "/join", None, kb)[0], 200)
        call(self.base, "PUT", path, {"players": 2}, kh)
        self.assertEqual(call(self.base, "POST", path + "/result", {"outcome": "loss"}, ka)[0], 404)    # not Alice's match any more
        self.assertEqual(call(self.base, "POST", path + "/result", {"outcome": "win"}, kh)[0], 200)
        self.assertEqual(call(self.base, "POST", path + "/result", {"outcome": "loss"}, kb)[1], {"status": "counted"})

    def test_a_counted_team_match(self):
        """Four places: they fill, one leaves, another takes the place; a match that is played is offered to nobody."""
        host, *others = [self.player("P%d" % i)[1] for i in range(6)]
        m = call(self.base, "POST", "/v1/matches", {"port": 5003, "sealed": 2, "max_players": 4}, host)[1]
        path = "/v1/matches/" + m["id"]
        call(self.base, "PUT", path, {"players": 1}, host)
        for n, key in enumerate(others[:3]):
            self.assertEqual([x["players"] for x in self.listed()[1]], [n + 1])
            self.assertEqual(call(self.base, "POST", path + "/join", None, key)[0], 200)
            call(self.base, "PUT", path, {"players": n + 2}, host)
        self.assertEqual(self.listed()[1], [])
        self.assertEqual(call(self.base, "POST", path + "/join", None, others[3])[0], 409)
        call(self.base, "PUT", path, {"players": 3}, host)
        self.assertEqual([(x["players"], x["max_players"]) for x in self.listed()[1]], [(3, 4)])
        self.assertEqual(call(self.base, "POST", path + "/join", None, others[3])[0], 200)
        call(self.base, "PUT", path, {"players": 3, "open": False}, host)
        self.assertEqual(self.listed()[1], [])
        call(self.base, "PUT", path, {"players": 3, "open": True}, host)
        self.assertEqual(len(self.listed()[1]), 1)

    def test_free_text_is_plain(self):
        _, k = self.player("Host")
        call(self.base, "POST", "/v1/matches", {"port": 5003, "name": 'a"}{b\\ c', "rules": "<x>"}, k)
        m = self.listed()[1][0]
        self.assertEqual((m["name"], m["rules"]), ("ab c", "x"))

    def test_listing_expires(self):
        _, k = self.player("Host")
        _, m = call(self.base, "POST", "/v1/matches", {"port": 5003}, k)
        self.store.matches[m["id"]]["expires"] = 0
        self.assertEqual(self.listed()[1], [])

    def test_auth_and_validation(self):
        self.assertEqual(call(self.base, "POST", "/v1/matches", {"port": 1})[0], 401)
        self.assertEqual(call(self.base, "POST", "/v1/matches", {"port": 1}, "nope")[0], 401)
        self.assertEqual(call(self.base, "POST", "/v1/players", {"name": "<bad>"})[0], 400)
        for name in (None, 5, True, ["A"], {"a": 1}):
            self.assertEqual(call(self.base, "POST", "/v1/players", {"name": name})[0], 400, name)
        _, k = self.player("A")
        self.assertEqual(call(self.base, "POST", "/v1/matches", {"port": 70000}, k)[0], 400)
        _, k2 = self.player("B")
        _, m = call(self.base, "POST", "/v1/matches", {"port": 5003}, k)
        self.assertEqual(call(self.base, "DELETE", "/v1/matches/" + m["id"], None, k2)[0], 403)

    def test_results_counted_only_when_both_agree(self):
        ha, ka = self.player("Alpha"); hb, kb = self.player("Bravo"); _, kc = self.player("Outsider")
        _, m = call(self.base, "POST", "/v1/matches", {"port": 5003}, ka)
        mid = m["id"]
        self.assertEqual(call(self.base, "POST", f"/v1/matches/{mid}/result", {"outcome": "win"}, kc)[0], 404)   # not in the match
        self.assertEqual(call(self.base, "POST", f"/v1/matches/{mid}/join", None, kb)[0], 200)
        self.assertEqual(call(self.base, "GET", "/v1/leaderboard")[1], [])
        c, r = call(self.base, "POST", f"/v1/matches/{mid}/result", {"outcome": "win"}, ka)
        self.assertEqual(r["status"], "waiting for the other player")
        c, r = call(self.base, "POST", f"/v1/matches/{mid}/result", {"outcome": "loss"}, kb)
        self.assertEqual(r["status"], "counted")
        c, r = call(self.base, "POST", f"/v1/matches/{mid}/result", {"outcome": "loss"}, kb)
        self.assertEqual(r["status"], "already counted")
        board = call(self.base, "GET", "/v1/leaderboard")[1]
        self.assertEqual([(b["name"], b["wins"], b["losses"]) for b in board], [("Alpha", 1, 0), ("Bravo", 0, 1)])
        self.assertEqual(board[0]["rating"], 1012); self.assertEqual(board[1]["rating"], 988)

    def test_statistics_and_draws(self):
        _, ka = self.player("Alpha"); _, kb = self.player("Bravo")
        for round_, (oa, ob) in enumerate([("win", "loss"), ("draw", "draw")]):
            m = call(self.base, "POST", "/v1/matches", {"port": 5003 + round_}, ka)[1]["id"]
            call(self.base, "POST", f"/v1/matches/{m}/join", None, kb)
            self.store.matches[m]["listed"] -= 300                                    # (long enough ago for the match to have been played)
            call(self.base, "POST", f"/v1/matches/{m}/result", {"outcome": oa, "kills": 1, "deaths": 0, "seconds": 90, "ap": 12000}, ka)
            r = call(self.base, "POST", f"/v1/matches/{m}/result", {"outcome": ob, "kills": 0, "deaths": 1, "seconds": 90, "ap": "x"}, kb)[1]
            self.assertEqual(r["status"], "counted")
        a, b = call(self.base, "GET", "/v1/leaderboard")[1]
        self.assertEqual((a["name"], a["battles"], a["wins"], a["draws"], a["kills"], a["seconds"], a["best_ap"]), ("Alpha", 2, 1, 1, 2, 180, 12000))
        self.assertEqual((b["name"], b["battles"], b["losses"], b["draws"], b["deaths"], b["best_ap"]), ("Bravo", 2, 1, 1, 2, 0))
        self.assertEqual(a["rating"], 1012)   # the draw changed nothing

    def test_pilot_profile_and_history(self):
        _, ka = self.player("Alpha"); _, kb = self.player("Bravo")
        m = call(self.base, "POST", "/v1/matches", {"port": 5003}, ka)[1]["id"]
        call(self.base, "POST", f"/v1/matches/{m}/join", None, kb)
        self.store.matches[m]["listed"] -= 300
        call(self.base, "POST", f"/v1/matches/{m}/result", {"outcome": "win", "kills": 1, "seconds": 74, "ap": 45670}, ka)
        call(self.base, "POST", f"/v1/matches/{m}/result", {"outcome": "loss", "deaths": 1, "seconds": 74, "ap": 0}, kb)
        c, p = call(self.base, "GET", "/v1/pilots/alpha")
        self.assertEqual((p["wins"], p["kills"], p["battles"]), (1, 1, 1))
        self.assertEqual([(h["opponent"], h["outcome"], h["kills"], h["seconds"]) for h in p["recent"]], [("Bravo", "win", 1, 74)])
        p = call(self.base, "GET", "/v1/pilots/Bravo")[1]
        self.assertEqual([(h["opponent"], h["outcome"], h["deaths"]) for h in p["recent"]], [("Alpha", "loss", 1)])
        self.assertEqual(call(self.base, "GET", "/v1/pilots/Nobody")[0], 404)

    def test_both_claim_win_not_counted(self):
        _, ka = self.player("A"); _, kb = self.player("B")
        _, m = call(self.base, "POST", "/v1/matches", {"port": 5003}, ka)
        mid = m["id"]; call(self.base, "POST", f"/v1/matches/{mid}/join", None, kb)
        call(self.base, "POST", f"/v1/matches/{mid}/result", {"outcome": "win"}, ka)
        r = call(self.base, "POST", f"/v1/matches/{mid}/result", {"outcome": "win"}, kb)[1]
        self.assertTrue(r["status"].startswith("disagreement"))
        self.assertEqual(call(self.base, "GET", "/v1/leaderboard")[1], [])

    def test_listing_limit_per_address(self):
        _, k = self.player("Host")
        codes = [call(self.base, "POST", "/v1/matches", {"port": 5003 + i}, k)[0] for i in range(4)]
        self.assertEqual(codes, [201, 201, 201, 429])

    def result(self, mid, key, outcome, **body):
        return call(self.base, "POST", f"/v1/matches/{mid}/result", dict(body, outcome=outcome), key)[1]["status"]

    def test_games_are_apart(self):
        _, ka = self.player("Alpha"); _, kb = self.player("Bravo")
        four = call(self.base, "POST", "/v1/matches", {"port": 5003}, ka)[1]["id"]
        answer = call(self.base, "POST", "/v1/matches", {"port": 5004, "game": "acfa"}, ka)[1]["id"]
        self.assertEqual([m["id"] for m in self.listed()[1]], [four])      # (no game named: Armored Core 4)
        self.assertEqual([m["id"] for m in self.listed("?game=acfa")[1]], [answer])
        self.assertEqual(self.listed("?game=other")[0], 400)
        self.assertEqual(call(self.base, "POST", "/v1/matches", {"port": 5003, "game": "other"}, ka)[0], 400)
        call(self.base, "POST", f"/v1/matches/{answer}/join", None, kb)
        self.result(answer, ka, "win"); self.assertEqual(self.result(answer, kb, "loss"), "counted")
        self.assertEqual(call(self.base, "GET", "/v1/leaderboard")[1], [])
        self.assertEqual([b["name"] for b in call(self.base, "GET", "/v1/leaderboard?game=acfa")[1]], ["Alpha", "Bravo"])
        self.assertEqual(call(self.base, "GET", "/v1/pilots/Alpha")[0], 404)
        self.assertEqual(len(call(self.base, "GET", "/v1/pilots/Alpha?game=acfa")[1]["recent"]), 1)

    def test_rematch_room(self):
        _, ka = self.player("Alpha"); _, kb = self.player("Bravo"); _, kc = self.player("Charlie")
        m = call(self.base, "POST", "/v1/matches", {"port": 5003, "game": "acfa", "rematch": True, "max_players": 2}, ka)[1]["id"]
        listed = lambda: [x["players"] for x in self.listed("?game=acfa")[1]]
        put = lambda **b: call(self.base, "PUT", "/v1/matches/" + m, b, ka)[0]
        call(self.base, "POST", f"/v1/matches/{m}/join", None, kb)
        self.assertEqual(listed(), [1])                                    # (its host says how many are there)
        put(players=2); self.assertEqual(listed(), [])
        put(players=1); self.assertEqual(listed(), [1])
        put(open=False); self.assertEqual(listed(), [])
        self.assertEqual(self.result(m, ka, "win"), "waiting for the other player")
        self.assertEqual(self.result(m, kb, "loss"), "counted")
        self.assertEqual(put(open=True), 200); self.assertEqual(listed(), [1])   # a result does not close the room
        self.assertEqual(self.result(m, kb, "win"), "waiting for the other player")
        self.assertEqual(self.result(m, ka, "loss"), "counted")
        # (the other pilot's report never came: the next report starts another round)
        self.result(m, ka, "win"); self.assertEqual(self.result(m, ka, "draw"), "waiting for the other player")
        self.assertEqual(self.result(m, kb, "draw"), "counted")
        self.result(m, ka, "win"); self.store.matches[m]["round_at"] -= 1000
        self.assertEqual(self.result(m, kb, "loss"), "waiting for the other player")
        self.assertEqual(call(self.base, "POST", f"/v1/matches/{m}/join", None, kc)[0], 200)   # somebody else may take the place
        board = {b["name"]: (b["wins"], b["losses"], b["draws"]) for b in call(self.base, "GET", "/v1/leaderboard?game=acfa")[1]}
        self.assertEqual(board, {"Alpha": (1, 1, 1), "Bravo": (1, 1, 1)})

    def test_more_than_two_pilots(self):
        keys = {n: self.player(n)[1] for n in ("A", "B", "C", "D")}
        m = call(self.base, "POST", "/v1/matches", {"port": 5003, "game": "acfa", "rematch": True, "max_players": 4}, keys["A"])[1]["id"]
        for n in "BCD":
            call(self.base, "POST", f"/v1/matches/{m}/join", None, keys[n])
        def round_(**outcomes):
            return [self.result(m, keys[n], o, players=len(outcomes)) for n, o in outcomes.items()][-1]
        self.assertEqual(round_(A="win", B="win", C="loss", D="loss"), "counted")
        ratings = lambda: {b["name"]: b["rating"] for b in call(self.base, "GET", "/v1/leaderboard?game=acfa")[1]}
        self.assertEqual(ratings(), {"A": 1012, "B": 1012, "C": 988, "D": 988})
        self.assertEqual(call(self.base, "GET", "/v1/pilots/A?game=acfa")[1]["recent"][0]["opponent"], "C +1")
        self.assertEqual(round_(A="win", B="loss", C="loss"), "counted")
        self.assertEqual(sum(ratings().values()), 4000)
        self.assertEqual(round_(A="win", B="draw", C="loss"), "disagreement: not counted")
        self.assertEqual(round_(A="loss", B="loss", C="loss"), "disagreement: not counted")

    def test_old_database_keeps_its_ranking(self):
        path = os.path.join(self.tmp.name, "old.db")
        db = sqlite3.connect(path)
        db.executescript("""
            CREATE TABLE players(id TEXT PRIMARY KEY, name TEXT, key_hash TEXT, rating INTEGER DEFAULT 1000, wins INTEGER DEFAULT 0,
                losses INTEGER DEFAULT 0, created REAL, draws INTEGER DEFAULT 0, kills INTEGER DEFAULT 0, deaths INTEGER DEFAULT 0,
                seconds INTEGER DEFAULT 0, best_ap INTEGER DEFAULT 0);
            CREATE TABLE counted(match_id TEXT PRIMARY KEY, at REAL);
            CREATE TABLE history(match_id TEXT, player_id TEXT, opponent TEXT, outcome TEXT, kills INTEGER, deaths INTEGER,
                seconds INTEGER, ap INTEGER, at REAL);
            INSERT INTO players VALUES('p1','Alpha','h',1012,1,0,0,0,1,0,74,45670), ('p2','Idle','i',1000,0,0,0,0,0,0,0,0);
            INSERT INTO history VALUES('m1','p1','Bravo','win',1,0,74,45670,5);
        """)
        db.commit(); db.close()
        for _ in range(2):                                                 # (the second start finds it already upgraded)
            store = ac4_server.Store(path)
            self.assertEqual([(b["name"], b["rating"], b["best_ap"]) for b in store.leaderboard(10, "ac4")], [("Alpha", 1012, 45670)])
            self.assertEqual(store.profile("Alpha", 5, "ac4")["recent"][0]["opponent"], "Bravo")
            self.assertEqual(store.leaderboard(10, "acfa"), [])
            store.db.close()

    # -- what a stranger on the internet can do --
    def raw(self, data, wait=5):
        """Sends bytes as they are; the answer's status (None: the connection was closed without one)."""
        with socket.create_connection(self.srv.server_address, timeout=wait) as s:
            s.sendall(data)
            got = b""
            try:
                while b"\r\n" not in got:
                    part = s.recv(4096)
                    if not part:
                        return None
                    got += part
            except ConnectionError:
                return None
            return int(got.split()[1])

    def test_addresses_are_for_players_only(self):
        _, k = self.player("Host")
        call(self.base, "POST", "/v1/matches", {"port": 5003}, k)
        for key in (None, "nope"):
            c, r = call(self.base, "GET", "/v1/matches", None, key)
            self.assertEqual(c, 401); self.assertNotIn("host", json.dumps(r))
        self.assertEqual(len(self.listed()[1]), 1)

    def test_bad_bodies(self):
        _, k = self.player("Host")
        head = ("POST /v1/matches HTTP/1.1\r\nHost: x\r\nX-Key: %s\r\n" % k).encode()
        for length in (b"-1", b"abc", b"1e3", b"5, 5", b"+5", b"99999999999999999999"):
            self.assertEqual(self.raw(head + b"Content-Length: " + length + b"\r\n\r\n{}"), 400, length)
        self.assertEqual(self.raw(head + b"Content-Length: 2\r\nContent-Length: 4\r\n\r\n{}  "), 400)
        self.assertEqual(self.raw(head + b"Transfer-Encoding: chunked\r\n\r\n0\r\n\r\n"), 411)
        self.assertEqual(self.raw(head + b"Content-Length: 5000\r\n\r\n"), 413)
        for body in (b"[1]", b"{", b"\xff\xfe", b"[" * 4000):
            self.assertEqual(self.raw(head + b"Content-Length: %d\r\n\r\n" % len(body) + body), 400, body[:10])
        for query in ("limit=x", "limit=-5", "limit=1e9"):
            self.assertEqual(call(self.base, "GET", "/v1/leaderboard?" + query)[0], 400)
        self.assertEqual(call(self.base, "GET", "/v1/health")[0], 200)

    def test_slow_connections_are_cut_off(self):
        old = ac4_server.CONNECTION_LIFE
        ac4_server.CONNECTION_LIFE = 1
        try:
            with socket.create_connection(self.srv.server_address, timeout=10) as s:
                start = time.monotonic()
                with self.assertRaises(OSError):                # (a byte now and then, for ever)
                    while time.monotonic() - start < 8:
                        s.sendall(b"G")
                        time.sleep(0.2)
                self.assertLess(time.monotonic() - start, 5)
        finally:
            ac4_server.CONNECTION_LIFE = old

    def test_connections_per_address(self):
        idle = [socket.create_connection(self.srv.server_address, timeout=5) for _ in range(ac4_server.MAX_CONNECTIONS_PER_IP)]
        try:
            deadline = time.monotonic() + 5
            while len(self.srv.open) < len(idle) and time.monotonic() < deadline:
                time.sleep(0.02)
            self.assertIsNone(self.raw(b"GET /v1/health HTTP/1.0\r\n\r\n"))
        finally:
            for s in idle:
                s.close()
        deadline = time.monotonic() + 5
        while self.srv.open and time.monotonic() < deadline:
            time.sleep(0.02)
        self.assertEqual(self.raw(b"GET /v1/health HTTP/1.0\r\n\r\n"), 200)

    def test_requests_per_address(self):
        codes = {call(self.base, "GET", "/v1/health")[0] for _ in range(ac4_server.REQUESTS_PER_IP_MINUTE)}
        self.assertEqual(codes, {200})
        self.assertEqual(call(self.base, "GET", "/v1/health")[0], 429)

    def test_address_behind_a_proxy(self):
        path = os.path.join(self.tmp.name, "p.db")
        srv, store = ac4_server.serve(0, path, trust_proxy=True, host="127.0.0.1")
        threading.Thread(target=srv.serve_forever, daemon=True).start()
        base = "http://127.0.0.1:%d" % srv.server_address[1]
        def ask(method, path, body=None, key=None, via=()):
            body = sealed(method, path, body)
            c = http.client.HTTPConnection("127.0.0.1", srv.server_address[1], timeout=5)
            c.putrequest(method, path)
            for v in via:
                c.putheader("X-Forwarded-For", v)
            if key:
                c.putheader("X-Key", key)
            data = json.dumps(body).encode() if body is not None else b""
            c.putheader("Content-Length", str(len(data)))
            c.endheaders(data)
            r = c.getresponse()
            out = r.status, json.load(r)
            c.close()
            return out
        try:
            k = call(base, "POST", "/v1/players", {"name": "Host"})[1]["key"]
            hosts = lambda: [m["host"] for m in ask("GET", "/v1/matches", None, k)[1]]
            for via, seen in ((["203.0.113.7"], "203.0.113.7"), (["198.51.100.1, 203.0.113.8"], "203.0.113.8"),    # (the first is the player's own invention)
                              (["198.51.100.1", "203.0.113.9"], "203.0.113.9"), (["::ffff:203.0.113.10"], "203.0.113.10"),
                              (["nonsense"], "127.0.0.1"), ([], "127.0.0.1")):
                c, m = ask("POST", "/v1/matches", {"port": 5003}, k, via)
                self.assertEqual((c, hosts()), (201, [seen]), via)
                ask("DELETE", "/v1/matches/" + m["id"], None, k)
            self.assertEqual(ask("POST", "/v1/matches", {"port": 5003}, k, ["2001:db8::1"])[0], 400)
        finally:
            srv.shutdown(); srv.server_close(); store.db.close()

    def test_an_old_game_is_told_to_update(self):
        k = call(self.base, "POST", "/v1/players", {"name": "Old"})[1]["key"]
        for path, body in (("/v1/matches", {"port": 5003}), ("/v1/matches", {"port": 5003, "relay": True, "sealed": 1}), ("/v1/relay", {})):
            c, r = call(self.base, "POST", path, dict(body, sealed=body.get("sealed")), k)
            self.assertEqual(c, 426, path); self.assertIn("update the game", r["error"])
        self.assertEqual(call(self.base, "GET", "/v1/matches", None, k), (200, []))

    def test_limiter_forgets(self):
        lim = ac4_server.Limiter(1, 0.05)
        self.assertTrue(lim.allow("a")); self.assertFalse(lim.allow("a"))
        time.sleep(0.06)
        self.assertTrue(lim.allow("b")); self.assertEqual(list(lim.calls), ["b"])

    def test_one_address(self):
        self.assertEqual(ac4_server.who("2001:db8:1:2:3::4"), ac4_server.who("2001:db8:1:2::9"))
        self.assertNotEqual(ac4_server.who("2001:db8:1:2::9"), ac4_server.who("2001:db8:1:3::9"))
        self.assertEqual(ac4_server.who("::ffff:192.0.2.1"), "192.0.2.1")

    def test_impossible_results(self):
        _, ka = self.player("Alpha"); _, kb = self.player("Bravo")
        m = call(self.base, "POST", "/v1/matches", {"port": 5003}, ka)[1]["id"]
        call(self.base, "POST", f"/v1/matches/{m}/join", None, kb)
        path = f"/v1/matches/{m}/result"
        for lie in ({"kills": 2}, {"deaths": 2}, {"kills": 555819297}, {"ap": 53661}, {"seconds": 86401}, {"seconds": 600}):
            self.assertEqual(call(self.base, "POST", path, dict(lie, outcome="win"), ka)[0], 400, lie)
        self.assertEqual(self.result(m, ka, "win", kills=1, seconds=30, ap=45670), "waiting for the other player")
        self.assertEqual(self.result(m, kb, "loss", deaths=1, seconds=30), "counted")
        # more pilots destroyed than lost; and a listing that is gone takes nobody in
        m = call(self.base, "POST", "/v1/matches", {"port": 5003}, ka)[1]["id"]
        call(self.base, "POST", f"/v1/matches/{m}/join", None, kb)
        self.result(m, ka, "win", kills=1)
        self.assertEqual(self.result(m, kb, "loss", deaths=0), "disagreement: not counted")
        m = call(self.base, "POST", "/v1/matches", {"port": 5003}, ka)[1]["id"]
        call(self.base, "DELETE", "/v1/matches/" + m, None, ka)
        self.assertEqual(call(self.base, "POST", f"/v1/matches/{m}/join", None, kb)[0], 410)

    def test_the_most_a_match_can_give(self):
        """Each game's own limits: the most counts, one more does not."""
        for game, kills, ap in (("ac4", 1, 53660), ("acfa", 99, 59178)):
            _, ka = self.player("Alpha " + game); _, kb = self.player("Bravo " + game)
            m = call(self.base, "POST", "/v1/matches", {"port": 5003, "game": game}, ka)[1]["id"]
            call(self.base, "POST", f"/v1/matches/{m}/join", None, kb)
            for lie in ({"kills": kills + 1}, {"deaths": kills + 1}, {"ap": ap + 1}):
                self.assertEqual(call(self.base, "POST", f"/v1/matches/{m}/result", dict(lie, outcome="win"), ka)[0], 400, (game, lie))
            self.result(m, ka, "win", kills=kills, ap=ap)
            self.assertEqual(self.result(m, kb, "loss", deaths=kills), "counted")
            top = call(self.base, "GET", "/v1/leaderboard?game=" + game)[1][0]
            self.assertEqual((top["kills"], top["best_ap"]), (kills, ap))


if __name__ == "__main__":
    unittest.main()
