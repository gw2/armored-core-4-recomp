"""Tests for ac4_server.py: python -I server/test_server.py (starts a server on a free port)."""
import http.client, json, os, socket, sqlite3, subprocess, sys, tempfile, threading, time, unittest, urllib.request, urllib.error
sys.path.insert(0, os.path.dirname(__file__))
import ac4_admin, ac4_directory, ac4_server


def sealed(method, path, body):
    """What a game that seals its matches sends (older games are refused: test_an_old_game_is_told_to_update)."""
    if method == "POST" and path in ("/v1/matches", "/v1/relay", "/v1/ranked") and isinstance(body, dict) and "sealed" not in body:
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
    testers = True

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

    def test_the_hosts_ping(self):
        """The list shows the ping a host's game sent, the latest one; a host that sends none, or no number, is listed without."""
        _, k = self.player("Host")
        def ping():
            return self.listed()[1][0].get("host_ping", "none")
        m = "/v1/matches/" + call(self.base, "POST", "/v1/matches", {"port": 5003, "host_ping": 37}, k)[1]["id"]
        self.assertEqual(ping(), 37)
        for sent, shown in (({"host_ping": 52}, 52), ({}, 52), ({"players": 1, "open": True}, 52), ({"host_ping": 0}, 0),
                            ({"host_ping": "<b>"}, 0), ({"host_ping": True}, 0), ({"host_ping": None}, 0), ({"host_ping": [1]}, 0),
                            ({"host_ping": -5}, 0), ({"host_ping": 10 ** 30}, ac4_server.MAX_PING)):
            self.assertEqual(call(self.base, "PUT", m, sent, k)[0], 200)
            self.assertEqual(ping(), shown, sent)
        call(self.base, "DELETE", m, None, k)
        for sent in ({}, {"host_ping": "37"}, {"host_ping": 3.5}, {"host_ping": {"a": 1}}):
            m = "/v1/matches/" + call(self.base, "POST", "/v1/matches", dict({"port": 5003}, **sent), k)[1]["id"]
            self.assertEqual(ping(), "none", sent)
            call(self.base, "DELETE", m, None, k)
        m = call(self.base, "POST", "/v1/matches", {"port": 5003, "private": True, "host_ping": 8}, k)[1]["id"]
        self.assertEqual([(x["id"], x["host_ping"]) for x in self.listed("?private=1")[1]], [(m, 8)])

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
        mid, _ = self.ranked([ka, kb])
        self.assertEqual(call(self.base, "POST", f"/v1/matches/{mid}/result", {"outcome": "win"}, kc)[0], 404)   # not in the match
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
        for oa, ob in (("win", "loss"), ("draw", "draw")):
            m, _ = self.ranked([ka, kb])
            self.store.matches[m]["listed"] -= 300                                    # (long enough ago for the match to have been played)
            call(self.base, "POST", f"/v1/matches/{m}/result", {"outcome": oa, "kills": 1, "deaths": 0, "seconds": 90, "ap": 12000}, ka)
            r = call(self.base, "POST", f"/v1/matches/{m}/result", {"outcome": ob, "kills": 0, "deaths": 1, "seconds": 90, "ap": "x"}, kb)[1]
            self.assertEqual(r["status"], "counted")
        a, b = call(self.base, "GET", "/v1/leaderboard")[1]
        self.assertEqual((a["name"], a["battles"], a["wins"], a["draws"], a["kills"], a["seconds"], a["best_ap"]), ("Alpha", 2, 1, 1, 2, 180, 12000))
        self.assertEqual((b["name"], b["battles"], b["losses"], b["draws"], b["deaths"], b["best_ap"]), ("Bravo", 2, 1, 1, 2, 0))
        self.assertEqual(a["rating"], 1012)   # the draw changed nothing

    def test_a_name_with_a_space_has_its_page(self):
        _, ka = self.player("Heero Yuy"); _, kb = self.player("Bravo")
        m = call(self.base, "POST", "/v1/matches", {"port": 5003}, ka)[1]["id"]
        call(self.base, "POST", f"/v1/matches/{m}/join", None, kb)
        self.store.matches[m]["listed"] -= 300
        call(self.base, "POST", f"/v1/matches/{m}/result", {"outcome": "win", "kills": 1, "shots": 12}, ka)
        call(self.base, "POST", f"/v1/matches/{m}/result", {"outcome": "loss", "deaths": 1}, kb)
        c, p = call(self.base, "GET", "/v1/pilots/Heero%20Yuy?limit=4")
        self.assertEqual((c, p.get("name"), p.get("wins")), (200, "Heero Yuy", 1))
        c, p = call(self.base, "GET", "/v1/pilots/Heero%20Yuy/statistics")
        self.assertEqual((c, p.get("name"), p.get("shots")), (200, "Heero Yuy", 12))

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
        open_ = call(self.base, "POST", "/v1/matches", {"port": 5004, "game": "acfa"}, ka)[1]["id"]
        self.assertEqual([m["id"] for m in self.listed()[1]], [four])      # (no game named: Armored Core 4)
        self.assertEqual([m["id"] for m in self.listed("?game=acfa")[1]], [open_])
        self.assertEqual(self.listed("?game=other")[0], 400)
        self.assertEqual(call(self.base, "POST", "/v1/matches", {"port": 5003, "game": "other"}, ka)[0], 400)
        answer, _ = self.ranked([ka, kb], game="acfa")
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
        for name in ("Alpha", "Bravo"):
            p = call(self.base, "GET", "/v1/pilots/%s?game=acfa" % name)[1]
            self.assertEqual((p["wins"], p["losses"], p["draws"]), (1, 1, 1))

    def test_more_than_two_pilots(self):
        keys = {n: self.player(n)[1] for n in ("A", "B", "C", "D")}
        m = call(self.base, "POST", "/v1/matches", {"port": 5003, "game": "acfa", "rematch": True, "max_players": 4}, keys["A"])[1]["id"]
        for n in "BCD":
            call(self.base, "POST", f"/v1/matches/{m}/join", None, keys[n])
        def round_(**outcomes):
            return [self.result(m, keys[n], o, players=len(outcomes)) for n, o in outcomes.items()][-1]
        self.assertEqual(round_(A="win", B="win", C="loss", D="loss"), "counted")
        self.assertEqual((self.board(game="acfa"), self.board("multi", "acfa")), ({}, {}))       # (not ranked)
        self.assertEqual(call(self.base, "GET", "/v1/pilots/A?game=acfa")[1]["recent"][0]["opponent"], "C +1")
        self.assertEqual(round_(A="win", B="loss", C="loss"), "counted")
        self.assertEqual(call(self.base, "GET", "/v1/pilots/A?game=acfa")[1]["wins"], 2)
        self.assertEqual(round_(A="win", B="draw", C="loss"), "disagreement: not counted")
        self.assertEqual(round_(A="loss", B="loss", C="loss"), "disagreement: not counted")

    def test_old_database_keeps_its_totals(self):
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
            self.assertEqual(store.leaderboard(10, "ac4"), [])             # (only ranked matches count there, and there were none)
            p = store.profile("Alpha", 5, "ac4")
            self.assertEqual((p["wins"], p["rating"], p["best_ap"]), (1, 1000, 45670))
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
            m, _ = self.ranked([ka, kb], game=game)
            for lie in ({"kills": kills + 1}, {"deaths": kills + 1}, {"ap": ap + 1}):
                self.assertEqual(call(self.base, "POST", f"/v1/matches/{m}/result", dict(lie, outcome="win"), ka)[0], 400, (game, lie))
            self.result(m, ka, "win", kills=kills, ap=ap)
            self.assertEqual(self.result(m, kb, "loss", deaths=kills), "counted")
            top = call(self.base, "GET", "/v1/leaderboard?game=" + game)[1][0]
            self.assertEqual((top["kills"], top["best_ap"]), (kills, ap))

    # -- ranked matches --
    def ranked(self, keys, size=2, **more):
        """Puts players together through the queue; returns (match id, their keys, the host's first). They are on one address, which only
        the server's own test pilots may be (test_one_address_is_not_rated has others)."""
        with self.store.lock:
            for k in keys:
                self.store.db.execute("UPDATE players SET test=? WHERE key_hash=?", (int(self.testers), ac4_server.hashlib.sha256(k.encode()).hexdigest()))
            self.store.db.commit()
        tickets = [(k, call(self.base, "POST", "/v1/ranked", dict(more, size=size), k)[1]["ticket"]) for k in keys]
        ask = lambda: {k: call(self.base, "GET", "/v1/ranked/" + t, None, k)[1] for k, t in tickets}
        ask()
        states = ask()
        host, = [(k, t) for k, t in tickets if states[k]["state"] == "host"]
        self.assertEqual(sum(1 for s in states.values() if s["state"] == "wait"), size - 1)      # (the host has not listed it yet)
        c, m = call(self.base, "POST", "/v1/matches", dict(more, port=5003, relay=True, ranked=host[1]), host[0])
        self.assertEqual(c, 201)
        for k, s in ask().items():
            if k != host[0]:
                self.assertEqual((s["state"], s["id"], len(s["key"])), ("join", m["id"], 64))
                self.assertEqual(call(self.base, "POST", "/v1/matches/%s/join" % m["id"], None, k)[0], 200)
        return m["id"], [host[0]] + [k for k in keys if k != host[0]]

    def board(self, board="duel", game="ac4"):
        return {b["name"]: b["rating"] for b in call(self.base, "GET", "/v1/leaderboard?board=%s&game=%s" % (board, game))[1]}

    def test_only_ranked_matches_are_on_the_leaderboard(self):
        ka, kb, kc = (self.player(n)[1] for n in ("Alpha", "Bravo", "Charlie"))
        m = call(self.base, "POST", "/v1/matches", {"port": 5003}, ka)[1]["id"]
        call(self.base, "POST", f"/v1/matches/{m}/join", None, kb)
        self.result(m, ka, "win")
        self.assertEqual(self.result(m, kb, "loss"), "counted")
        self.assertEqual(self.board(), {})
        self.assertEqual(call(self.base, "GET", "/v1/pilots/Alpha")[1]["wins"], 1)
        m, _ = self.ranked([ka, kb])
        self.assertEqual(self.listed()[1], [])                                                   # nobody else sees it or gets in
        self.assertEqual(call(self.base, "POST", f"/v1/matches/{m}/join", None, kc)[0], 403)
        self.assertEqual(self.result(m, ka, "win"), "waiting for the other player")
        self.assertEqual(self.result(m, kb, "loss"), "counted")
        self.assertEqual(self.result(m, kb, "loss"), "already counted")
        self.assertEqual((self.board(), self.board("multi")), ({"Alpha": 1012, "Bravo": 988}, {}))
        self.assertEqual(call(self.base, "GET", "/v1/leaderboard?board=x")[0], 400)

    def test_ranked_matches_of_more_have_their_own_leaderboard(self):
        names = ("A", "B", "C", "D")
        keys = [self.player(n)[1] for n in names]
        m, _ = self.ranked(keys, 4, game="acfa")
        for k, o in zip(keys, ("win", "win", "loss", "loss")):
            status = self.result(m, k, o)
        self.assertEqual(status, "counted")
        self.assertEqual((self.board(game="acfa"), self.board("multi", "acfa")), ({}, dict(zip(names, (1012, 1012, 988, 988)))))

    def test_who_is_put_together(self):
        ka, kb, kc = (self.player(n)[1] for n in ("Alpha", "Bravo", "Charlie"))

        def wait(k, **b):
            return call(self.base, "POST", "/v1/ranked", dict({"size": 2}, **b), k)[1]["ticket"]

        def state(k, t):
            return call(self.base, "GET", "/v1/ranked/" + t, None, k)
        for b in ({"size": 3}, {"size": True}, {"size": 2, "game": "x"}, {}):
            self.assertEqual(call(self.base, "POST", "/v1/ranked", b, ka)[0], 400, b)
        self.assertEqual(call(self.base, "POST", "/v1/ranked", {"size": 2, "sealed": 1}, ka)[0], 426)
        a, b = wait(ka, version="1.60"), wait(kb, version="1.50")
        self.assertEqual([state(ka, a)[1], state(kb, b)[1]], [{"state": "wait"}] * 2)            # another regulation
        b2 = wait(kb, version="1.60")
        self.assertEqual(state(kb, b)[0], 404)                                                   # (the last one asked for counts)
        self.assertEqual(state(kc, a)[0], 404)                                                   # somebody else's ticket
        self.store.queue.waiting[b2]["rating"] = 1500
        self.assertEqual(state(ka, a)[1], {"state": "wait"})                                     # too far apart, for now
        self.store.queue.waiting[a]["since"] -= 60
        self.assertEqual(state(ka, a)[1], {"state": "host"})
        self.assertEqual(call(self.base, "POST", "/v1/matches", {"port": 1, "ranked": b2}, kb)[0], 403)   # not the host
        self.assertEqual(call(self.base, "DELETE", "/v1/ranked/" + a, None, ka)[0], 200)         # the host goes: the other waits on
        self.assertEqual(state(kb, b2)[1], {"state": "wait"})
        self.store.queue.waiting[b2]["heard"] -= 100                                             # Bravo's game is gone
        c = wait(kc, version="1.60")
        self.assertEqual(state(kc, c)[1], {"state": "wait"})
        self.assertEqual(state(kb, b2)[0], 404)

    def test_a_host_that_never_lists(self):
        ka, kb = (self.player(n)[1] for n in ("Alpha", "Bravo"))
        a, b = (call(self.base, "POST", "/v1/ranked", {"size": 2}, k)[1]["ticket"] for k in (ka, kb))
        self.assertEqual(call(self.base, "GET", "/v1/ranked/" + a, None, ka)[1], {"state": "host"})
        self.store.queue.waiting[a]["group"].since -= 1000
        self.assertEqual(call(self.base, "GET", "/v1/ranked/" + b, None, kb)[1], {"state": "wait"})
        self.assertEqual(call(self.base, "GET", "/v1/ranked/" + a, None, ka)[0], 404)

    def test_statistics(self):
        ka, kb = (self.player(n)[1] for n in ("Alpha", "Bravo"))
        for ap, parts in ((10000, ["HEAD-1", "CORE", "CORE", "", 5, 'x"{}']), (20001, ["HEAD-2", "CORE"])):
            m = call(self.base, "POST", "/v1/matches", {"port": 5003}, ka)[1]["id"]
            call(self.base, "POST", f"/v1/matches/{m}/join", None, kb)
            self.assertEqual(call(self.base, "POST", f"/v1/matches/{m}/result", {"outcome": "win", "shots": 100001}, ka)[0], 400)
            self.result(m, ka, "win", kills=1, ap=ap, shots=70, parts=parts, schematic="Mine")
            self.assertEqual(self.result(m, kb, "loss", deaths=1, shots=5, parts="x", schematic=["y"]), "counted")
        s = call(self.base, "GET", "/v1/pilots/alpha/statistics")[1]
        self.assertEqual(s, {"name": "Alpha", "battles": 2, "wins": 2, "losses": 0, "draws": 0, "kills": 2, "deaths": 0, "shots": 140, "average_ap": 15000,
                             "parts": [{"name": "CORE", "count": 2}, {"name": "HEAD-1", "count": 1}, {"name": "HEAD-2", "count": 1}, {"name": "x", "count": 1}],
                             "schematics": [{"name": "Mine", "count": 2}]})
        s = call(self.base, "GET", "/v1/pilots/Bravo/statistics")[1]
        self.assertEqual((s["deaths"], s["shots"], s["average_ap"], s["parts"], s["schematics"]), (2, 10, 0, [], []))
        self.assertEqual(call(self.base, "GET", "/v1/pilots/Nobody/statistics")[0], 404)

    # -- anti-cheat --
    def host_id(self, key):
        return self.store.auth(key)[0]

    def vouched(self, keys, **more):
        """A room of a host that says who plays; everybody has joined. Returns its id and begin(number, keys of who plays but the host)."""
        m = call(self.base, "POST", "/v1/matches", dict({"port": 5003, "rematch": True, "vouches": True, "max_players": 4}, **more), keys[0])[1]["id"]
        for k in keys[1:]:
            self.assertEqual(call(self.base, "POST", f"/v1/matches/{m}/join", None, k)[0], 200)

        def begin(number, playing, ids=None):
            ids = ids if ids is not None else [self.srv.relay.player_id(self.host_id(k)).hex() for k in playing]
            code = call(self.base, "PUT", "/v1/matches/" + m, {"playing": ids, "round": number}, keys[0])[0]
            self.store.matches[m]["listed"] -= 300
            self.store.matches[m]["round_at"] -= 300
            return code
        return m, begin

    def test_the_host_vouches_for_who_played(self):
        kh, ka, kx = (self.player(n)[1] for n in ("Host", "Alice", "Mallory"))
        m, begin = self.vouched([kh, ka, kx])
        path = f"/v1/matches/{m}/result"
        self.assertEqual(call(self.base, "POST", path, {"outcome": "win"}, ka)[0], 409)          # nobody plays yet
        for bad in ([], ["x"], [5], "x", None, [self.srv.relay.player_id("nobody").hex()], [self.srv.relay.player_id(self.host_id(kh)).hex()]):
            self.assertEqual(call(self.base, "PUT", "/v1/matches/" + m, {"playing": bad, "round": 1}, kh)[0], 400, bad)
        self.assertEqual(call(self.base, "PUT", "/v1/matches/" + m, {"playing": [self.srv.relay.player_id(self.host_id(kx)).hex()], "round": 1}, kx)[0], 403)
        self.assertEqual(begin(1, [ka]), 200)
        self.assertEqual(call(self.base, "POST", path, {"outcome": "win"}, kx)[0], 403)          # joined, but did not play
        self.assertEqual(self.result(m, kh, "loss", players=3), "waiting for the other player")  # (two play, whatever a report says)
        self.assertEqual(begin(1, [ka]), 200)                                                    # told again: the same match
        self.assertEqual(self.result(m, kh, "win"), "waiting for the other player")              # a second thought does not count
        self.assertEqual(self.result(m, ka, "win"), "counted")
        self.assertEqual(self.result(m, ka, "win"), "already counted")
        self.assertEqual(begin(2, [ka, kx]), 200)                                                # the next match, with all three
        self.assertEqual(self.result(m, kh, "win"), "waiting for the other player")
        self.assertEqual(self.result(m, ka, "win"), "waiting for the other player")
        self.assertEqual(self.result(m, kx, "loss"), "counted")
        self.assertEqual(self.store.profile("Mallory", 5, "ac4")["losses"], 1)
        self.assertEqual(self.store.profile("Alice", 5, "ac4")["wins"], 2)

    def test_a_vouched_ranked_match(self):
        ka, kb = (self.player(n)[1] for n in ("Alpha", "Bravo"))
        m, (host, other) = self.ranked([ka, kb], vouches=True)
        self.assertEqual(call(self.base, "POST", f"/v1/matches/{m}/result", {"outcome": "win"}, host)[0], 409)
        self.assertEqual(call(self.base, "PUT", "/v1/matches/" + m, {"playing": [self.srv.relay.player_id(self.host_id(other)).hex()], "round": 1}, host)[0], 200)
        self.assertEqual(self.result(m, host, "win"), "waiting for the other player")
        self.assertEqual(self.result(m, other, "loss"), "counted")
        self.assertEqual(self.result(m, other, "loss"), "already counted")
        self.assertEqual(sorted(self.board().values()), [988, 1012])
        keys = [self.player(n)[1] for n in ("A", "B", "C", "D")]                                 # four were put together, three came
        m, order = self.ranked(keys, 4, vouches=True)
        call(self.base, "PUT", "/v1/matches/" + m, {"playing": [self.srv.relay.player_id(self.host_id(k)).hex() for k in order[1:3]], "round": 1}, order[0])
        self.assertTrue(self.result(m, order[0], "win").startswith("not counted"))
        self.assertEqual(self.board("multi"), {})

    def test_reports_have_to_agree_on_length_and_ap(self):
        ka, kb = (self.player(n)[1] for n in ("Alpha", "Bravo"))
        m, begin = self.vouched([ka, kb])
        win, loss = dict(seconds=70, ap=30000, kills=1, others=[["loss", 0]]), dict(seconds=70, ap=0, deaths=1, others=[["win", 30000]])
        no, yes = "disagreement: not counted", "counted"
        cases = [({}, {}, yes), ({"seconds": 75}, {}, yes), ({"seconds": 76}, {}, no),
                 ({"ap": 35000}, {}, yes), ({"ap": 35001}, {}, no),                              # more left than the other copy saw
                 ({"ap": 20000}, {"others": None}, yes),                                         # (an older game says nothing of the others)
                 ({"others": None, "ap": 50000}, {}, no),                                        # ... which hides nothing from the other report
                 ({}, {"others": [["draw", 30000]]}, no), ({}, {"others": [["win", 30000], ["win", 1]]}, no)]
        for n, (a, b, expected) in enumerate(cases, 1):
            self.assertEqual(begin(n, [kb]), 200)
            self.result(m, ka, "win", **dict(win, **a))
            self.assertEqual(self.result(m, kb, "loss", **dict(loss, **b)), expected, (a, b))
        begin(50, [kb])
        for bad in ("x", [], [["win"]], [["x", 1]], [["win", "1"]], [["win", True]], [[["win"], 1]], [["win", 1]] * 4):
            self.assertEqual(call(self.base, "POST", f"/v1/matches/{m}/result", {"outcome": "win", "others": bad}, ka)[0], 400, bad)
        self.store.matches[m]["round_at"] = time.time() - 20                                     # begun 20 s ago, and it lasted 70?
        self.assertEqual(call(self.base, "POST", f"/v1/matches/{m}/result", dict(win, outcome="win"), ka)[0], 400)

    def say(self, mid, key, outcome, **body):
        code, reply = call(self.base, "POST", f"/v1/matches/{mid}/result", dict(body, outcome=outcome), key)
        self.assertEqual(code, 200, reply)
        return reply

    def test_a_cheater_in_a_duel(self):
        ka, kb, kc = (self.player(n)[1] for n in ("Alpha", "Bravo", "Cheater"))
        m, begin = self.vouched([ka, kb, kc])
        begin(1, [kc])
        self.assertEqual(self.say(m, kc, "win", place=1), {"status": "waiting for the other player", "again": "yes"})
        self.assertEqual(self.say(m, ka, "loss", place=0, caught=[[1, "shield"], [1, "speed"]]), {"status": "not counted: cheating was seen", "caught": "shield", "who": "other"})
        self.assertEqual(self.say(m, kc, "win", place=1), {"status": "not counted: cheating was seen", "caught": "shield", "who": "you"})   # (asked again)
        begin(2, [kc])                                                                           # the one who saw it is the first, or the only one, to report
        self.assertEqual(self.say(m, ka, "loss", place=0, caught=[[1, "speed"]])["who"], "other")
        begin(3, [kb])                                                                           # the next match counts as ever
        self.assertEqual(self.say(m, ka, "loss", place=0)["status"], "waiting for the other player")
        self.assertEqual(self.say(m, kb, "win", place=1), {"status": "counted"})
        self.assertEqual(call(self.base, "GET", "/v1/pilots/Cheater")[0], 404)                   # (no match of theirs counted)
        self.assertEqual(self.store.profile("Alpha", 5, "ac4")["losses"], 1)
        out = self.admin("caught")[1]
        self.assertIn("Cheater", out)
        self.assertIn("in 2 matches, seen by 1 pilots: shield, speed", out)
        self.assertEqual(self.admin("caught", "Cheater")[1].count("seen by Alpha"), 3)
        self.assertEqual(self.admin("caught", "Bravo"), (0, ""))

    def test_a_cheater_among_four(self):
        keys = [self.player(n)[1] for n in ("Alpha", "Bravo", "Charlie", "Delta")]
        a, b, c, d = keys
        m, begin = self.vouched(keys)
        written = lambda: sorted(self.store.db.execute("SELECT name,cheat FROM caught LEFT JOIN players ON id=player_id WHERE match_id=?", ("%s#%d" % (m, n),)).fetchall(), key=str)
        n = 1
        begin(n, [b, c, d])                                                                      # Charlie is at place 2, and says so later
        self.assertEqual(self.say(m, a, "win", place=0, caught=[[2, "ap"]])["who"], "other")
        self.assertEqual(written(), [(None, "ap")])
        self.assertEqual(self.say(m, b, "win", place=1)["who"], "other")
        self.assertEqual(self.say(m, c, "loss", place=2)["who"], "you")
        self.assertEqual(self.say(m, d, "loss", place=3, caught=[[2, "ap"]])["who"], "other")
        self.assertEqual(written(), [("Charlie", "ap")] * 2)
        n = 2
        begin(n, [b, c, d])                                                                      # Charlie never reports: the others are all somewhere else
        for k, place in ((a, 0), (b, 1), (d, 3)):
            self.say(m, k, "loss", place=place, caught=[[2, "clock"]])
        self.assertEqual(written(), [("Charlie", "clock")] * 3)
        n = 3
        begin(n, [b, c, d])                                                                      # Charlie says to be where Bravo is: nobody is named
        for k, place in ((a, 0), (b, 1), (c, 1), (d, 3)):
            self.assertEqual(self.say(m, k, "loss", place=place, caught=[[1, "clock"]] if k == a else [])["status"], "not counted: cheating was seen")
        self.assertEqual(written(), [(None, "clock")])

    def test_what_a_report_may_say_of_cheating(self):
        ka, kb = (self.player(n)[1] for n in ("Alpha", "Bravo"))
        m, begin = self.vouched([ka, kb])
        begin(1, [kb])
        for bad in ({"place": -1}, {"place": 8}, {"place": True}, {"place": "0"}, {"caught": "x"}, {"caught": [[1]]}, {"caught": [[1, "AP"]]}, {"caught": [[1, "ap", 2]]},
                    {"caught": [["1", "ap"]]}, {"caught": [[1, "x" * 17]]}, {"caught": [[1, "<b>"]]}, {"place": 1, "caught": [[1, "ap"]]}, {"caught": [[1, "ap"]] * 65}, {"caught": None}):
            self.assertEqual(call(self.base, "POST", f"/v1/matches/{m}/result", dict(bad, outcome="win"), ka)[0], 400, bad)
        self.assertEqual(self.store.db.execute("SELECT COUNT(*) FROM caught").fetchone()[0], 0)

    def test_cheating_in_a_match_nobody_vouches_for(self):
        ka, kb = (self.player(n)[1] for n in ("Alpha", "Bravo"))
        m, (host, other) = self.ranked([ka, kb])
        self.assertEqual(self.say(m, host, "win"), {"status": "waiting for the other player"})
        self.assertEqual(self.say(m, other, "loss", caught=[[0, "result"]])["status"], "not counted: cheating was seen")
        self.assertEqual(self.board(), {})

    def test_four_pilots_seen_in_any_order(self):
        keys = [self.player(n)[1] for n in ("A", "B", "C", "D")]
        m, begin = self.vouched(keys)
        ends = [("win", 36845), ("loss", 19118), ("win", 36887), ("loss", 0)]                    # (a real match of 2026-12-22)
        for number, lie, expected in ((1, 0, "counted"), (2, 9000, "disagreement: not counted")):
            begin(number, keys[1:])
            for i, k in enumerate(keys):
                others = [list(e) for j, e in enumerate(ends) if j != i]
                status = self.result(m, k, ends[i][0], ap=ends[i][1] + (lie if i == 1 else 0), seconds=180, deaths=int(i == 3), others=others[::-1])
            self.assertEqual(status, expected)

    def test_one_address_is_not_rated(self):
        self.testers = False
        ka, kb = (self.player(n)[1] for n in ("Alpha", "Bravo"))
        m, _ = self.ranked([ka, kb])
        self.result(m, ka, "win")
        self.assertEqual(self.result(m, kb, "loss"), "counted, but not rated: pilots on one address")
        self.assertEqual((self.board(), self.store.profile("Alpha", 5, "ac4")["wins"]), ({}, 1))
        m, _ = self.ranked([ka, kb])                                                             # Bravo from elsewhere: rated
        v, b = self.store.matches[m], self.host_id(kb)
        v["ips"] = {self.host_id(ka): {"198.51.100.1"}, b: {"203.0.113.7"}}
        for pid, outcome, ip in ((self.host_id(ka), "win", "198.51.100.1"), (b, "loss", "203.0.113.7")):
            status = self.store.report(m, pid, outcome, {}, ip)
        self.assertEqual((status, self.board()), ("counted", {"Alpha": 1012, "Bravo": 988}))
        m, _ = self.ranked([ka, kb])                                                             # ... who joined from Alpha's: not
        self.store.matches[m]["ips"] = {self.host_id(ka): {"198.51.100.1"}, b: {"198.51.100.1"}}
        self.store.report(m, self.host_id(ka), "win", {}, "198.51.100.1")
        self.assertIn("not rated", self.store.report(m, b, "loss", {}, "203.0.113.7"))

    def test_the_same_opponent_gives_less_and_less(self):
        ka, kb, kc = (self.player(n)[1] for n in ("Alpha", "Bravo", "Charlie"))
        gains, before = [], 1000
        for _ in range(8):
            m, _ = self.ranked([ka, kb])
            self.result(m, ka, "win"); self.assertEqual(self.result(m, kb, "loss"), "counted")
            now = self.board()
            self.assertEqual(now["Alpha"] + now["Bravo"], 2000)
            gains.append(now["Alpha"] - before); before = now["Alpha"]
        self.assertEqual(gains[0], 12)
        self.assertTrue(all(g >= 10 for g in gains[:3]) and gains[3] in (5, 6) and gains[4] in (2, 3) and gains[-1] == 0, gains)
        self.store.queue.waiting.clear()
        with self.store.lock:                                                                    # a day later they give all their points again
            self.store.db.execute("UPDATE history SET at=at-90000"); self.store.db.commit()
        m, _ = self.ranked([ka, kb])
        self.result(m, ka, "win"); self.result(m, kb, "loss")
        self.assertGreaterEqual(self.board()["Alpha"] - before, 9)
        before = self.board()["Alpha"]
        m, _ = self.ranked([ka, kc])                                                             # somebody else always did
        self.result(m, ka, "win"); self.result(m, kc, "loss")
        self.assertGreaterEqual(self.board()["Alpha"] - before, 9)

    def test_no_two_pilots_have_one_name(self):
        def name(n):
            c, r = call(self.base, "POST", "/v1/players", {"name": n})
            self.assertEqual(c, 201)
            return r["name"]
        self.assertEqual([name(n) for n in ("Heero", "Heero", "HEERO", "Heero 2", "Heero  2", "A" * 24, "A" * 24)],
                         ["Heero", "Heero 2", "HEERO 3", "Heero 2 2", "Heero  2 3", "A" * 24, "A" * 22 + " 2"])
        self.assertEqual(name("\uff28eero"), "\uff28eero 4")                                     # (a letter that only looks different)

    def test_an_old_database_gets_one_name_each(self):
        path = os.path.join(self.tmp.name, "names.db")
        ac4_server.Store(path).db.close()
        db = sqlite3.connect(path)
        db.execute("DROP INDEX players_one_name")
        for i, (n, at) in enumerate((("Heero", 3), ("heero", 1), ("Heero 2", 5), ("Duo", 2))):
            db.execute("INSERT INTO players(id,name,key_hash,created) VALUES(?,?,?,?)", ("p%d" % i, n, "h%d" % i, at))
        db.execute("PRAGMA user_version=1"); db.commit(); db.close()
        for _ in range(2):
            store = ac4_server.Store(path)
            self.assertEqual(dict(store.db.execute("SELECT id,name FROM players")), {"p0": "Heero 3", "p1": "heero", "p2": "Heero 2", "p3": "Duo"})
            store.db.close()

    # -- ac4_admin.py --
    def admin(self, *args):
        out = subprocess.run([sys.executable, "-I", os.path.join(os.path.dirname(os.path.abspath(__file__)), "ac4_admin.py"), "--db", os.path.join(self.tmp.name, "t.db"), *args],
                             capture_output=True, text=True, timeout=30)
        return out.returncode, out.stdout + out.stderr

    def everything(self):
        with self.store.lock:
            return {t: sorted(self.store.db.execute("SELECT * FROM " + t).fetchall()) for t in ("scores", "ranked", "statistics", "used", "history")}

    def test_admin_bans_a_pilot(self):
        ka, kb = (self.player(n)[1] for n in ("Alpha One", "Bravo"))
        m, _ = self.ranked([ka, kb])
        self.result(m, ka, "win"); self.result(m, kb, "loss")
        self.assertEqual(self.admin("ban", "alpha one")[0], 0)
        self.assertEqual(self.board(), {"Bravo": 988})
        c, r = call(self.base, "GET", "/v1/matches", None, ka)
        self.assertEqual(c, 403); self.assertIn("banned", r["error"])
        self.assertIn("BANNED", self.admin("pilots", "one")[1])
        self.assertNotIn("Bravo", self.admin("pilots", "one")[1])
        self.assertEqual(self.admin("unban", "Alpha One")[0], 0)
        self.assertEqual((call(self.base, "GET", "/v1/matches", None, ka)[0], self.board()["Alpha One"]), (200, 1012))
        self.assertEqual(self.admin("ban", "Nobody")[0], 1)

    def test_admin_takes_a_result_back(self):
        ka, kb = (self.player(n)[1] for n in ("Alpha", "Bravo"))
        def play(ap, **more):
            m, _ = self.ranked([ka, kb])
            self.store.matches[m]["listed"] -= 300
            self.result(m, ka, "win", kills=1, ap=ap, seconds=90, shots=7, parts=["HEAD", "CORE%d" % ap], schematic="Mine")
            self.assertEqual(self.result(m, kb, "loss", deaths=1, seconds=90, shots=3, parts=["HEAD"]), "counted")
            return m
        play(20000)
        before = self.everything()
        m = play(30000)
        self.assertIn(m, self.admin("results", "Alpha")[1])
        self.assertIn("rating +", self.admin("results", "Alpha")[1])
        code, text = self.admin("remove-result", m)
        self.assertEqual((code, "Alpha" in text and "Bravo" in text), (0, True), text)
        self.assertEqual(self.everything(), before)
        self.assertEqual(self.admin("remove-result", m)[0], 1)
        self.assertEqual(self.result(m, kb, "loss"), "already counted")                          # it does not come back

    def test_admin_gives_a_new_key(self):
        pid, old = self.player("Alpha")
        code, text = self.admin("new-key", "Alpha")
        new = [l[4:] for l in text.splitlines() if l.startswith("key=")]
        self.assertEqual((code, len(new)), (0, 1))
        self.assertEqual((call(self.base, "GET", "/v1/matches", None, old)[0], call(self.base, "GET", "/v1/matches", None, new[0])[0]), (401, 200))
        self.assertEqual(self.host_id(new[0]), pid)

    def test_admin_marks_test_pilots(self):
        self.testers = False
        ka, kb = (self.player(n)[1] for n in ("Alpha", "Bravo"))
        def play():
            m, _ = self.ranked([ka, kb])
            for n in marked:
                self.assertEqual(self.admin("test-pilot", n, "on")[0], 0)
            self.result(m, ka, "win")
            return self.result(m, kb, "loss")
        marked = ["Alpha"]
        self.assertIn("not rated", play())                                                       # (all of them have to be)
        marked = ["Alpha", "Bravo"]
        self.assertEqual(play(), "counted")

    # -- private rooms --
    def test_private_room(self):
        kh, kj, ko = (self.player(n)[1] for n in ("Host", "Joiner", "Other"))
        m = call(self.base, "POST", "/v1/matches", {"port": 5003, "relay": True, "private": True, "rematch": True}, kh)[1]
        path = "/v1/matches/%s/join" % m["id"]
        self.assertRegex(m["password"], "^[A-Z2-9]{6}$")
        self.assertEqual(self.listed()[1], [])                                                   # (a game that knows no private rooms)
        room, = self.listed("?private=1")[1]
        self.assertEqual((room["id"], room["private"]), (m["id"], True))
        self.assertNotIn("key", room)
        self.assertNotIn(m["password"], json.dumps(room))
        self.assertEqual(call(self.base, "POST", path, {"password": m["password"].lower()}, kj)[1]["key"],
                         self.srv.relay.match_key(m["id"], self.store.auth(kj)[0]).hex())
        for wrong in (None, "", 5, "AAAAA1", "\u00e9"):
            c, r = call(self.base, "POST", path, {"password": wrong}, ko)
            self.assertEqual(c, 403, wrong)
            self.assertNotIn("key", r)
        self.assertEqual(call(self.base, "POST", path, {"password": m["password"]}, ko)[0], 429)  # (guessing is slow)
        self.assertNotIn("password", call(self.base, "POST", "/v1/matches", {"port": 5004}, kh)[1])

    # -- the list of servers --
    def test_list_of_servers(self):
        there = {("one.example.org", 443): ({"name": "One <b>", "listed": True}, ""), ("8.8.4.4", 8444): ({"name": "", "listed": True}, "ab" * 32),
                 ("shy.example.org", 443): ({"name": "Shy", "listed": False}, "")}
        d = ac4_directory.Directory(("main.example.org:8444", "Main"), ask=lambda h, p: there.get((h, p)))
        srv, store = ac4_server.serve(0, os.path.join(self.tmp.name, "l.db"), host="127.0.0.1", directory=d)
        threading.Thread(target=srv.serve_forever, daemon=True).start()
        base = "http://127.0.0.1:%d" % srv.server_address[1]
        try:
            codes = [call(base, "POST", "/v1/servers", b)[0] for b in (
                {"address": "ONE.example.org"}, {"address": "8.8.4.4:8444"}, {"address": "shy.example.org"}, {"address": "gone.example.org"},
                {"address": "localhost"}, {"address": "one.example.org/x"}, {"address": 5}, {"port": 99999}, {})]
            self.assertEqual(codes, [200, 200] + [400] * 7)
            listed = lambda: {s["address"]: (s["name"], s["fingerprint"]) for s in call(base, "GET", "/v1/servers")[1]}
            self.assertEqual(listed(), {"main.example.org:8444": ("Main", ""), "8.8.4.4:8444": ("8.8.4.4:8444", "ab" * 32),
                                        "one.example.org": ("One b", "")})
            d.servers["one.example.org"]["until"] = 0
            self.assertEqual(len(listed()), 2)
            call(base, "POST", "/v1/servers", {})
            self.assertEqual(call(base, "POST", "/v1/servers", {})[0], 429)
        finally:
            srv.shutdown(); srv.server_close(); srv.relay.close(); store.db.close()
        self.assertEqual(call(self.base, "GET", "/v1/servers")[0], 404)                          # (kept by one server only)
        self.assertEqual(call(self.base, "GET", "/v1/about")[1], {"name": "", "listed": False})
        for inside in ("127.0.0.1", "192.168.1.29", "10.0.0.1", "localhost"):                    # (it is not sent into its own network)
            self.assertIsNone(ac4_directory.ask(inside, 443))

    def test_list_settings(self):
        s = ac4_directory.Settings({"AC4_HTTPS": "duckdns", "AC4_DUCKDNS_NAME": "mine", "AC4_HTTPS_PORT": "8444"})
        self.assertEqual((s.telling(), s.listed, s.keeps), ({"address": "mine.duckdns.org"}, True, False))   # (443 outside)
        self.assertEqual(ac4_directory.Settings({"AC4_HTTPS": "selfsigned", "AC4_HTTPS_PORT": "8444"}).telling(), {"port": 8444})
        self.assertEqual(ac4_directory.Settings({"AC4_HTTPS": "ip"}).telling(), {"port": 443})
        self.assertFalse(ac4_directory.Settings({"AC4_HTTPS": "ip", "AC4_DIRECTORY": "none"}).listed)
        self.assertFalse(ac4_directory.Settings({}).listed)                                      # (started by hand, without HTTPS)


if __name__ == "__main__":
    unittest.main()
