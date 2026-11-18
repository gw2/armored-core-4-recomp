# Stands in for a joining player behind a NAT: sends the game's 12-byte session search from source port 5003 to the host and waits
# for the host's announcement (361 bytes in the game's own traffic). Usage: joiner.py <host ip> [port]
import socket, sys, time

host = sys.argv[1]
port = int(sys.argv[2]) if len(sys.argv) > 2 else 5003
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(("0.0.0.0", 5003))   # the game searches from port 5003
s.settimeout(1.0)
probe = bytes.fromhex("00000000BBBBBBBBBBBBBBBB")
print(f"joiner {s.getsockname()} -> {host}:{port}", flush=True)
for attempt in range(1, 8):
    s.sendto(probe, (host, port))
    try:
        data, src = s.recvfrom(2048)
    except socket.timeout:
        print(f"attempt {attempt}: no answer", flush=True)
        continue
    print(f"attempt {attempt}: ANSWER {len(data)} bytes from {src[0]}:{src[1]} : {data[:24].hex()}", flush=True)
    sys.exit(0 if len(data) > 100 else 2)
print("NO ANSWER", flush=True)
sys.exit(1)
