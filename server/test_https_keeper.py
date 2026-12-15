"""Tests for https_keeper.py: python -I server/test_https_keeper.py

The settings, the addresses and what is written for Caddy. test_https_live.py runs the three options for real.
"""
import os, shutil, socket, stat, subprocess, sys, tempfile, unittest
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import https_keeper as hk
from https_keeper import Keeper, Settings, Trouble

TOKEN = "01234567-89ab-cdef-0123-456789abcdef"


class KeeperTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = self.tmp.name
        self.said = []

    def tearDown(self):
        self.tmp.cleanup()

    def settings(self, kind, **more):
        env = {"AC4_HTTPS": kind, "AC4_HTTPS_DIR": self.dir}
        if kind == "duckdns":
            env.update(AC4_DUCKDNS_NAME="mygame", AC4_DUCKDNS_TOKEN=TOKEN)
        return Settings(dict(env, **more))

    def config(self):
        with open(os.path.join(self.dir, "Caddyfile"), encoding="utf-8") as f:
            return f.read()

    def test_settings_are_checked(self):
        for env in ({}, {"AC4_HTTPS": "http"}, {"AC4_HTTPS": "duckdns"}, {"AC4_HTTPS": "duckdns", "AC4_DUCKDNS_NAME": "a b", "AC4_DUCKDNS_TOKEN": TOKEN},
                    {"AC4_HTTPS": "duckdns", "AC4_DUCKDNS_NAME": "x", "AC4_DUCKDNS_TOKEN": "a\nb"}, {"AC4_HTTPS": "ip", "AC4_PUBLIC_IP": "192.168.1.29"}):
            with self.assertRaises(Trouble, msg=env):
                Settings(env)

    def test_duckdns_names(self):
        for typed in ("mygame", "MyGame.duckdns.org", " https://mygame.duckdns.org/ "):
            self.assertEqual(hk.duck_name(typed), "mygame")
        for typed in ("", "-a", "a.b", "x{y", "a\nb"):
            with self.assertRaises(Trouble, msg=typed):
                hk.duck_name(typed)

    def test_only_public_addresses(self):
        self.assertEqual(hk.public_ipv4(" 8.8.8.8\n"), "8.8.8.8")
        for bad in ("192.168.1.29", "10.0.0.1", "100.64.0.1", "127.0.0.1", "0.0.0.0", "224.0.0.1", "::1", "8.8.8.8 {", "<html>", ""):
            self.assertEqual(hk.public_ipv4(bad), "", bad)

    def test_services_must_agree(self):
        s = self.settings("ip", AC4_IP_URLS="a b")
        self.assertEqual(hk.find_ip(s, {"a": "8.8.8.8", "b": "8.8.8.8"}.get), "8.8.8.8")
        self.assertEqual(hk.find_ip(s, {"a": "8.8.8.8", "b": "nonsense"}.get), "8.8.8.8")
        for answers in ({"a": "8.8.8.8", "b": "1.1.1.1"}, {"a": "", "b": "10.0.0.1"}):
            with self.assertRaises(Trouble):
                hk.find_ip(s, answers.get)

    def test_a_new_address_is_taken_over(self):
        now = ["8.8.8.8"]
        k = Keeper(self.settings("ip"), lambda url: now[0], self.said.append)
        self.assertTrue(k.check())
        self.assertIn("https://8.8.8.8 {", self.config()); self.assertIn("profile shortlived", self.config())
        now[0] = "1.1.1.1"
        self.assertTrue(k.check())
        self.assertIn("https://1.1.1.1 {", self.config()); self.assertNotIn("8.8.8.8", self.config())
        now[0] = "broken"                                          # (not found out: the configuration that works stays)
        self.assertFalse(k.check())
        self.assertIn("https://1.1.1.1 {", self.config())

    def test_duckdns_is_told(self):
        asked = []
        k = Keeper(self.settings("duckdns"), lambda url: asked.append(url) or "OK", self.said.append)
        self.assertTrue(k.check())
        self.assertEqual(asked, ["https://www.duckdns.org/update?domains=mygame&token=" + TOKEN + "&ip="])
        self.assertIn("https://mygame.duckdns.org {", self.config()); self.assertNotIn("shortlived", self.config())
        self.assertNotIn(TOKEN, self.config() + "".join(self.said))

    def test_duckdns_trouble_never_shows_the_token(self):
        k = Keeper(self.settings("duckdns"), lambda url: "KO", self.said.append)
        self.assertFalse(k.check()); self.assertFalse(k.check())
        self.assertEqual(len(self.said), 1)                        # (said once)
        self.assertIn("refused", self.said[0])
        s = self.settings("duckdns", AC4_DUCKDNS_URL="http://127.0.0.1:1/update")
        self.assertFalse(Keeper(s, say=self.said.append).check())
        self.assertNotIn(TOKEN, "".join(self.said))

    @unittest.skipUnless(shutil.which("openssl"), "openssl is not installed")
    def test_selfsigned_is_made_once(self):
        k = Keeper(self.settings("selfsigned"), say=self.said.append)
        self.assertTrue(k.check())
        cert = os.path.join(self.dir, "selfsigned.crt")
        first = hk.fingerprint(cert)
        self.assertRegex(first, "^[0-9A-F]{64}$"); self.assertIn(hk.grouped(first), self.said[0])
        by_openssl = subprocess.run(["openssl", "x509", "-in", cert, "-noout", "-fingerprint", "-sha256"], capture_output=True, text=True).stdout
        self.assertEqual(by_openssl.strip().split("=")[1].replace(":", ""), first)
        if os.name == "posix":
            self.assertEqual(stat.S_IMODE(os.stat(os.path.join(self.dir, "selfsigned.key")).st_mode), 0o600)
        self.assertTrue(Keeper(self.settings("selfsigned"), say=self.said.append).check())
        self.assertEqual(hk.fingerprint(cert), first)
        os.remove(cert)                                            # (never quietly a new one)
        self.assertFalse(k.check())

    def test_setup_writes_the_settings(self):
        path = os.path.join(self.dir, ".env")
        with open(path, "w") as f:
            f.write("# mine\nAC4_HTTPS=ip\nOTHER=1\n")
        answers, secrets = iter(["9", "1", "bad name", "MyGame.duckdns.org", "x", "8444"]), iter(["", TOKEN])
        hk.setup(path, lambda _: next(answers), lambda _: next(secrets), self.said.append)
        with open(path) as f:
            self.assertEqual(f.read().splitlines(), ["# mine", "AC4_HTTPS=duckdns", "OTHER=1", "AC4_DUCKDNS_NAME=mygame", "AC4_DUCKDNS_TOKEN=" + TOKEN, "AC4_HTTPS_PORT=8444"])
        self.assertNotIn(TOKEN, "".join(self.said))
        answers = iter(["3", ""])
        hk.setup(path, lambda _: next(answers), None, self.said.append)
        with open(path) as f:
            self.assertIn("AC4_HTTPS=selfsigned", f.read())

    def test_no_plain_http(self):
        for kind in hk.KINDS:
            text = hk.caddyfile(self.settings(kind), "8.8.8.8")
            self.assertNotIn("http://", text); self.assertIn("disable_redirects", text)


if __name__ == "__main__":
    unittest.main()
