"""The list of servers, which the games show with their ping (standard library only).

One server keeps the list (AC4_KEEP_LIST=1). Every other one tells it its address once a minute. The one with the list takes nobody's
word: it asks that address itself, over HTTPS, and lists what answers there as a server that wants to be listed, under the name it gives.
A server that stops telling is off the list after three minutes.

  AC4_DIRECTORY     the server that keeps the list (none: this server stays off it)
  AC4_SERVER_NAME   what players see (without one: the address)
  AC4_ADDRESS       the address players type, if it is not the DuckDNS name or this network's own public address
"""
import hashlib, http.client, ipaddress, json, re, socket, ssl, threading, time

DEFAULT = "acmp.duckdns.org"
TELL_EVERY = 60
LISTED_FOR = 180
MOST_SERVERS = 500
ASK_TIMEOUT = 5
HOST_RE = re.compile(r"(?=.{1,100}\Z)[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+")


def split(address):
    """(host, port) of an address as players type it, or None."""
    if not isinstance(address, str):
        return None
    host, colon, port = address.strip().lower().partition(":")
    if not HOST_RE.fullmatch(host) or (colon and not re.fullmatch(r"[1-9][0-9]{0,4}", port)):
        return None
    port = int(port) if colon else 443
    return (host, port) if port <= 65535 else None


def join(host, port):
    return host if port == 443 else "%s:%d" % (host, port)


def public_ip(host):
    """The public IPv4 address of host. What is inside a network is none of the list's business: it must not be made to ask there."""
    try:
        found = {i[4][0] for i in socket.getaddrinfo(host, None, socket.AF_INET, socket.SOCK_STREAM)}
    except (OSError, UnicodeError):
        return None
    if not found or any(not ipaddress.ip_address(f).is_global or ipaddress.ip_address(f).is_multicast for f in found):
        return None
    return sorted(found)[0]


def ask(host, port):
    """(what the server at this address says about itself, its certificate's fingerprint if no authority knows it), or None."""
    ip = public_ip(host)
    if not ip:
        return None
    for known in (True, False):
        context = ssl.create_default_context()
        if not known:
            context.check_hostname, context.verify_mode = False, ssl.CERT_NONE
        try:
            with socket.create_connection((ip, port), timeout=ASK_TIMEOUT) as plain, context.wrap_socket(plain, server_hostname=host) as s:
                fingerprint = "" if known else hashlib.sha256(s.getpeercert(binary_form=True)).hexdigest()
                c = http.client.HTTPConnection(host, port, timeout=ASK_TIMEOUT)
                c.sock = s
                c.request("GET", "/v1/about", headers={"Connection": "close"})
                r = c.getresponse()
                about = json.loads(r.read(2000)) if r.status == 200 else None
                return (about, fingerprint) if isinstance(about, dict) else None
        except ssl.SSLCertVerificationError:
            continue
        except (OSError, ValueError, RecursionError, http.client.HTTPException):
            return None
    return None


class Directory:
    def __init__(self, own=None, ask=ask):
        self.own, self.ask = own, ask          # own: (address, name) of the server that keeps the list, which need not ask itself
        self.lock = threading.Lock()
        self.asking = threading.BoundedSemaphore(8)
        self.servers = {}                      # address -> {name, fingerprint, until}

    def tell(self, address, plain):
        """A server says it is there. True if it is listed now. (plain: what makes its name harmless.)"""
        where = split(address)
        if not where:
            return False
        address = join(*where)
        with self.lock:
            self.sweep()
            if address not in self.servers and len(self.servers) >= MOST_SERVERS:
                return False
        if not self.asking.acquire(blocking=False):
            return False                       # (it tells again in a minute)
        try:
            answer = self.ask(*where)
        finally:
            self.asking.release()
        if not answer or answer[0].get("listed") is not True:
            return False
        with self.lock:
            self.servers[address] = dict(name=plain(answer[0].get("name") or "", 32).strip() or address, fingerprint=answer[1],
                                         until=time.monotonic() + LISTED_FOR)
        return True

    def sweep(self):
        now = time.monotonic()
        self.servers = {a: s for a, s in self.servers.items() if s["until"] > now}

    def listed(self):
        with self.lock:
            self.sweep()
            out = [dict(name=s["name"], address=a, fingerprint=s["fingerprint"]) for a, s in sorted(self.servers.items())
                   if not self.own or a != self.own[0]]
        return ([dict(name=self.own[1], address=self.own[0], fingerprint="")] if self.own else []) + out


class Settings:
    def __init__(self, env):
        get = lambda name: (env.get(name) or "").strip()
        self.keeps = get("AC4_KEEP_LIST") == "1"
        self.directory = get("AC4_DIRECTORY") or DEFAULT
        self.port = int(get("AC4_HTTPS_PORT") or 443)
        duck = get("AC4_DUCKDNS_NAME").removesuffix(".duckdns.org")
        if get("AC4_HTTPS") in ("duckdns", "ip"):
            self.port = 443                    # (outside it is always 443, whatever this machine's own port is: README, "The router")
        self.address = get("AC4_ADDRESS") or (duck + ".duckdns.org" if get("AC4_HTTPS") == "duckdns" and duck else "")
        self.name = get("AC4_SERVER_NAME")
        self.listed = self.keeps or bool(get("AC4_HTTPS") and self.directory.lower() != "none")

    def telling(self):
        """What to send. Without an address of its own, the list takes the one the message comes from."""
        return {"address": self.address} if self.address else {"port": self.port}


def tell_once(settings):
    where = split(settings.directory)
    if not where:
        return "AC4_DIRECTORY is not an address"
    c = http.client.HTTPSConnection(*where, timeout=15, context=ssl.create_default_context())
    try:
        c.request("POST", "/v1/servers", json.dumps(settings.telling()), {"Content-Type": "application/json"})
        r = c.getresponse()
        r.read(2000)
        return "listed" if r.status == 200 else "not listed (%d)" % r.status
    except (OSError, http.client.HTTPException):
        return "the server with the list does not answer"
    finally:
        c.close()


def keep_telling(settings):
    said = None
    while True:
        status = tell_once(settings)
        if status != said:
            print("server list at %s: %s" % (settings.directory, status), flush=True)
            said = status
        time.sleep(TELL_EVERY)
