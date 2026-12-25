#!/usr/bin/env python3
"""For whoever runs the server: ban a pilot, take a result back, give a pilot who lost their key a new one. The server can keep running.

    docker compose exec ac4-server python -I ac4_admin.py <command>          (without Docker: python -I ac4_admin.py --db leaderboard.db <command>)

  pilots [text]              the pilots whose name has the text in it (all, without one)
  results <pilot>            the pilot's last matches, with their ids
  caught [pilot]             who was seen cheating by the other pilots' games, and by how many of them (with a pilot: match by match)
  ban <pilot>                the pilot can no longer use the server, and is off the leaderboards
  unban <pilot>              undoes that
  remove-result <match id>   takes a match back: every pilot's totals, statistics and rating are as if it had not been counted
  new-key <pilot>            gives the pilot a new key, shown once; the old one no longer works
  test-pilot <pilot> on|off  ranked matches count although the pilots are on one address, if all of them are marked like this

One pilot's word that another cheated proves little: their own game may be the changed one. Several pilots who say the same do.

A pilot is named by the name (put it in quotes if it has a space) or by the id that `pilots` shows.
"""
import argparse, hashlib, json, os, secrets, sqlite3, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))   # (python -I leaves it out)
from ac4_server import COLUMN, name_key


class Problem(Exception):
    pass


class Admin:
    def __init__(self, path):
        if not os.path.isfile(path):
            raise Problem("there is no database at " + path)
        self.db = sqlite3.connect(path, timeout=15, isolation_level=None)
        if self.db.execute("PRAGMA user_version").fetchone()[0] < 2:
            raise Problem("this database is older than this tool: start the server once, it brings it up to date")

    def pilot(self, who):
        row = self.db.execute("SELECT id,name FROM players WHERE id=? OR name_key=? ORDER BY id=? DESC", (who, name_key(who), who)).fetchone()
        if not row:
            raise Problem("no pilot '%s'" % who)
        return row

    def pilots(self, text=""):
        return [dict(id=i, name=n, created=c, banned=bool(b), test=bool(t)) for i, n, k, c, b, t in
                self.db.execute("SELECT id,name,name_key,created,banned,test FROM players ORDER BY created") if name_key(text) in (k or "")]

    def results(self, who, most=20):
        return [dict(zip(("id", "at", "game", "opponent", "outcome", "seconds", "ap", "board", "change"), r)) for r in self.db.execute(
            "SELECT match_id,at,game,opponent,outcome,seconds,ap,board,change FROM history WHERE player_id=? ORDER BY at DESC, rowid DESC LIMIT ?",
            (self.pilot(who)[0], most))]

    def caught(self, who=None):
        """Of everybody who was seen cheating, who most pilots say it of first: {id, name, banned, matches, seen_by (how many), cheats, last}.
        Of one pilot, each time: {match, at, game, cheat, seen_by (the name)}."""
        if who:
            return [dict(match=m, at=t, game=g, cheat=c, seen_by=n) for m, t, g, c, n in self.db.execute(
                "SELECT match_id,at,caught.game,cheat,name FROM caught LEFT JOIN players ON players.id=seen_by WHERE player_id=? ORDER BY at DESC, cheat", (self.pilot(who)[0],))]
        return [dict(id=i, name=n or "(not known who)", banned=bool(b), matches=m, seen_by=s, cheats=sorted(c.split(",")), last=t) for i, n, b, m, s, c, t in self.db.execute(
            "SELECT player_id,name,banned,COUNT(DISTINCT match_id),COUNT(DISTINCT seen_by) s,GROUP_CONCAT(DISTINCT cheat),MAX(at) t FROM caught "
            "LEFT JOIN players ON players.id=player_id GROUP BY player_id ORDER BY s DESC, t DESC")]

    def ban(self, who, banned=True):
        pid, name = self.pilot(who)
        self.db.execute("UPDATE players SET banned=? WHERE id=?", (time.time() if banned else 0, pid))
        return name

    def test_pilot(self, who, on):
        pid, name = self.pilot(who)
        self.db.execute("UPDATE players SET test=? WHERE id=?", (int(on), pid))
        return name

    def new_key(self, who):
        pid, name = self.pilot(who)
        key = secrets.token_urlsafe(24)
        self.db.execute("UPDATE players SET key_hash=? WHERE id=?", (hashlib.sha256(key.encode()).hexdigest(), pid))
        return name, key

    def remove_result(self, mid):
        """The names of the match's pilots, and whether what it did to their ratings was known (it is since results can be taken back)."""
        self.db.execute("BEGIN IMMEDIATE")
        try:
            rows = self.db.execute("SELECT player_id,outcome,kills,deaths,seconds,ap,game,board,change,shots,flown FROM history WHERE match_id=?", (mid,)).fetchall()
            if not rows:
                raise Problem("no counted match '%s'" % mid)
            self.db.execute("DELETE FROM history WHERE match_id=?", (mid,))     # (its row in `counted` stays: it is not counted again)
            for pid, outcome, kills, deaths, seconds, ap, game, board, change, shots, flown in rows:
                less = "{0}={0}-1, kills=kills-?, deaths=deaths-?, seconds=seconds-?".format(COLUMN[outcome])
                self.db.execute("UPDATE scores SET " + less + " WHERE player_id=? AND game=?", (kills, deaths, seconds, pid, game))
                self._best("scores", ap, "player_id=? AND game=?", (pid, game))
                if board:
                    self.db.execute("UPDATE ranked SET rating=rating-?, " + less + " WHERE player_id=? AND game=? AND board=?",
                                    (change, kills, deaths, seconds, pid, game, board))
                    self._best("ranked", ap, "player_id=? AND game=? AND board=?", (pid, game, board))
                if shots is None:                                              # (from before: what it added to the statistics is not known)
                    continue
                won = int(outcome == "win" and ap > 0)
                self.db.execute("UPDATE statistics SET shots=shots-?, ap_on_wins=ap_on_wins-?, wins_with_ap=wins_with_ap-? WHERE player_id=? AND game=?",
                                (shots, ap * won, won, pid, game))
                used = json.loads(flown)
                for kind, names in (("part", used["parts"]), ("schematic", [used["schematic"]] if used["schematic"] else [])):
                    for name in names:
                        self.db.execute("UPDATE used SET count=count-1 WHERE player_id=? AND game=? AND kind=? AND name=?", (pid, game, kind, name))
            self.db.execute("DELETE FROM used WHERE count<1")
            names = [self.db.execute("SELECT name FROM players WHERE id=?", (r[0],)).fetchone()[0] for r in rows]
            self.db.execute("COMMIT")
        except BaseException:
            self.db.execute("ROLLBACK")
            raise
        return names, all(r[8] is not None for r in rows)

    def _best(self, table, ap, where, which):
        """The most AP a pilot had left, if it was the removed match's: that of the matches that are left."""
        self.db.execute("UPDATE %s SET best_ap=(SELECT COALESCE(MAX(ap),0) FROM history WHERE %s) WHERE %s AND best_ap=?" % (table, where, where),
                        which + which + (ap,))


