# Matchmaking and leaderboard server

The server ONLINE play goes through. It lists matches so players can find
each other without typing addresses, and it keeps the leaderboards and
pilot pages. It also brings the players of a match together, so that none of them has to
forward a port: only whoever runs the server does. The match then goes directly from player to player; where their routers
do not allow that, the server passes it on.

One server is meant to serve both ports, Armored Core 4 and
[Armored Core: For Answer](https://github.com/gw2/armored-core-for-answer-recomp),
each with its own listings and rankings.

**What has been tested (2026-12-14).** On the project's own NAS (Docker, behind a home router) all three kinds of certificate have
run, the first two with real certificates from Let's Encrypt, and `tests/https/hostile.py` found nothing open. Renewal and a change of address have only been seen with Let's
Encrypt's test authority on one PC. Whole matches of both games, between two copies on one PC, went through it without a forwarded
port, directly and passed on by the server. Not tried yet: players on two different internet connections.

It is written in Python (standard library only) and stores its data in one SQLite file.

Players always reach it over HTTPS: the games do not use plain HTTP. [Caddy](https://caddyserver.com/) does the
HTTPS in front of it, and `https_keeper.py` sets Caddy up and keeps the certificate right.

## Setting it up

1. In this folder: `docker compose run --rm setup`. It asks which kind of certificate the server should have and writes the
   answers to `.env`.
2. `docker compose up -d --build`
3. `docker compose logs https` says what players type.

| | DuckDNS name | Public IP address | Self-signed |
|---|---|---|---|
| Sign up for | a free name at [duckdns.org](https://www.duckdns.org) | nothing | nothing |
| Players type | `mygame.duckdns.org` | `203.0.113.7` | any address of this machine, with its port |
| First time | nothing to do | nothing to do | compare the fingerprint |
| When your address changes | the name follows by itself | a new certificate by itself; players type the new address and are new pilots there | players type the new address and are new pilots there |
| Certificate | Let's Encrypt, renewed by itself | Let's Encrypt, for about six days, renewed by itself | made here, for ten years |
| Router | outside port 443, TCP and UDP | outside port 443, TCP and UDP | any port, TCP and UDP, or none on a home network |

**The router (DuckDNS and public IP).** Pass the outside port 443, **TCP and UDP**, on to this machine, to the port chosen in the setup
(443, or another if something else on the machine has it). Outside it has to be 443: Let's Encrypt checks the server
there (TCP); over UDP the same port brings players together. No other port is needed, and port 80 can stay closed. Let's Encrypt and the games use IPv4 here; a name must not have an
AAAA record. By using these two you agree to [Let's Encrypt's terms](https://letsencrypt.org/repository/).

**Players on the same network as the server** use the same address as everybody else. That needs a router that lets its own
public address be used from inside ("hairpin NAT" or "NAT loopback"); most do. The self-signed kind works with the local address.

**Self-signed.** No authority vouches for such a certificate, so players compare its fingerprint:
`docker compose exec https python -I https_keeper.py fingerprint` shows it. Give it to your players, best over something other
than the server itself. A game that meets the server for the first time shows the fingerprint and asks; after that it accepts
this certificate and no other. Or they type it behind the address, as `address:port#fingerprint`, and are not asked. Keep the `https` volume: a new
certificate has a new fingerprint, and every player has to type that behind the address once.

The server itself is not reachable from outside the containers: everything goes through Caddy, which tells it each player's
address (`AC4_TRUST_PROXY=1`).

## The list of servers

The games show a list of servers, with the ping to each, so that players find yours without being told its address. One server keeps
that list; yours registers there by itself once a minute, and is off the list three minutes after it stops. The list only takes servers
that answer at their address over HTTPS, so yours has to be reachable from the internet. A self-signed one is listed with its fingerprint.

| In `.env` | Default | What it does |
|---|---|---|
| `AC4_SERVER_NAME` | the address | The name players see: up to 32 letters, digits, spaces and `. _ -` |
| `AC4_DIRECTORY` | `acmp.duckdns.org` | The server that keeps the list. `none`: this server stays off it, and only who knows its address finds it |
| `AC4_ADDRESS` | the DuckDNS name, or the address it registers from | The address players type, if it is another (`name` or `name:port`) |
| `AC4_KEEP_LIST` | off | `1`: this server keeps a list itself, for games and servers that are pointed at it |

`docker compose logs ac4-server` says whether it is listed.

## Running it without Docker

Python 3.10 or later, [Caddy](https://caddyserver.com/) 2.11 or later and, for a self-signed certificate, openssl. Three programs, each in a
terminal of its own, with the settings below as environment variables (`AC4_HTTPS_DIR` is a folder of your choice):

```
python -I ac4_server.py --port 8080 --relay-port 443 --db leaderboard.db --trust-proxy
python -I https_keeper.py run
caddy run --watch --config <AC4_HTTPS_DIR>/Caddyfile --adapter caddyfile
```

Set `AC4_UPSTREAM=127.0.0.1:8080` and `AC4_LISTEN_PORT` to the port Caddy should listen on. Nothing but Caddy may reach TCP port 8080: close it to
the network. The UDP port (`--relay-port`) is for the players: outside it needs the same number as the HTTPS port.

## Settings

| Command line | Environment (Docker) | Default | What it does |
|---|---|---|---|
| `--port` | `AC4_PORT` | `8080` | The TCP port it listens on |
| `--relay-port` | `AC4_RELAY_PORT` | the same as `--port` | The UDP port that brings players together |
| `--db` | `AC4_DB` | `leaderboard.db` (Docker: `/data/leaderboard.db`) | The database file |
| `--trust-proxy` | `AC4_TRUST_PROXY=1` | off (on in `docker-compose.yml`) | Take each player's address from the last entry of `X-Forwarded-For`, the one the proxy adds. Only behind your own reverse proxy, with the server's port reachable by nothing else |

`.env` (written by the setup; for `https_keeper.py` without Docker, environment variables):

| Setting | Default | What it does |
|---|---|---|
| `AC4_HTTPS` | (none: required) | `duckdns`, `ip` or `selfsigned` |
| `AC4_DUCKDNS_NAME`, `AC4_DUCKDNS_TOKEN` | (none) | The name and token from duckdns.org. Anybody with the token can point the name elsewhere: `.env` is readable by its owner only |
| `AC4_HTTPS_PORT` | `443` | This machine's port for HTTPS (Docker) |
| `AC4_PUBLIC_IP` | (found out by itself) | The public IPv4 address, if it cannot be found out |
| `AC4_HTTPS_DIR`, `AC4_UPSTREAM`, `AC4_LISTEN_PORT` | `/https`, `ac4-server:8080`, `8443` | Without Docker: the folder for Caddy's configuration and the self-signed certificate, where the server is, where Caddy listens |

## Making it reachable

- The server tells joining players the host's address as the server sees it,
  so a server on your own local network sees your local players by their local
  addresses. That is right for them, but players on the internet need the
  server to see the host's public address: run it somewhere they all reach
  over the internet, or all play over the same virtual LAN.
- Nobody who plays has to forward a port, the host of a match included. Game
  traffic goes directly between the players, or through the server where their
  routers do not allow that. It is not part of the server's HTTPS: the players'
  games encrypt it themselves, and the server cannot read it.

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
- Over UDP only who has a token gets an answer, tokens are for registered players, and an address is believed only once a cookie sent
  there has come back. Datagrams are passed on only between the two players of a match, at most 600 a second and 150 KB a second each.
  A match that is passed on costs the server's connection about what one player's game uses, in and out.
- The match list is only shown to registered players, and without the hosts' addresses. Players who search for rooms are told each
  host's address by the server, to connect directly, and the host theirs: whoever plays directly with somebody sees their IP address.
  Players who join one room never see each other's.
- Only RANKED MATCH counts for the leaderboards: one for matches of two pilots, one for larger ones. The server puts its players together
  by rating, and nobody can choose an opponent, see the match in the list or join it. Every match counts in the pilots' statistics.
- A private room is in the list, but its host's game gets a password for it from the server, made for that room alone, and only who
  types it gets in. One address may try 6 passwords a minute.
- A result is refused if it claims a longer battle than the time since the
  match was listed, more kills, deaths or AP than the game allows, or more than 100000 shots, and a
  round whose pilots report more kills than deaths between them is not
  counted.
- A name is given once. Who asks for one that is taken gets it with a number, "Heero 2"; capitals and extra spaces make no other name.
- The host's game tells the server who is in the match being played. Only those pilots can report it, each of them once, and a ranked match
  counts only if everybody the server put together is in it. (Versions of the games that do not tell yet are served as before.)
- A result counts when the players' reports agree: on who won, on the length (within 5 seconds), and on the AP each pilot had left.
- A ranked match between pilots on one address is not rated. It still counts in their statistics.
- The first 3 ranked matches against the same opponent within 24 hours change the rating in full, the 4th by half, the 5th by a quarter, and
  so on.
- The games watch each other in the match: AP above what the AC has or going up, a shield that lets no hit through (two pilots only), a speed
  no AC reaches, a game that runs too fast, a false result from the host, tuning above the limit, and blade hits from far away. A match in
  which a game saw that does not count, for anybody in it; its pilots are told why, and it is written down (`caught`, below). Nobody is banned
  by it. It does not see aiming aids, endless energy, small changes, shields in matches of more than two, or forbidden parts, and who
  changes their own game can also make it accuse others: one pilot's word proves little.
- Two players at two addresses who agree to make up matches can still do so, for fewer and fewer points: see below for taking results back.

The numbers are at the top of `ac4_server.py`.

## Looking after it

`ac4_admin.py` works on the database while the server runs: `docker compose exec ac4-server python -I ac4_admin.py <command>` (without
Docker: `python -I ac4_admin.py --db leaderboard.db <command>`).

| Command | What it does |
|---|---|
| `pilots [text]` | Lists the pilots whose name has the text in it, with their ids |
| `results <pilot>` | The pilot's last 20 matches, with their ids |
| `ban <pilot>`, `unban <pilot>` | A banned pilot is refused everything and is on no leaderboard. The player can still sign up again as a new pilot |
| `caught [pilot]` | Who was seen cheating, how, by whom and in which match. Look for the same pilot caught by several others before you ban |
| `remove-result <match id>` | Takes a match back for everybody in it: totals, statistics and rating. The ratings of later matches are not worked out again |
| `new-key <pilot>` | For a player who lost `online_key.txt`: a new key, shown once, with the line to put in that file. The old key stops working |
| `test-pilot <pilot> on`, `off` | Ranked matches in which every pilot is marked like this are rated although they come from one address: for tests on one PC |

Be sure who is asking before you give out a new key: whoever has it is that pilot.

## Pointing the game at it

The games start with acmp.duckdns.org, the server for everybody. For yours, players choose it in SERVER LIST on any form of MULTIPLAYER,
ONLINE that asks for a server, or type its address there:

- `mygame.duckdns.org`, or the server's public IP address. `https://` and port 443 need not be typed.
- `192.168.1.20:8444#<fingerprint>` for a self-signed certificate, or without the `#` part to be shown the fingerprint and asked.

The game checks the certificate before it sends anything: Windows has to trust it for this address, or it has to be the self-signed one the
player accepted. It says what is wrong when it is neither. An address with `http://` in front is refused. Redirections are not followed, so
the player's key only ever goes to the address that was typed. The game remembers the address; `ac4_online_server` in `ac4.toml`
(`acfa_online_server` in `acfa.toml`) sets the one the form starts with. Accepted servers are in `online_servers.txt` next to the saves.

Each game keeps its key for one server address. Changing the address, even
to another one of the same server, signs the player up again
as a new pilot, whose name then gets a number.

## Backups and upgrades

Everything that lasts is in the database file: pilots, their keys, totals and
match history. Match listings are only kept in memory and vanish on a restart,
which is harmless.

- A copy can be made while the server runs:

  ```
  docker compose exec ac4-server python -c "import sqlite3; sqlite3.connect('/data/leaderboard.db').backup(sqlite3.connect('/data/backup.db'))"
  docker compose cp ac4-server:/data/backup.db .
  ```
- To upgrade, copy the new files over the old ones and start it again with the
  same command. For Answer lists its rooms again by itself; an Armored Core 4
  host makes the match again.
- Moving a server from plain HTTP (before 2026-12-15): back up, copy the new files over the old ones, and set it up as above in the same folder.
  The `ac4-data` volume, and with it every pilot and ranking, stays. Remove any router forward of port 8080, and tell players the new
  address. (A game signs up again there, as a new pilot: see above.) Versions of the games that used plain HTTP for an IP address no
  longer reach it there.
- Back up before upgrading to a newer server. The server that serves both
  games upgrades an older database the first time it starts (its totals and
  history become Armored Core 4's), and an older server would not see results
  counted after that.
- The first start of the server with unique names (2026-12-23) goes through the names once: where several pilots have one, the oldest keeps it
  and the others get a number. Back up before: an older server does not know the new columns. Results counted before it can be taken back,
  but what they did to the ratings and to the shots and parts is not known and stays.
- For Answer before 0.5.23 does not send the player's key with the match list,
  and gets no list from this server.

## Tests

| What | How |
|---|---|
| The server itself (directly, without Caddy) | `python -I test_server.py` |
| Bringing players together | `python -I test_relay.py`; with the games' own code: `tools\test_tunnel.bat` |
| The three kinds of certificate: settings and what is written for Caddy | `python -I test_https_keeper.py` |
| The three kinds run for real on one PC, with Caddy and Let's Encrypt's test authority [Pebble](https://github.com/letsencrypt/pebble) | `python -I test_https_live.py <folder with both>` |
| This guide, done as it says on one PC: an empty server without Docker | `python -I test_guide.py`; with Docker, and the game connecting: `tools\run_tests.ps1 -ServerGuide` |
| A running server, through the address players use | `python -I check_server.py https://mygame.duckdns.org` (`--fingerprint` for a self-signed one) |
| Damaged and impossible data sent to a running server | `python -I test_bad_data.py mygame.duckdns.org` |

`check_server.py` signs up two test pilots, CheckHost and CheckJoin, and plays an unranked match for
each game: they stay in that server's database, on no leaderboard. The bad-data test
signs up pilots called BadData... that stay too, and prints their ids.
