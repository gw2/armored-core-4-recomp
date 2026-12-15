#!/usr/bin/env python3
"""HTTPS for ac4_server.py: the host picks one of three kinds of certificate, and this keeps it working (standard library only).

  duckdns     a free name from duckdns.org. The name follows this network's public address, and Let's Encrypt certifies the name.
  ip          no name: Let's Encrypt certifies the public IPv4 address itself, for about six days at a time. When the address
              changes, a certificate for the new one is asked for.
  selfsigned  a certificate made here, for ten years. No authority knows it: players compare its fingerprint.

Caddy does the HTTPS, and gets and renews the Let's Encrypt certificates. This writes Caddy's configuration, which Caddy must be
watching (caddy run --watch), and writes it again when something changes.

  python https_keeper.py setup [--env .env]     asks which kind, and writes the settings
  python https_keeper.py run                    keeps it working (the settings come from the environment)
  python https_keeper.py fingerprint            the self-signed certificate's fingerprint, to give to players
"""
import argparse, getpass, hashlib, ipaddress, os, re, ssl, subprocess, sys, time, urllib.error, urllib.parse, urllib.request

KINDS = ("duckdns", "ip", "selfsigned")
NAME_RE = re.compile(r"[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?")
TOKEN_RE = re.compile(r"[0-9a-fA-F-]{8,64}")
LETS_ENCRYPT = "https://acme-v02.api.letsencrypt.org/directory"
IP_SERVICES = "https://api.ipify.org https://checkip.amazonaws.com"
CERT_NAME = "ac4-server"      # (the name in the self-signed certificate: players check the fingerprint, not this)


class Trouble(Exception):
    """Something the host should read."""


class Settings:
    def __init__(self, env):
        get = lambda name, default="": (env.get(name) or default).strip()
        self.kind = get("AC4_HTTPS").lower()
        if self.kind not in KINDS:
            raise Trouble("AC4_HTTPS must be duckdns, ip or selfsigned (run the setup)")
        self.name = duck_name(get("AC4_DUCKDNS_NAME")) if self.kind == "duckdns" else ""
        self.token = get("AC4_DUCKDNS_TOKEN")
        if self.kind == "duckdns" and not TOKEN_RE.fullmatch(self.token):
            raise Trouble("AC4_DUCKDNS_TOKEN is missing or is not a DuckDNS token")
        self.fixed_ip = get("AC4_PUBLIC_IP")
        if self.fixed_ip and not public_ipv4(self.fixed_ip):
            raise Trouble("AC4_PUBLIC_IP is not a public IPv4 address")
        self.dir = get("AC4_HTTPS_DIR", "/https")                 # Caddyfile, and the self-signed certificate
        self.upstream = get("AC4_UPSTREAM", "ac4-server:8080")
        self.listen = int(get("AC4_LISTEN_PORT", "8443"))         # (where Caddy listens; the outside port must be 443 for Let's Encrypt)
        self.every = int(get("AC4_CHECK_SECONDS", "300"))
        # for the tests, which have an authority and a DuckDNS of their own:
        self.acme = get("AC4_ACME_CA", LETS_ENCRYPT)
        self.acme_root = get("AC4_ACME_CA_ROOT")
        self.renew_check = get("AC4_RENEW_CHECK")                  # (how often Caddy looks whether a certificate is due; its own: 10 minutes)
        self.duck_url = get("AC4_DUCKDNS_URL", "https://www.duckdns.org/update")
        self.ip_urls = get("AC4_IP_URLS", IP_SERVICES).split()

    def path(self, name):
        return os.path.join(self.dir, name)


def duck_name(text):
    """The DuckDNS name without its .duckdns.org."""
    name = text.strip().lower()
    name = name.removeprefix("https://").removesuffix("/").removesuffix(".duckdns.org")
    if not NAME_RE.fullmatch(name):
        raise Trouble("not a DuckDNS name: letters, digits and - (for example mygame, for mygame.duckdns.org)")
    return name


def public_ipv4(text):
    try:
        a = ipaddress.IPv4Address(text.strip())
    except ValueError:
        return ""
    return str(a) if a.is_global and not a.is_multicast else ""


def fetch(url):
    """The text at url. What goes wrong never names the url: DuckDNS's has the token in it."""
    try:
        with urllib.request.urlopen(url, timeout=15) as r:
            return r.read(4096).decode("ascii", "replace").strip()
    except urllib.error.HTTPError as e:
        raise Trouble("answered %d" % e.code) from None
    except (OSError, ValueError) as e:
        raise Trouble("no answer (%s)" % type(e).__name__) from None