def when(t):
    return time.strftime("%Y-%m-%d %H:%M", time.gmtime(t)) + " UTC"


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--db", default=os.environ.get("AC4_DB", "leaderboard.db"))
    sub = ap.add_subparsers(dest="command", required=True, metavar="command")
    sub.add_parser("pilots").add_argument("text", nargs="?", default="")
    for c in ("results", "ban", "unban", "new-key"):
        sub.add_parser(c).add_argument("pilot")
    sub.add_parser("caught").add_argument("pilot", nargs="?")
    sub.add_parser("remove-result").add_argument("match")
    t = sub.add_parser("test-pilot")
    t.add_argument("pilot")
    t.add_argument("to", choices=("on", "off"))
    a = ap.parse_args(argv)
    try:
        admin = Admin(a.db)
        if a.command == "pilots":
            for p in admin.pilots(a.text):
                print("%s  %-24s  since %s%s%s" % (p["id"], p["name"], when(p["created"]), "  BANNED" if p["banned"] else "", "  test pilot" if p["test"] else ""))
        elif a.command == "results":
            for r in admin.results(a.pilot):
                rated = "%s, rating %+d" % (r["board"], r["change"]) if r["board"] else "not rated" if r["change"] is not None else "from before results could be taken back"
                print("%-16s  %s  %-4s  %-4s  against %s, %d s, %d AP left, %s" % (r["id"], when(r["at"]), r["game"], r["outcome"], r["opponent"], r["seconds"], r["ap"], rated))
        elif a.command == "caught" and a.pilot:
            for c in admin.caught(a.pilot):
                print("%-16s  %s  %-4s  %-8s  seen by %s" % (c["match"], when(c["at"]), c["game"], c["cheat"], c["seen_by"]))
        elif a.command == "caught":
            for c in admin.caught():
                print("%-12s  %-24s  in %d matches, seen by %d pilots: %s, last %s%s" % (c["id"], c["name"], c["matches"], c["seen_by"], ", ".join(c["cheats"]), when(c["last"]),
                                                                                          "  BANNED" if c["banned"] else ""))
        elif a.command in ("ban", "unban"):
            name = admin.ban(a.pilot, a.command == "ban")
            print("%s is banned: every request is refused, and the leaderboards leave the pilot out" % name if a.command == "ban" else "%s is not banned any more" % name)
        elif a.command == "remove-result":
            names, known = admin.remove_result(a.match)
            print("%s: taken back for %s" % (a.match, ", ".join(names)))
            if not known:
                print("It is from before results could be taken back: what it did to the ratings and the statistics (shots, parts) is not known and stays.")
        elif a.command == "new-key":
            name, key = admin.new_key(a.pilot)
            print("The new key of %s (the old one no longer works):\n\nkey=%s\n\nThe player puts this line in online_key.txt, next to the game's saves, in place of the one that "
                  "starts with key=. The line above it has to name this server." % (name, key))
        else:
            print("%s is %s test pilot" % (admin.test_pilot(a.pilot, a.to == "on"), "a" if a.to == "on" else "no"))
    except (Problem, sqlite3.OperationalError) as e:
        print("Not done: %s" % e, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
