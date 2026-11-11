"""A web server that never answers, for testing download timeouts.

Usage: python stall_server.py [port] [mode]
  mode "silent" (default): accept the connection, read the request, send nothing.
  mode "trickle": send valid headers, then one byte every 5 seconds forever.
Runs until killed.
"""
import socket
import sys
import threading
import time

port = int(sys.argv[1]) if len(sys.argv) > 1 else 8765
mode = sys.argv[2] if len(sys.argv) > 2 else "silent"


def handle(conn):
    try:
        conn.recv(4096)
        if mode == "trickle":
            conn.sendall(b"HTTP/1.1 200 OK\r\nContent-Type: application/octet-stream\r\n"
                         b"Content-Length: 179324\r\n\r\n")
            while True:
                conn.sendall(b"B")
                time.sleep(5)
        else:
            time.sleep(3600)
    except OSError:
        pass
    finally:
        conn.close()


srv = socket.socket()
srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
srv.bind(("127.0.0.1", port))
srv.listen(8)
print(f"stall server on 127.0.0.1:{port} mode={mode}", flush=True)
while True:
    c, _ = srv.accept()
    threading.Thread(target=handle, args=(c,), daemon=True).start()
