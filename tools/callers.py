"""List direct callers (b / bl) of the given function addresses.

Usage: python callers.py <addr-hex> [<addr-hex> ...]
"""
import bisect
import json
import os
import struct
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
img = open(os.path.join(ROOT, "work", "default.img"), "rb").read()
BASE = 0x82000000
known = sorted(int(k, 16) for k in json.load(
    open(os.path.join(ROOT, "ac4", "generated", "default", "codegen.partition.json")))["assignments"])
targets = {int(a, 16) for a in sys.argv[1:]}
for a in range(0x82190000, 0x82A77000, 4):
    w = struct.unpack_from(">I", img, a - BASE)[0]
    if w >> 26 != 18:
        continue
    off = w & 0x03FFFFFC
    if off & 0x02000000:
        off -= 0x04000000
    t = (a + off) & 0xFFFFFFFF
    if t in targets:
        f = known[bisect.bisect_right(known, a) - 1]
        kind = "bl" if w & 1 else "b"
        print(f"sub_{t:08X} <- {kind} at {a:08X} in sub_{f:08X}")
