"""Tests for ac4_server.py: python -I -m unittest server/test_server.py (starts a server on a free port)."""
import json, os, sys, tempfile, threading, unittest, urllib.request, urllib.error
sys.path.insert(0, os.path.dirname(__file__))
import ac4_server


def call(base, method, path, body=None, key=None):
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
        self.srv.shutdown(); self.srv.server_close(); self.store.db.close(); self.tmp.cleanup()

    def player(self, name):
        c, r = call(self.base, "POST", "/v1/players", {"name": name})
        self.assertEqual(c, 201)
        return r["player_id"], r["key"]

    def test_list_heartbeat_remove(self):
        _, k = self.player("Host")
        c, m = call(self.base, "POST", "/v1/matches", {"port": 5003, "name": "m", "version": "1"}, k)
        self.assertEqual(c, 201)
        c, lst = call(self.base, "GET", "/v1/matches")
        self.assertEqual([x["id"] for x in lst], [m["id"]])
        self.assertEqual(lst[0]["host"], "127.0.0.1"); self.assertEqual(lst[0]["port"], 5003)
        self.assertEqual(call(self.base, "GET", "/v1/matches?version=2")[1], [])
        self.assertEqual(call(self.base, "PUT", "/v1/matches/" + m["id"], {"players": 2}, k)[0], 200)
        self.assertEqual(call(self.base, "GET", "/v1/matches")[1], [])          # full (2 of 2)
        self.assertEqual(call(self.base, "DELETE", "/v1/matches/" + m["id"], None, k)[0], 200)
        self.assertEqual(call(self.base, "GET", "/v1/matches")[1], [])

    def test_join_fills_the_match(self):
        _, kh = self.player("Host")
        _, kj = self.player("Joiner")
        m = call(self.base, "POST", "/v1/matches", {"port": 5003, "version": "1"}, kh)[1]
        self.assertEqual(call(self.base, "GET", "/v1/matches")[1][0]["players"], 1)
        self.assertEqual(call(self.base, "POST", "/v1/matches/" + m["id"] + "/join", None, kj)[0], 200)
        self.assertEqual(call(self.base, "GET", "/v1/matches")[1], [])          # full: off the list
        self.assertEqual(call(self.base, "PUT", "/v1/matches/" + m["id"], {}, kh)[0], 200)  # (a plain heartbeat keeps it full)
        self.assertEqual(call(self.base, "GET", "/v1/matches")[1], [])

    def test_free_text_is_plain(self):
        _, k = self.player("Host")
        call(self.base, "POST", "/v1/matches", {"port": 5003, "name": 'a"}{b\\ c', "rules": "<x>"}, k)
        m = call(self.base, "GET", "/v1/matches")[1][0]
        self.assertEqual((m["name"], m["rules"]), ("ab c", "x"))

    def test_listing_expires(self):
        _, k = self.player("Host")
        _, m = call(self.base, "POST", "/v1/matches", {"port": 5003}, k)
        self.store.matches[m["id"]]["expires"] = 0
        self.assertEqual(call(self.base, "GET", "/v1/matches")[1], [])

    def test_auth_and_validation(self):
        self.assertEqual(call(self.base, "POST", "/v1/matches", {"port": 1})[0], 401)
        self.assertEqual(call(self.base, "POST", "/v1/matches", {"port": 1}, "nope")[0], 401)
        self.assertEqual(call(self.base, "POST", "/v1/players", {"name": "<bad>"})[0], 400)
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


if __name__ == "__main__":
    unittest.main()
