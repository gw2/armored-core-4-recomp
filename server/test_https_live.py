"""The three certificate options run for real on this PC: python -I server/test_https_live.py <tools folder> [<https_client.exe>]

The folder has Caddy (caddy), and Pebble with its DNS helper (pebble, pebble-challtestsrv): Pebble is Let's Encrypt's own test authority
and checks the server over the tls-alpn-01 challenge as the real one does. Each test starts the matchmaking server, https_keeper.py and
Caddy, and plays a match through HTTPS with check_server.py. https_client.exe (tools\\test_https.bat) is the games' own client.
Not covered: the real DuckDNS and Let's Encrypt, the router, and Docker.
"""
import http.server, json, os, shutil, socket, ssl, subprocess, sys, tempfile, threading, time, unittest, urllib.request
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import ac4_server, https_keeper as hk

TOOLS = os.path.abspath(sys.argv.pop(1)) if len(sys.argv) > 1 else ""
CLIENT = os.path.abspath(sys.argv.pop(1)) if len(sys.argv) > 1 and sys.argv[1].endswith(".exe") else ""
TOKEN = "01234567-89ab-cdef-0123-456789abcdef"


def free_port():
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


def until(what, seconds=40, every=0.3):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        try:
            got = what()
            if got:
                return got
        except (OSError, ssl.SSLError):
            pass
        time.sleep(every)
    raise AssertionError("waited %d seconds for %s" % (seconds, getattr(what, "__name__", "it")))