def find_ip(s, get=fetch):
    """This network's public IPv4 address. Every service that answers must say the same: a wrong one would stop the server."""
    if s.fixed_ip:
        return s.fixed_ip
    said = set()
    for url in s.ip_urls:
        try:
            ip = public_ipv4(get(url))
        except Trouble:
            continue
        if ip:
            said.add(ip)
    if not said:
        raise Trouble("this network's public address could not be found out; trying again later")
    if len(said) > 1:
        raise Trouble("the services disagree about this network's public address; trying again later")
    return said.pop()


def update_duckdns(s, get=fetch):
    """Points the name at this network (DuckDNS sees the address itself)."""
    query = urllib.parse.urlencode({"domains": s.name, "token": s.token, "ip": s.fixed_ip})
    answer = get(s.duck_url + "?" + query)
    if answer.split("\n")[0].strip() != "OK":
        raise Trouble("DuckDNS refused the update: check the name and the token")


def fingerprint(cert_file):
    with open(cert_file, encoding="ascii") as f:
        return hashlib.sha256(ssl.PEM_cert_to_DER_cert(f.read())).hexdigest().upper()


def grouped(print_):
    return " ".join(print_[i:i + 4] for i in range(0, len(print_), 4))


def make_certificate(s):
    """The self-signed certificate, made once: a new one would have another fingerprint, and players' games would refuse it."""
    cert, key = s.path("selfsigned.crt"), s.path("selfsigned.key")
    if os.path.exists(cert) and os.path.exists(key):
        return cert, key
    if os.path.exists(cert) or os.path.exists(key):
        raise Trouble("half of the self-signed certificate is missing in %s: put it back, or delete the other half for a new one" % s.dir)
    new_cert, new_key = cert + ".new", key + ".new"
    old = os.umask(0o077)
    try:
        subprocess.run(["openssl", "req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:prime256v1", "-nodes", "-sha256",
                        "-days", "3650", "-subj", "/CN=" + CERT_NAME, "-addext", "subjectAltName=DNS:" + CERT_NAME,
                        "-addext", "basicConstraints=critical,CA:FALSE", "-addext", "extendedKeyUsage=serverAuth",
                        "-keyout", new_key, "-out", new_cert], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
    except FileNotFoundError:
        raise Trouble("openssl is needed to make the certificate") from None
    except subprocess.CalledProcessError as e:
        raise Trouble("openssl could not make the certificate: " + e.stderr.decode("ascii", "replace").strip()[-200:]) from None
    finally:
        os.umask(old)
    os.replace(new_key, key)
    os.replace(new_cert, cert)
    return cert, key


def caddyfile(s, ip=""):
    quote = lambda p: '"' + p.replace("\\", "/") + '"'
    site = {"duckdns": s.name + ".duckdns.org", "ip": ip, "selfsigned": CERT_NAME}[s.kind]
    if s.kind == "selfsigned":
        address = "https://"
        tls = "\ttls %s %s\n" % (quote(s.path("selfsigned.crt")), quote(s.path("selfsigned.key")))
    else:
        address = "https://" + site
        lines = ["dir " + s.acme, "disable_http_challenge"]       # (port 443 alone is enough: the tls-alpn-01 challenge)
        if s.kind == "ip":
            lines.append("profile shortlived")                    # (the only kind Let's Encrypt gives for an address)
        if s.acme_root:
            lines.append("trusted_roots " + quote(s.acme_root))
        tls = "\ttls {\n\t\tissuer acme {\n" + "".join("\t\t\t%s\n" % x for x in lines) + "\t\t}\n\t}\n"
    return ("# Written by https_keeper.py: changes made here are lost.\n"
            "{\n\tadmin off\n\tauto_https disable_redirects\n"
            "\thttps_port %d\n" % s.listen +
            ("\trenew_interval %s\n" % s.renew_check if s.renew_check else "") +
            "\tdefault_sni %s\n" % site +                         # (a client that connects to an address names no server)
            "\tservers {\n\t\tprotocols h1 h2\n\t\ttimeouts {\n\t\t\tread_header 10s\n\t\t\tread_body 10s\n\t\t\tidle 30s\n\t\t}\n\t}\n}\n\n"
            + address + " {\n" + tls +
            "\trequest_body {\n\t\tmax_size 8KB\n\t}\n"
            "\t# Caddy puts the player's address in X-Forwarded-For, and drops what the player wrote there.\n"
            "\treverse_proxy " + s.upstream + "\n}\n")


def write(path, text):
    """True if the file was not like this already."""
    try:
        with open(path, encoding="utf-8") as f:
            if f.read() == text:
                return False
    except OSError:
        pass
    with open(path + ".new", "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    os.replace(path + ".new", path)
    return True


class Keeper:
    def __init__(self, s, get=fetch, say=lambda text: print(text, flush=True)):
        self.s, self.get, self.tell, self.last = s, get, say, None

    def say(self, text):
        if text != self.last:                                     # (the same trouble every five minutes is said once)
            self.tell(text)
            self.last = text

    def check(self):
        """One round. True if all is well."""
        s = self.s
        try:
            if s.kind == "selfsigned":
                cert, _ = make_certificate(s)
                write(s.path("Caddyfile"), caddyfile(s))
                self.say("Self-signed certificate. Players type this machine's address; its fingerprint is\n  " + grouped(fingerprint(cert)))
            elif s.kind == "ip":
                ip = find_ip(s, self.get)
                write(s.path("Caddyfile"), caddyfile(s, ip))
                self.say("Players type https://%s (Let's Encrypt certifies the address)" % ip)
            else:
                write(s.path("Caddyfile"), caddyfile(s))          # (first: an unreachable DuckDNS must not stop a name that works)
                update_duckdns(s, self.get)
                self.say("Players type https://%s.duckdns.org (it points to this network)" % s.name)
            return True
        except Trouble as e:
            self.say("HTTPS: %s" % e)
            return False

    def run(self):
        while True:
            ok = self.check()
            time.sleep(self.s.every if ok else min(60, self.s.every))


def write_env(path, values):
    """Puts the values in the settings file and leaves its other lines as they are. Only its owner can read it: it has the token."""
    lines = []
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            lines = f.read().splitlines()
    for name, value in values.items():
        line = name + "=" + value
        at = [i for i, x in enumerate(lines) if x.split("=")[0].strip() == name]
        if at:
            lines[at[0]] = line
        else:
            lines.append(line)
    with open(os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    os.chmod(path, 0o600)
    if hasattr(os, "chown"):                                      # (written from a container, it would be root's)
        folder = os.stat(os.path.dirname(os.path.abspath(path)))
        os.chown(path, folder.st_uid, folder.st_gid)


def setup(path, ask=input, ask_secret=getpass.getpass, say=print):
    say("How should players' games know this server?\n"
        "  1  DuckDNS name          free name and token from duckdns.org; certificate and address look after themselves\n"
        "  2  Public IP address     no name; Let's Encrypt certifies the address, again when it changes\n"
        "  3  Self-signed           nothing to sign up for; players compare a fingerprint\n"
        "1 and 2 need the router's outside port 443 (TCP and UDP) passed on to this machine's AC4_HTTPS_PORT,\n"
        "and by using them you agree to Let's Encrypt's terms (letsencrypt.org/repository).")
    while (choice := ask("1, 2 or 3: ").strip()) not in ("1", "2", "3"):
        pass
    values = {"AC4_HTTPS": KINDS[int(choice) - 1]}
    if choice == "1":
        while True:
            try:
                values["AC4_DUCKDNS_NAME"] = duck_name(ask("DuckDNS name: "))
                break
            except Trouble as e:
                say(str(e))
        while not TOKEN_RE.fullmatch(token := ask_secret("DuckDNS token (it is not shown): ").strip()):
            say("that is not a DuckDNS token")
        values["AC4_DUCKDNS_TOKEN"] = token
    while not re.fullmatch(r"[0-9]{1,5}", port := (ask("Port on this machine (Enter: 443): ").strip() or "443")) or not 0 < int(port) < 65536:
        pass
    values["AC4_HTTPS_PORT"] = port
    write_env(path, values)
    say("Written to %s. Start the server with: docker compose up -d --build" % path)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("what", choices=("setup", "run", "fingerprint"))
    ap.add_argument("--env", default=".env", help="setup: the settings file to write")
    a = ap.parse_args()
    try:
        if a.what == "setup":
            setup(a.env)
        elif a.what == "fingerprint":
            print(grouped(fingerprint(os.path.join(os.environ.get("AC4_HTTPS_DIR") or "/https", "selfsigned.crt"))))
        else:
            Keeper(Settings(os.environ)).run()
    except (Trouble, OSError) as e:
        sys.exit(str(e))


if __name__ == "__main__":
    main()
