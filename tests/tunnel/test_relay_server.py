"""The games' connection code (relay_core, tunnel_core) with the real server/ac4_relay.py, both on this PC:
    python -I tests/tunnel/test_relay_server.py <relay_peer.exe>          (tools\\test_tunnel.bat builds it and runs this)
A host and a player find each other by a match id and talk through the server. (On 127.0.0.1 there is no direct way: the games refuse
that address. test_relay.cpp has the direct way, on simulated routers.)"""
import json, os, subprocess, sys, tempfile, threading, urllib.request
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "server"))
import ac4_server


def main():
    peer = os.path.abspath(sys.argv[1])
    with tempfile.TemporaryDirectory() as tmp:
        srv, store = ac4_server.serve(0, os.path.join(tmp, "t.db"), host="127.0.0.1", relay_port=0)
        threading.Thread(target=srv.serve_forever, daemon=True).start()

        def ask(path, body, key=None):
            q = urllib.request.Request("http://127.0.0.1:%d%s" % (srv.server_address[1], path), data=json.dumps(body).encode(), headers={"X-Key": key} if key else {})
            with urllib.request.urlopen(q) as a:
                return json.load(a)
        try:
            match = ask("/v1/matches", {"port": 5003, "relay": True, "sealed": 2}, ask("/v1/players", {"name": "Host"})["key"])
            player = ask("/v1/players", {"name": "Player"})["key"]
            token = ask("/v1/relay", {"sealed": 2}, player)["token"]
            q = urllib.request.Request("http://127.0.0.1:%d/v1/matches" % srv.server_address[1], headers={"X-Key": player})
            with urllib.request.urlopen(q) as a:
                key = [m["key"] for m in json.load(a) if m["id"] == match["id"]][0]
            run = lambda *a: subprocess.Popen([peer, str(srv.relay.port), *a], stdout=subprocess.PIPE, text=True)
            both = [run(match["relay"], match["room_key"]), run(token, match["id"], key)]
            said = [p.communicate(timeout=40)[0] for p in both]
            ok = all(p.returncode == 0 for p in both) and srv.relay.passed > 40
            print("ok    : the games' code and the server, %d datagrams passed on" % srv.relay.passed if ok else "FAILED\n" + "\n---\n".join(said))
            return not ok
        finally:
            srv.shutdown(); srv.server_close(); srv.relay.close(); store.db.close()


sys.exit(main())
