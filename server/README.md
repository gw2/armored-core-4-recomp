# The matchmaking and ranking server

It keeps the list of open matches and the ranking for the Armored Core 4 port and the Armored Core: For Answer port. One server does
for both games. It introduces players to each other and nothing more: the game itself goes straight from player to player.

It is one Python file that needs nothing but Python 3.10 or later (`ac4_server.py`), or Docker.

## On a local network

    docker compose up -d --build

or, without Docker:

    python -I ac4_server.py --port 8080 --db leaderboard.db

`http://<this PC>:8080/v1/health` then answers `{"ok": true}`. In the game: ONLINE, CONNECT BY: MATCHMAKING, SERVER
`192.168.1.20:8080` (the address of the server's PC). An IP address is asked over HTTP.

Do not open this one to the internet: over HTTP anybody on the way can read the players' keys, and play under their names.

## On the internet

You need a machine that is reachable from the internet, with Docker, and a name that points to it.

1. Make an A record for the name (`play.example.com`) with the machine's IPv4 address. Leave out an AAAA record: the game connects
   over IPv4, and a match listed over IPv6 is refused.
2. Let TCP ports 80 and 443 through to the machine.
3. Copy `.env.example` to `.env`, put the name in it, and start it from this folder:

       docker compose -f docker-compose.https.yml up -d --build

   Where something else has ports 80 and 443 (a NAS's own web page, say), `.env` can move them on the machine; the router has to pass
   its 80 and 443 on to the new ones.
4. `https://play.example.com/v1/health` answers `{"ok": true}` after a minute or so. Caddy, the web server in front, gets the
   certificate from Let's Encrypt and renews it. `docker compose -f docker-compose.https.yml logs caddy` says what is wrong if not.

In the game the players type `play.example.com`. A name is asked over HTTPS. Players on the server's own network can use
`<the machine's address>:8080` instead; do not let that port through the router.

`python -I check_server.py https://play.example.com` signs up two test pilots (CheckHost and CheckJoin), plays through a match for each
game and says what is wrong. The two stay in the ranking.

With a web server of your own in front instead of Caddy: start the server with `--trust-proxy` (or `AC4_TRUST_PROXY=1`), see to it
that the proxy writes the player's address as the last entry of `X-Forwarded-For`, and that nothing but the proxy reaches the
server's port. Otherwise players can list matches at addresses that are not theirs.

## What the players need besides

The host of a match forwards one UDP port (5003, or the one in the form) to their own PC. The server does not help with that.

## Limits

For each address (a /64 counts as one in IPv6): 240 requests a minute, 16 connections, 3 listed matches, 20 new players an hour. In
all: 256 connections, 2000 listings, 500 new players an hour. A connection may be silent for 10 seconds and last 30. The numbers are at the top of
`ac4_server.py`.

A result counts when the players' reports agree, and not when a report says more than its match allows. Two players who agree to
make up matches can still do so: the ranking is for friends, not for prizes.

## The data

Everything is in one SQLite file, in the Docker volume `ac4-data` (`/data/leaderboard.db`). It holds the players' names, their
results, and a hash of each one's key. Addresses are kept in memory only, for as long as a match is listed or a limit counts.

A copy while the server runs:

    docker compose exec ac4-server python -c "import sqlite3; sqlite3.connect('/data/leaderboard.db').backup(sqlite3.connect('/data/backup.db'))"
    docker compose cp ac4-server:/data/backup.db .

Make one before updating. A database from before the server knew two games is brought up to date at the first start, and an older
server does not see the results counted after that.

## Updating

Copy the new files over the old ones and start it again with the same command (`up -d --build`). Listings are forgotten:
For Answer lists its rooms again by itself, an Armored Core 4 host makes the match again. The ranking stays. Versions of the ports before 0.5.23 (For Answer) do not send the player's
key with the match list, and get no list from this server.

## Tests

    python -I test_server.py

starts the server on a free port and tries what players do, and what strangers might.

The requests and answers are described at the top of `ac4_server.py`.
