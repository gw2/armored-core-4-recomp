"""The guide's way to run a server without Docker (README.md, "Running it without Docker"), done as it says, on this PC:
  python -I server/test_guide.py        (tools\\run_tests.ps1 -ServerGuide runs it, and the way with Docker)

The three commands are read from the guide and run as they stand there, each a program of its own, with the settings it names; only the port
numbers are free ones of this PC, and the database is in an empty folder. The self-signed kind: it needs no sign-up and no router. The server
stays off the list of servers. Needs Caddy (on the PATH, or in https_tools\\bin beside the repositories) and openssl."""
import os, re, shlex, shutil, socket, subprocess, sys, tempfile, time, unittest

HERE = os.path.dirname(os.path.abspath(__file__))
CADDY = shutil.which("caddy") or os.path.join(HERE, "..", "..", "https_tools", "bin", "caddy.exe")
PRINT = re.compile(r"(?:[0-9A-F]{4} ){15}[0-9A-F]{4}")


def free_port(kind=socket.SOCK_STREAM):
    with socket.socket(socket.AF_INET, kind) as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


class Guide(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(ignore_cleanup_errors=True)
        self.dir, self.running, self.logs = self.tmp.name, [], []
        self.addCleanup(self.tmp.cleanup)
        self.addCleanup(self.stop)
        with open(os.path.join(HERE, "README.md"), encoding="utf-8") as f:
            self.text = f.read()
        self.port, http, self.https_dir = free_port(), free_port(), os.path.join(self.dir, "https")
        os.mkdir(self.https_dir)
        for said in ("`AC4_UPSTREAM=127.0.0.1:8080`", "`AC4_LISTEN_PORT`", "`AC4_HTTPS_DIR`", "`AC4_DIRECTORY`"):
            self.assertIn(said, self.text)
        self.env = dict(os.environ, AC4_HTTPS="selfsigned", AC4_HTTPS_DIR=self.https_dir, AC4_UPSTREAM="127.0.0.1:%d" % http,
                        AC4_LISTEN_PORT=str(self.port), AC4_DIRECTORY="none", PYTHONUNBUFFERED="1",
                        XDG_DATA_HOME=os.path.join(self.dir, "data"), XDG_CONFIG_HOME=os.path.join(self.dir, "config"))
        block = re.search(r"## Running it without Docker.*?```\r?\n(.*?)```", self.text, re.S)[1].splitlines()
        self.assertEqual([line.split()[0] for line in block], ["python", "python", "caddy"])
        ports = {"--port 8080": "--port %d" % http, "--relay-port 443": "--relay-port %d" % free_port(socket.SOCK_DGRAM)}
        for a, b in ports.items():
            self.assertIn(a, block[0])
            block[0] = block[0].replace(a, b)
        self.commands = [line.replace("<AC4_HTTPS_DIR>", self.https_dir.replace("\\", "/")) for line in block]

    def stop(self):
        for p in reversed(self.running):
            p.kill()
            p.wait()
        for f in self.logs:
            f.close()
        self.running, self.logs = [], []

    def arguments(self, line):
        """The guide's line, its Python files taken from this folder (a host is in it; here the database must not end up there)."""
        words = shlex.split(line)
        if words[0] == "caddy":
            return [CADDY, *words[1:]]
        return [sys.executable, *[os.path.join(HERE, w) if w.endswith(".py") else w for w in words[1:]]]

    def start(self):
        for i, line in enumerate(self.commands):
            log = open(os.path.join(self.dir, "%d.log" % i), "wb")
            self.logs.append(log)
            self.running.append(subprocess.Popen(self.arguments(line), cwd=self.dir, env=self.env, stdout=log, stderr=subprocess.STDOUT))
            if i == 1:
                self.until(lambda: os.path.exists(os.path.join(self.https_dir, "Caddyfile")), "the settings for Caddy")
        self.until(self.answers, "Caddy to listen")
        self.assertEqual([p.poll() for p in self.running], [None] * 3, self.said())

    def answers(self):
        with socket.socket() as s:
            s.settimeout(1)
            return s.connect_ex(("127.0.0.1", self.port)) == 0

    def until(self, what, name, seconds=30):
        end = time.monotonic() + seconds
        while not what():
            self.assertLess(time.monotonic(), end, "%s: not after %d s\n%s" % (name, seconds, self.said()))
            time.sleep(0.2)

    def said(self):
        out = ""
        for i, line in enumerate(self.commands):
            path = os.path.join(self.dir, "%d.log" % i)
            if os.path.exists(path):
                with open(path, encoding="utf-8", errors="replace") as f:
                    out += "> %s\n%s\n" % (line, f.read()[-1500:])
        return out

    def run_line(self, line):
        r = subprocess.run(self.arguments(line), cwd=self.dir, env=self.env, capture_output=True, text=True, timeout=60)
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        return r.stdout

    def test_the_three_programs(self):
        self.start()
        shown = PRINT.search(self.said())
        self.assertTrue(shown, "the fingerprint is not said: " + self.said())
        self.assertEqual(self.run_line("python -I https_keeper.py fingerprint").strip(), shown[0])
        said = self.run_line('python -I check_server.py https://127.0.0.1:%d --fingerprint "%s"' % (self.port, shown[0]))
        self.assertTrue(said.rstrip().endswith("OK"), said)
        admin = "python -I ac4_admin.py --db leaderboard.db "
        self.assertIn("`%s<command>`" % admin, self.text)
        pilots = self.run_line(admin + "pilots")
        self.assertEqual(sorted(re.findall(r"Check\w+", pilots)), ["CheckHost", "CheckJoin"], pilots)
        self.assertEqual(len(pilots.strip().splitlines()), 2, "the server was not empty: " + pilots)
        # stopped and started again: the same certificate, and the pilots are still there
        self.stop()
        self.start()
        self.assertEqual(PRINT.search(self.said())[0], shown[0])
        self.assertEqual(self.run_line(admin + "pilots"), pilots)


if __name__ == "__main__":
    unittest.main()
