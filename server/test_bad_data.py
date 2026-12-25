"""Damaged, garbled and impossible data sent to a running server, the way the games reach it (HTTPS, and UDP for bringing players together):
    python -I server/test_bad_data.py [address]        (acmp.duckdns.org if none; tools/run_tests.ps1 -BadData runs it)
The server must refuse it or make it harmless, never fail over it, and show none of it on the leaderboard.
It signs up pilots called BadData... and plays a few pretend matches between them, so they stay in that server's rankings until they are
taken out of its database: the ids are printed at the end. Nobody else's row may change, and that is one of the tests.
"""
import http.client, json, os, random, socket, ssl, sys, time, unittest

HOST = sys.argv.pop(1) if len(sys.argv) > 1 and not sys.argv[1].startswith("-") else "acmp.duckdns.org"
PACE = 0.35             # seconds between two requests: the server takes 240 a minute from one address, and a game may be playing beside this
TAG = "%04x" % random.randrange(1 << 16)
BIG = 555819297         # the kills For Answer once took from damaged data
HERE = b"ACN2\x01"
CALL = b"ACN2\x04"


class Server:
    last = 0.0
    codes = []          # every answer's status

    @classmethod
    def ask(cls, method, path, body=None, key=None, raw=None):
        """The status and the answer. raw: the body's bytes as they are."""
        time.sleep(max(0, cls.last + PACE - time.monotonic()))
        cls.last = time.monotonic()
        c = http.client.HTTPSConnection(HOST, 443, context=ssl.create_default_context(), timeout=15)
        try:
            data = raw if raw is not None else json.dumps(body).encode() if body is not None else None
            c.request(method, path, data, {"X-Key": key} if key else {})
            r = c.getresponse()
            text = r.read()
        finally:
            c.close()
        cls.codes.append((r.status, method, path, data))
        try:
            return r.status, json.loads(text)
        except ValueError:
            return r.status, text


ask = Server.ask


def board(game):
    """The rows of both leaderboards: 1 VS 1, and matches of more pilots."""
    both = []
    for which in ("duel", "multi"):
        code, rows = ask("GET", "/v1/leaderboard?limit=100&board=%s&game=%s" % (which, game))
        assert code == 200, (code, rows)
        both += [dict(r, board=which) for r in rows]
    return both


def others(rows):
    """The rows of everybody but this test's pilots, without the rank (which a new pilot moves)."""
    return sorted(json.dumps({k: v for k, v in r.items() if k != "rank"}, sort_keys=True) for r in rows if not r["name"].startswith("BadData"))


