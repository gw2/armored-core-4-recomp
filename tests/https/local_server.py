"""The matchmaking server over HTTPS on this PC alone, for tests with two copies of a game (no Caddy needed):
    python -I tests/https/local_server.py <folder for its database and certificate> [--port 8443]
Prints the address to type, with the fingerprint of its self-signed certificate. --new-certificate makes another one first, to see a game
refuse it."""
import argparse, os, ssl, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "server"))
import ac4_server, https_keeper

ap = argparse.ArgumentParser()
ap.add_argument("folder")
ap.add_argument("--port", type=int, default=8443)
ap.add_argument("--new-certificate", action="store_true")
a = ap.parse_args()
os.makedirs(a.folder, exist_ok=True)
settings = https_keeper.Settings({"AC4_HTTPS": "selfsigned", "AC4_HTTPS_DIR": os.path.abspath(a.folder)})
if a.new_certificate:
    for name in ("selfsigned.crt", "selfsigned.key"):
        if os.path.exists(settings.path(name)):
            os.remove(settings.path(name))
cert, key = https_keeper.make_certificate(settings)
ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
ctx.load_cert_chain(cert, key)
srv, _ = ac4_server.serve(a.port, os.path.join(a.folder, "leaderboard.db"), host="127.0.0.1")
srv.socket = ctx.wrap_socket(srv.socket, server_side=True, do_handshake_on_connect=False)   # (the handshake is each connection's own thread's)
print("127.0.0.1:%d#%s" % (a.port, https_keeper.fingerprint(cert)), flush=True)
srv.serve_forever()