class Live(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(ignore_cleanup_errors=True)
        self.dir = self.tmp.name
        self.programs, self.logs = [], []
        self.srv, self.store = ac4_server.serve(0, os.path.join(self.dir, "t.db"), trust_proxy=True, host="127.0.0.1")
        threading.Thread(target=self.srv.serve_forever, daemon=True).start()
        self.port = free_port()
        self.said = []

    def tearDown(self):
        for p in reversed(self.programs):
            p.kill()
            p.wait()
        for f in self.logs:
            f.close()
        self.srv.shutdown(); self.srv.server_close(); self.srv.relay.close(); self.store.db.close()
        self.tmp.cleanup()

    def start(self, name, *args, **env):
        log = open(os.path.join(self.dir, name + ".log"), "wb")
        self.logs.append(log)
        self.programs.append(subprocess.Popen([shutil.which(name, path=TOOLS) or name, *args], cwd=self.dir, env=dict(os.environ, **env),
                                              stdout=log, stderr=subprocess.STDOUT))

    def log(self, name):
        with open(os.path.join(self.dir, name + ".log"), encoding="utf-8", errors="replace") as f:
            return f.read()

    def keeper(self, kind, get=hk.fetch, **more):
        env = {"AC4_HTTPS": kind, "AC4_HTTPS_DIR": self.dir, "AC4_UPSTREAM": "127.0.0.1:%d" % self.srv.server_address[1], "AC4_LISTEN_PORT": str(self.port)}
        env.update(more)
        k = hk.Keeper(hk.Settings(env), get, self.said.append)
        self.assertTrue(k.check(), self.said)
        return k

    def caddy(self):
        self.start("caddy", "run", "--watch", "--config", os.path.join(self.dir, "Caddyfile"), "--adapter", "caddyfile",
                   XDG_DATA_HOME=os.path.join(self.dir, "data"), XDG_CONFIG_HOME=os.path.join(self.dir, "config"))

    def pebble(self, seconds):
        self.make_pebble_certificate()
        dns, acme, manage = free_port(), free_port(), free_port()
        self.start("pebble-challtestsrv", "-dnsserver", "127.0.0.1:%d" % dns, "-http01", "", "-https01", "", "-tlsalpn01", "", "-doh", "",
                   "-management", "127.0.0.1:%d" % free_port(), "-defaultIPv4", "127.0.0.1", "-defaultIPv6", "")
        config = {"pebble": {"listenAddress": "127.0.0.1:%d" % acme, "managementListenAddress": "127.0.0.1:%d" % manage,
                             "certificate": "pebble.crt", "privateKey": "pebble.key", "httpPort": 1, "tlsPort": self.port,
                             "ocspResponderURL": "", "externalAccountBindingRequired": False,
                             "profiles": {"default": {"description": "90 days", "validityPeriod": 7776000},
                                          "shortlived": {"description": "short", "validityPeriod": seconds}}}}
        with open(os.path.join(self.dir, "pebble.json"), "w") as f:
            json.dump(config, f)
        self.start("pebble", "-config", "pebble.json", "-dnsserver", "127.0.0.1:%d" % dns, PEBBLE_VA_NOSLEEP="1", PEBBLE_WFE_NONCEREJECT="0")
        ctx = ssl.create_default_context(cafile=os.path.join(self.dir, "pebble.crt"))

        def authority():
            with urllib.request.urlopen("https://127.0.0.1:%d/roots/0" % manage, context=ctx, timeout=3) as r:
                return r.read()
        self.root = os.path.join(self.dir, "root.pem")
        root = until(authority)
        with open(self.root, "wb") as f:
            f.write(root)
        return {"AC4_ACME_CA": "https://127.0.0.1:%d/dir" % acme, "AC4_ACME_CA_ROOT": os.path.join(self.dir, "pebble.crt")}

    def make_pebble_certificate(self):
        subprocess.run(["openssl", "req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:prime256v1", "-nodes", "-days", "2", "-subj", "/CN=pebble",
                        "-addext", "subjectAltName=IP:127.0.0.1", "-keyout", os.path.join(self.dir, "pebble.key"), "-out", os.path.join(self.dir, "pebble.crt")],
                       check=True, capture_output=True)

    def certificate(self, name, address="127.0.0.1", root=None):
        """The certificate the server shows for `name`, checked against Pebble's authority as a game checks it against Windows'."""
        ctx = ssl.create_default_context(cafile=root or self.root)
        with socket.create_connection((address, self.port), timeout=5) as raw, ctx.wrap_socket(raw, server_hostname=name) as s:
            return s.getpeercert()

    def play(self, base, *more):
        out = subprocess.run([sys.executable, "-I", os.path.join(HERE, "check_server.py"), base, *more], capture_output=True, text=True, timeout=90)
        self.assertEqual(out.returncode, 0, out.stdout + out.stderr + self.log("caddy")[-1500:])
        return out.stdout

    def client(self, typed, *more):
        out = subprocess.run([CLIENT, os.path.join(self.dir, "trust.txt"), typed, "GET", "/v1/health", "-", "-", *more], capture_output=True, text=True, timeout=60).stdout
        return dict(line.split("=", 1) for line in out.splitlines() if "=" in line)

    def test_selfsigned(self):
        self.keeper("selfsigned")
        print_ = hk.fingerprint(os.path.join(self.dir, "selfsigned.crt"))
        self.caddy()
        until(lambda: socket.create_connection(("127.0.0.1", self.port), 2).close() or True)
        self.assertIn("seen as 127.0.0.1", self.play("https://127.0.0.1:%d" % self.port, "--fingerprint", print_))
        if CLIENT:
            where = "127.0.0.1:%d" % self.port
            self.assertEqual(self.client(where)["unknown"], print_)
            self.assertEqual(self.client(where + "#" + print_)["status"], "200")
            self.assertEqual(self.client("localhost:%d" % self.port, "accept")["status"], "200")    # (a name: sent as SNI)

    def test_duckdns(self):
        asked = []
        ca = self.pebble(600)

        class Duck(http.server.BaseHTTPRequestHandler):
            def do_GET(self):
                asked.append(self.path)
                self.send_response(200); self.end_headers(); self.wfile.write(b"OK")

            def log_message(self, *a):
                pass
        duck = http.server.HTTPServer(("127.0.0.1", 0), Duck)
        threading.Thread(target=duck.serve_forever, daemon=True).start()
        try:
            self.keeper("duckdns", AC4_DUCKDNS_NAME="mygame", AC4_DUCKDNS_TOKEN=TOKEN, AC4_DUCKDNS_URL="http://127.0.0.1:%d/update" % duck.server_address[1], **ca)
        finally:
            duck.shutdown(); duck.server_close()
        self.assertEqual(asked, ["/update?domains=mygame&token=%s&ip=" % TOKEN])
        self.caddy()
        try:
            cert = until(lambda: self.certificate("mygame.duckdns.org"))
        except AssertionError as e:
            self.fail("%s\n%s\n%s" % (e, self.log("caddy")[-3000:], self.log("pebble")[-1500:]))
        self.assertIn(("DNS", "mygame.duckdns.org"), cert["subjectAltName"])
        with self.assertRaises(ssl.SSLError):                      # (Windows and Python do not know Pebble: its certificate is refused)
            ctx = ssl.create_default_context()
            with socket.create_connection(("127.0.0.1", self.port), timeout=5) as raw:
                ctx.wrap_socket(raw, server_hostname="mygame.duckdns.org")

    def test_ip_renewed_and_changed(self):
        real, now = hk.public_ipv4, ["127.0.0.1"]
        hk.public_ipv4 = lambda text: text.strip()                 # (Pebble asks at the address itself, so it has to be one of this PC's)
        try:
            k = self.keeper("ip", lambda url: now[0], AC4_IP_URLS="x", AC4_RENEW_CHECK="2s", **self.pebble(60))
            self.caddy()
            first = until(lambda: self.certificate("127.0.0.1"))
            self.assertEqual(first["subjectAltName"], (("IP Address", "127.0.0.1"),))
            self.play("https://127.0.0.1:%d" % self.port, "--cafile", self.root)
            # renewed before it runs out, with the server answering all the time
            end, later = time.monotonic() + 75, first
            while time.monotonic() < end and later["serialNumber"] == first["serialNumber"]:
                later = self.certificate("127.0.0.1")
                time.sleep(1)
            self.assertNotEqual(later["serialNumber"], first["serialNumber"], self.log("caddy")[-2000:])
            # another address: a certificate for that one
            now[0] = "127.0.0.2"
            self.assertTrue(k.check())
            second = until(lambda: self.certificate("127.0.0.2", "127.0.0.2"))
            self.assertEqual(second["subjectAltName"], (("IP Address", "127.0.0.2"),))
            self.play("https://127.0.0.2:%d" % self.port, "--cafile", self.root)
        finally:
            hk.public_ipv4 = real


if __name__ == "__main__":
    if not TOOLS:
        sys.exit(__doc__)
    unittest.main()