class BadData(unittest.TestCase):
    maxDiff = None

    @classmethod
    def setUpClass(cls):
        cls.pilots, cls.seen = {}, set()
        cls.before = {g: others(board(g)) for g in ("ac4", "acfa")}
        cls.a, cls.b, cls.c = (cls.sign_up("BadData%s %s" % (TAG, n)) for n in "ABC")

    @classmethod
    def tearDownClass(cls):
        print("pilots signed up: " + " ".join(cls.pilots), flush=True)

    @classmethod
    def sign_up(cls, name):
        code, r = ask("POST", "/v1/players", {"name": name})
        assert code == 201, (code, r)
        cls.pilots[r["player_id"]] = name
        return dict(r, name=name)

    def listed(self, game="ac4", **body):
        code, r = ask("POST", "/v1/matches", dict({"port": 5003, "version": "baddata", "game": game, "sealed": 2}, **body), self.a["key"])
        self.assertEqual(code, 201, r)
        self.addCleanup(ask, "DELETE", "/v1/matches/" + r["id"], None, self.a["key"])
        return r["id"]

    def match(self, game="ac4", **body):
        """A match of A (its host) and B."""
        mid = self.listed(game, **body)
        self.assertEqual(ask("POST", "/v1/matches/%s/join" % mid, None, self.b["key"])[0], 200)
        return mid

    def report(self, mid, pilot, outcome="win", raw=None, **stats):
        """As the games send it."""
        body = dict({"outcome": outcome, "kills": 0, "deaths": 0, "seconds": 30, "ap": 0}, **stats)
        return ask("POST", "/v1/matches/%s/result" % mid, body, pilot["key"], raw)

    def totals(self, game):
        """A's and B's own pages (these matches are unranked: they are on no leaderboard)."""
        pages = [ask("GET", "/v1/pilots/%s?limit=1&game=%s" % (p["name"].replace(" ", "%20"), game)) for p in (self.a, self.b)]
        self.assertTrue(all(code in (200, 404) for code, _ in pages), pages)
        for p, (code, _) in zip((self.a, self.b), pages):       # (404: nothing counted yet; from the first page on there always is one)
            self.assertFalse(code == 404 and (p["name"], game) in self.seen, "the page of %s is gone" % p["name"])
            if code == 200:
                self.seen.add((p["name"], game))
        return [{k: page.get(k, 0) if code == 200 else 0 for k in ("battles", "wins", "losses", "kills", "deaths", "seconds", "best_ap")} for code, page in pages]

    def used(self, pilot, game):
        code, r = ask("GET", "/v1/pilots/%s/statistics?game=%s" % (pilot["name"].replace(" ", "%20"), game))
        return (r["shots"], r["parts"], r["schematics"]) if code == 200 else (0, [], [])

    # -- results --
    def impossible(self, game, **listing):
        """Every number too large, from the winner and from the loser: refused, and the match still counts as it really ended."""
        mid, start = self.match(game, **listing), self.totals(game)
        wrong = []
        for field in ("kills", "deaths", "seconds", "ap"):
            for value in (BIG, 100000, 2 ** 31 - 1, 2 ** 32 - 1, 2 ** 64, 10 ** 300):
                pilot, outcome = ((self.a, "win"), (self.b, "loss"))[value % 2]
                code, r = self.report(mid, pilot, outcome, **{field: value})
                if code != 400:
                    wrong.append((field, value, code, r))
        self.assertEqual(wrong, [], "not refused")
        self.assertEqual(self.totals(game), start, "on the leaderboard")
        self.assertEqual(self.report(mid, self.a, "win", kills=1, ap=30000)[1], {"status": "waiting for the other player"})
        self.assertEqual(self.report(mid, self.b, "loss", deaths=1)[1], {"status": "counted"})
        a, b = self.totals(game)
        self.assertEqual((a["wins"] - start[0]["wins"], a["kills"] - start[0]["kills"], b["deaths"] - start[1]["deaths"]), (1, 1, 1))

    def test_impossible_numbers_armored_core_4(self):
        self.impossible("ac4")

    def test_impossible_numbers_for_answer(self):
        self.impossible("acfa", rematch=True, max_players=2)

    def test_numbers_that_are_none(self):
        """Below zero, text, fractions, lists...: refused, or taken as 0. Never anything else in the totals."""
        mid, start = self.match("acfa", rematch=True), self.totals("acfa")
        counted = 0
        for bad in ("-1", "-555819297", "-1e999", '"555819297"', "555819297.0", "1e9", "NaN", "Infinity", "null", "true", "[555819297]", '{"a": 1}'):
            line = '{"outcome": "%s", "kills": %s, "deaths": %s, "seconds": %s, "ap": %s}'
            said = [self.report(mid, p, raw=(line % ((o,) + (bad,) * 4)).encode()) for p, o in ((self.a, "win"), (self.b, "loss"))]
            self.assertTrue(all(c in (200, 400) for c, _ in said), (bad, said))
            counted += said[1] == (200, {"status": "counted"})
        a, b = self.totals("acfa")
        for now, was in ((a, start[0]), (b, start[1])):
            self.assertEqual({k: now[k] - was[k] for k in ("kills", "deaths", "seconds", "best_ap")}, dict(kills=0, deaths=0, seconds=0, best_ap=0))
            self.assertEqual(now["battles"] - was["battles"], counted)

    def test_impossible_statistics(self):
        """More shots than a match has: refused. Names of parts and of a schematic that no game sends: left out of the statistics, or in them with
        no quotes, brackets or backslashes (a player types a schematic's name: one odd letter does not lose it)."""
        mid, start = self.match("acfa", rematch=True), self.used(self.a, "acfa")
        for shots in (100001, 2 ** 31, 10 ** 9):
            self.assertEqual(self.report(mid, self.a, "win", shots=shots)[0], 400, shots)
        names = ["x" * 33, "a\\b", "<b>", '"', "[P]", "\u202e", "a\nb", "", 5, None, ["x"], {"a": 1}]
        for parts, schematic in [(names, n) for n in names] + [("RIFLE", "x" * 33), (5, 5), ({"a": 1}, ["x"])]:
            self.assertEqual(self.report(mid, self.a, "win", parts=parts, schematic=schematic)[0], 200, (parts, schematic))
            self.assertEqual(self.report(mid, self.b, "loss")[1], {"status": "counted"}, (parts, schematic))
        shots, parts, schematics = self.used(self.a, "acfa")
        self.assertEqual((shots, start), (0, (0, [], [])))
        self.assertEqual({p["name"] for p in parts}, {"P", "ab", "b"})          # (of "[P]", "a\\b" and "<b>")
        self.assertEqual({p["name"] for p in schematics}, {"P", "ab", "b"})

    def test_ranked_that_is_none(self):
        """A queue nobody can be in, a ticket nobody has, or somebody else's: refused; and an unranked match is on no leaderboard."""
        for body in ({"size": 3}, {"size": 0}, {"size": "2"}, {"size": 2 ** 64}, {"size": [2]}, {"size": 2, "game": "x"}, {"size": 2, "sealed": 1}):
            code, r = ask("POST", "/v1/ranked", dict({"game": "ac4", "version": "baddata", "sealed": 2}, **body), self.a["key"])
            self.assertIn(code, (400, 426), (body, r))
        code, mine = ask("POST", "/v1/ranked", {"game": "ac4", "version": "baddata", "size": 8, "sealed": 2}, self.a["key"])
        self.assertEqual(code, 201, mine)
        self.addCleanup(ask, "DELETE", "/v1/ranked/" + mine["ticket"], None, self.a["key"])
        self.assertEqual(ask("GET", "/v1/ranked/" + mine["ticket"], None, self.b["key"])[0], 404, "somebody else's ticket")
        self.assertEqual(ask("GET", "/v1/ranked/" + "0" * len(mine["ticket"]), None, self.a["key"])[0], 404)
        for ticket in (mine["ticket"], "0" * len(mine["ticket"]), "", 5, ["x"], {"a": 1}, True):    # (still waiting: nobody to play with)
            code, r = ask("POST", "/v1/matches", {"port": 5003, "version": "baddata", "game": "ac4", "sealed": 2, "relay": True, "max_players": 8, "ranked": ticket}, self.a["key"])
            self.assertIn(code, (400, 403, 404, 409), (ticket, r))
        self.assertEqual([r for g in ("ac4", "acfa") for r in board(g) if r["name"].startswith("BadData")], [])

    def test_garbled_reports(self):
        """Reports cut off, with bytes changed or no report at all: refused, and nothing is counted."""
        mid, start = self.match("ac4"), self.totals("ac4")
        good = b'{"outcome": "win", "kills": 1, "deaths": 0, "seconds": 30, "ap": 30000}'
        rng = random.Random(7)
        bodies = [b"", b"{}", b"[]", b"null", b"\x00" * 40, b"\xff\xfe" + good, good[:-1], good[:20], good + good, b"[" * 4000, rng.randbytes(200),
                  good.replace(b"win", b"WIN"), good.replace(b'"win"', b"[]"), good.replace(b'"win"', b"1"), good.replace(b'"win"', b'"win\\u0000"'),
                  good.replace(b"win", b"win' OR 1=1 --")]
        said = [(x[:30], self.report(mid, self.a, raw=x)) for x in bodies]
        self.assertEqual([s for s in said if s[1][0] != 400], [], "not refused")
        for _ in range(25):                                         # (some still read as a report: then it is the one report of A, and waits for B)
            x = bytearray(good)
            for _ in range(rng.randrange(1, 4)):
                x[rng.randrange(len(x))] = rng.randrange(256)
            code, r = self.report(mid, self.a, raw=bytes(x))
            self.assertTrue(code == 400 or r == {"status": "waiting for the other player"}, (bytes(x), code, r))
        self.assertEqual(self.totals("ac4"), start)

    def test_results_that_contradict(self):
        """Two winners, two losers, more destroyed than lost, a draw against a win: not counted."""
        mid, start = self.match("acfa", rematch=True), self.totals("acfa")
        for (oa, sa), (ob, sb) in ((("win", {}), ("win", {})), (("loss", {}), ("loss", {})), (("draw", {}), ("win", {})),
                                   (("win", dict(kills=1)), ("loss", dict(deaths=0))), (("win", dict(kills=99)), ("loss", dict(deaths=1)))):
            self.report(mid, self.a, oa, **sa)
            code, r = self.report(mid, self.b, ob, **sb)
            self.assertEqual((code, r), (200, {"status": "disagreement: not counted"}), (oa, sa, ob, sb))
        self.assertEqual(self.totals("acfa"), start)

    def test_reports_of_who_did_not_play(self):
        """From a stranger, without a key, for a match that is not there, by one pilot alone, or twice."""
        mid, start = self.match("ac4"), self.totals("ac4")
        self.assertEqual(self.report(mid, self.c, "win")[0], 404)
        self.assertEqual(self.report(mid, {"key": None}, "win")[0], 401)
        self.assertEqual(self.report(mid, {"key": "x" * 32}, "win")[0], 401)
        for other in ("000000000000", "%00", "a" * 500, "..", "'"):
            self.assertIn(self.report(other, self.a, "win")[0], (400, 404))
        for _ in range(3):
            self.assertEqual(self.report(mid, self.a, "win", kills=1)[1], {"status": "waiting for the other player"})
        self.assertEqual(self.totals("ac4"), start)
        self.assertEqual(self.report(mid, self.b, "loss", deaths=1)[1], {"status": "counted"})
        once = self.totals("ac4")
        for p, o in ((self.a, "win"), (self.b, "loss")):
            self.assertEqual(self.report(mid, p, o)[1], {"status": "already counted"})
        self.assertEqual(self.totals("ac4"), once)

    def one_too_many(self, game, field, most, **listing):
        """One more than the game allows is refused, from either player; the most it allows counts."""
        mid = self.match(game, **listing)
        start = self.totals(game)
        for pilot, outcome in ((self.a, "win"), (self.b, "loss")):
            self.assertEqual(self.report(mid, pilot, outcome, **{field: most + 1})[0], 400, "%s %s was taken" % (most + 1, field))
        self.assertEqual(self.totals(game), start)
        self.report(mid, self.a, "win", **{field: most})
        self.assertEqual(self.report(mid, self.b, "loss", deaths=most if field == "kills" else 0)[1], {"status": "counted"})
        return self.totals(game)[0], start[0]

    def test_the_most_ap(self):
        """The AP left is the winner's word alone: no more than the machine with the most AP has (53660, in For Answer 59178)."""
        for game, most, listing in (("ac4", 53660, {}), ("acfa", 59178, {"rematch": True})):
            now, _ = self.one_too_many(game, "ap", most, **listing)
            self.assertEqual(now["best_ap"], most, game)

    def test_the_most_kills(self):
        """One in Armored Core 4 (a match of two, one life each), also if both players say more; 99 in For Answer (it has respawning)."""
        for game, most, listing in (("ac4", 1, {}), ("acfa", 99, {"rematch": True})):
            now, was = self.one_too_many(game, "kills", most, **listing)
            self.assertEqual(now["kills"] - was["kills"], most, game)

    # -- everything else a game sends --
    def test_garbled_names(self):
        for name in ("", " ", "a" * 25, "a\nb", "<b>x</b>", "x\x00y", "\ud800", "\u202eevil", {}, [], "a\"}{"):
            code, r = ask("POST", "/v1/players", {"name": name})
            self.assertEqual(code, 400, (name, r))
        for raw in (b"", b"{", b"null", b"\xff\xfe\x00", b"[" * 4000):
            self.assertEqual(ask("POST", "/v1/players", raw=raw)[0], 400, raw[:10])

    def test_a_name_that_is_no_text(self):
        for name in (None, 5, True):
            code, r = ask("POST", "/v1/players", {"name": name})
            if code == 201:
                self.pilots[r["player_id"]] = str(name)
            self.assertEqual(code, 400, "a pilot was signed up under the name %s" % name)

    def test_garbled_listings(self):
        for port in (0, -1, 65536, BIG, 2 ** 64, 5003.0, "5003", None, True, [5003]):
            code, r = ask("POST", "/v1/matches", {"port": port, "version": "baddata", "sealed": 2}, self.a["key"])
            self.assertEqual(code, 400, (port, r))
        for game in ("AC4", "x", 1, {"a": 1}, ["ac4"]):
            self.assertEqual(ask("POST", "/v1/matches", {"port": 5003, "game": game, "sealed": 2}, self.a["key"])[0], 400, game)
        mid = self.listed(name="\"}{\\\x00\n<b>\ud800" + "n" * 900, rules={"a": [1]}, version="baddata", max_players=BIG, rematch="yes", players=BIG)
        for body in ({"players": BIG}, {"players": -BIG}, {"players": "x"}, {"players": 1e308}, {"open": "no"}, {"open": BIG}, {"players": 1}):
            self.assertEqual(ask("PUT", "/v1/matches/" + mid, body, self.a["key"])[0], 200, body)
        got = [x for x in ask("GET", "/v1/matches?version=baddata", None, self.b["key"])[1] if x["id"] == mid]
        self.assertEqual(len(got), 1, got)
        self.assertTrue(got[0]["max_players"] <= 8 and got[0]["players"] == 1 and len(got[0]["name"]) <= 32 and len(got[0]["rules"]) <= 32, got)
        self.assertFalse(set(got[0]["name"] + got[0]["rules"]) & set("\"{}\\<>\x00\n\ud800"), got)

    def test_random_requests(self):
        """60 requests of random bytes and values to every address: never an error of the server's own."""
        mid = self.match("acfa", rematch=True)
        rng, wrong = random.Random(11), []
        values = (BIG, -BIG, 1e308, "x" * 900, None, True, [], {}, "\ud800", "win", 2 ** 64)
        for _ in range(60):
            path = rng.choice(("players/x", "matches", "matches/" + mid, "matches/%s/join" % mid, "matches/%s/result" % mid, "relay", "leaderboard?limit=%s" % rng.choice(("-1", "x", "9" * 40, "%ff")),
                               "pilots/%ff", "matches?game=%00", "x"))
            body = rng.randbytes(rng.randrange(300)) if rng.random() < 0.4 else json.dumps(
                {k: rng.choice(values) for k in ("name", "port", "game", "players", "open", "outcome", "kills", "deaths", "seconds", "ap", "rules", "version", "max_players", "relay", "host_ping")}).encode()
            method = rng.choice(("GET", "POST", "PUT", "POST"))
            code, r = ask(method, "/v1/" + path, key=self.a["key"], raw=body)
            if code >= 500:
                wrong.append((code, method, path, body))
        self.assertEqual(wrong, [])

    def test_damaged_datagrams(self):
        """Datagrams of a real player's token, damaged: none is answered with more than was sent, and the right ones still work after."""
        token = bytes.fromhex(ask("POST", "/v1/relay", {"sealed": 2}, self.a["key"])[1]["token"])
        at = (socket.gethostbyname(HOST), 443)
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as u:
            u.settimeout(1)

            def heard():
                got = []
                try:
                    while True:
                        got.append(u.recv(2048))
                except (TimeoutError, ConnectionError):
                    return got
            rng = random.Random(13)
            for _ in range(400):
                x = bytearray(rng.choice((HERE, CALL)) + token + rng.randbytes(rng.choice((0, 1, 42, 43, 44, 75, 76, 1200))))
                for _ in range(rng.randrange(3)):
                    x[rng.randrange(len(x))] = rng.randrange(256)
                u.sendto(x, at)
                time.sleep(0.005)
            self.assertEqual([x for x in heard() if len(x) >= 64], [])
            nonce = b"baddata!"                                     # a right HERE: a cookie comes back, and with it the address
            for _ in range(5):
                u.sendto(HERE + token + nonce + bytes(35), at)
                cookies = [x for x in heard() if x[:5] == b"ACN2\x02" and x[5:13] == nonce]
                if cookies:
                    break
            self.assertTrue(cookies, "no answer to a right datagram")
            u.sendto(HERE + token + nonce + cookies[0][13:21] + bytes(27), at)
            self.assertTrue([x for x in heard() if x[:5] == b"ACN2\x03"], "the player's address is not taken")

    # -- last (the tests run by name) --
    def test_zz_the_leaderboard_is_clean(self):
        """After all of it: the others' rows as before, and this test's own pilots within what a match can be."""
        for game in ("ac4", "acfa"):
            rows = board(game)
            self.assertEqual(others(rows), self.before[game], game)
            for r in rows:
                n = r["battles"]
                self.assertTrue(all(type(v) is int and v >= 0 for k, v in r.items() if k not in ("name", "board")), r)
                if not r["name"].startswith("BadData"):            # (older rows may be from before the limits)
                    continue
                lives, ap = (1, 53660) if game == "ac4" else (99, 59178)
                self.assertTrue(r["kills"] <= lives * n and r["deaths"] <= lives * n and r["best_ap"] <= ap, r)
                self.assertEqual(n, r["wins"] + r["losses"] + r["draws"], r)

    def test_zz_the_server_still_works(self):
        self.assertEqual(ask("GET", "/v1/health"), (200, {"ok": True}))
        self.assertEqual([c for c in Server.codes if c[0] >= 500], [], "errors of the server's own")
        self.assertEqual([c[:3] for c in Server.codes if c[0] == 429], [], "turned away for too many requests: those did not test anything")


if __name__ == "__main__":
    unittest.main(verbosity=2)
