# Matchmaking and leaderboard server

An optional server for ONLINE play. It lists matches so players can find
each other without typing addresses, and it keeps the leaderboards and
pilot pages. The game traffic itself never goes through it: once players have
found a match, the game connects them directly, as ONLINE by address does.

One server is meant to serve both ports, Armored Core 4 and
[Armored Core: For Answer](https://github.com/gw2/armored-core-for-answer-recomp),
each with its own listings and rankings.

**What has been tested (2026-12-14).** The server has run on one PC and in Docker on a home network, always over plain HTTP. The
HTTPS setup below has never been started: not with a real name, not with a certificate, not with the game. Nor has the server ever been
open to the internet. Read the HTTPS parts of this guide as a plan that still has to be proven.

It is a single Python file (`ac4_server.py`, standard library only) that
stores its data in one SQLite file.

## Running it with Docker, with HTTPS (for the internet): not tested yet

`docker-compose.https.yml` is meant to run the server behind [Caddy](https://caddyserver.com/),
which should get a certificate from [Let's Encrypt](https://letsencrypt.org/) and
renew it on its own. Players' keys and results would then travel encrypted, and the
game would check that it is talking to your server.

What it needs:

- **A domain name** that points at your public IPv4 address (an A record; no
  AAAA record: the game connects over IPv4, and a match listed over IPv6 is
  refused). A free dynamic DNS
  name works (DuckDNS, No-IP and the like; most routers and NAS systems can
  keep one up to date when your address changes). Let's Encrypt does not
  certify a bare IP address in this setup, nor a name only your own network
  knows.
- **Ports 80 and 443 on your router** forwarded to this machine, both TCP.
  Let's Encrypt checks the name through them, players connect on 443, and
  plain `http://` on 80 is sent on to `https://`.

Then, in this folder:

1. Copy `.env.example` to `.env` and set `AC4_DOMAIN` to your name.
2. `docker compose -f docker-compose.https.yml up -d --build`

The first start takes a few seconds longer while the certificate is issued;
`docker compose -f docker-compose.https.yml logs caddy` shows it. Check it with
`https://<your name>/v1/health` in a browser. Certificates are kept in the
`caddy-data` volume and renewed long before they expire, with nothing to do.

If something else on the machine already uses ports 80 and 443 (a NAS's own
web page often does), set `AC4_HTTP_PORT` and `AC4_HTTPS_PORT` in `.env` to free
ports, and forward the router's ports 80 and 443 to those. The outside ports
must stay 80 and 443: those are the ones Let's Encrypt and players use.

Players on your own network can use `http://<this machine's local address>:8080`
(`AC4_LAN_PORT`), which skips the certificate and works even where the router
cannot reach its own public address from inside. Do not forward that port on
your router: it is not encrypted.

The server itself is not reachable from outside the containers: everything
goes through Caddy, which tells it each player's address
(`AC4_TRUST_PROXY=1`).

## Running it with Docker on a local network only

With no domain name, for players on the same network or on a virtual LAN
(ZeroTier, Tailscale, Radmin VPN):

```
docker compose up -d --build
```

That serves plain HTTP on port 8080, with the database in the same `ac4-data`
volume. Check it with <http://localhost:8080/v1/health>. Do not forward this
port for players on the internet: use the HTTPS setup above for that.

## Running it with Python

Python 3.10 or later (the Docker image uses 3.13), nothing to install:

```
python ac4_server.py --port 8080 --db leaderboard.db
```

For HTTPS without Docker, Caddy can run in front of it and should get and renew the
certificate the same way (ports 80 and 443 as above; not tested either):

```
python ac4_server.py --port 8080 --db leaderboard.db --trust-proxy
caddy reverse-proxy --from your.domain.example --to localhost:8080
```

With `--trust-proxy`, nothing but the proxy may reach port 8080: start the
server with its port closed to the network (a firewall rule, or a machine
where only Caddy's ports are forwarded).

## Settings

| Command line | Environment (Docker) | Default | What it does |
|---|---|---|---|
| `--port` | `AC4_PORT` | `8080` | The TCP port it listens on |
| `--db` | `AC4_DB` | `leaderboard.db` (Docker: `/data/leaderboard.db`) | The database file |
| `--trust-proxy` | `AC4_TRUST_PROXY=1` | off (on in `docker-compose.https.yml`) | Take each player's address from the last entry of `X-Forwarded-For`, the one the proxy adds. Only behind your own reverse proxy, with the server's port reachable by nothing else |

`.env` for `docker-compose.https.yml`:

| Setting | Default | What it does |
|---|---|---|
| `AC4_DOMAIN` | (none: required) | The server's domain name, for its certificate |
| `AC4_HTTP_PORT` | `80` | This machine's port for plain HTTP (certificate checks, sent on to HTTPS) |
| `AC4_HTTPS_PORT` | `443` | This machine's port for HTTPS |
| `AC4_LAN_PORT` | `8080` | Plain HTTP for your own network |

## Making it reachable

- The server tells joining players the host's address as the server sees it,
  so a server on your own local network sees your local players by their local
  addresses. That is right for them, but players on the internet need the
  server to see the host's public address: run it somewhere they all reach
  over the internet, or all play over the same virtual LAN.
- The host of a match still has to let its game's UDP port (the PORT, 5003 by
  default) through its own router, as for ONLINE by address (see [PLAYING.md](../PLAYING.md)). Game
  traffic between players does not go through the server and is not part of
  its HTTPS.

## Limits and what players can see

The server protects itself and its players with a few fixed limits:

- A connection that stays silent for 10 seconds, or lasts longer than 30, is
  closed, and the server keeps at most 256 connections, 16 from one address
  (behind your own proxy there is no limit for each address).
- One address may make 240 requests a minute.
- Requests with a missing, wrong or too large body length are refused.
- One address may register 20 pilots an hour and keep 3 listings; the whole
  server takes 500 registrations an hour and 2000 listings. An IPv6 user
  counts as one address for their whole /64 network.
- The match list, which holds each host's IP address and port, is only shown
  to registered players. A search has to reach every
  listed host, so hosts' addresses cannot be held back further: hosting a
  listed room shows your IP address to players who look for one. Players who
  join a room see the host's address, never each other's (For Answer).
- A result is refused if it claims a longer battle than the time since the
  match was listed, more than 99 kills or deaths, or more than 99999 AP, and a
  round whose pilots report more kills than deaths between them is not
  counted.
- A result counts when the players' reports agree. Two players who agree to
  make up matches can still do so: the ranking is for friends, not for prizes.

The numbers are at the top of `ac4_server.py`.

## Pointing the game at it

In MULTIPLAYER, ONLINE, choose the matchmaking server and type its address:

- `your.domain.example` for the HTTPS setup (not tested yet). An address typed without
  `http://` or `https://` gets `https://`.
- `192.168.1.20:8080` (an IP address and port) for a server on your own
  network, or one run with the plain `docker-compose.yml`. IP addresses and local
  names (no dot, or ending in `.local`, `.lan`, `.home`, `.home.arpa` or
  `.internal`) get `http://`.
- Type `http://` or `https://` yourself to choose.

The game is written to check an HTTPS server's certificate with Windows' list of
trusted authorities, and to say what is wrong when it is not valid (expired, for
another name, or not from a trusted authority). So far only a small test
program with this code has tried that, with public websites. The game has never been
tried with this server over HTTPS. It does not follow redirects, so its
key only ever goes to the address that was typed; an `http://` address of an
HTTPS server says which address to use instead. The game remembers the
address; `ac4_online_server` in `ac4.toml` (`acfa_online_server` in
`acfa.toml`) sets the one the form starts with.

Each game keeps its key for one server address. Changing the address, even
from `http://` to `https://` for the same server, signs the player up again
as a new pilot with the same name.

## Backups and upgrades

Everything that lasts is in the database file: pilots, their keys, totals and
match history. Match listings are only kept in memory and vanish on a restart,
which is harmless.

- A copy can be made while the server runs (with `-f docker-compose.https.yml`
  after `compose` for the HTTPS setup):

  ```
  docker compose exec ac4-server python -c "import sqlite3; sqlite3.connect('/data/leaderboard.db').backup(sqlite3.connect('/data/backup.db'))"
  docker compose cp ac4-server:/data/backup.db .
  ```
- To upgrade, copy the new files over the old ones and start it again with the
  same command. For Answer lists its rooms again by itself; an Armored Core 4
  host makes the match again.
- Moving a server from plain HTTP to the HTTPS setup (never tried): back up, run
  `docker compose down`, create `.env` as above, and start it with
  `docker-compose.https.yml` in the same folder. The `ac4-data` volume,
  and with it every pilot and ranking, stays. Remove any router forward of port
  8080, and tell players the new address. (A game that knew the old address
  signs up again at the new one, as a new pilot: see above.)
- Back up before upgrading to a newer server. The server that serves both
  games upgrades an older database the first time it starts (its totals and
  history become Armored Core 4's), and an older server would not see results
  counted after that.
- For Answer before 0.5.23 does not send the player's key with the match list,
  and gets no list from this server.

## Tests

```
python -I test_server.py
```

These tests use plain HTTP only. To check a running server end to end, through the
address players use (it can use HTTPS, but no such run is on record, and it checks
certificates with Python, not with the code the game uses):

```
python -I check_server.py https://your.domain.example
```

It signs up two test pilots, CheckHost and CheckJoin, and plays a match for
each game, so they stay in that server's rankings.
