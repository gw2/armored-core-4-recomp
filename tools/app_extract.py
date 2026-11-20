"""Lists / extracts the files in bind/us/app.000 (directory) + app.001 (data): both BND3-wrapped.

Directory: header u32 count, then records of 0x50 bytes starting at 0x50: name[0x40], flag, offset/16, size/16, size.

usage: app_extract.py <game-dir> <out-dir> [prefix]     (extracts the entries whose name starts with prefix, default all)
"""
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bnd3


def main():
    game, out = sys.argv[1], sys.argv[2]
    prefix = sys.argv[3] if len(sys.argv) > 3 else ""
    d = bnd3.Bnd3(open(os.path.join(game, "bind/us/app.000"), "rb").read()).entries[0].data
    a = bnd3.Bnd3(open(os.path.join(game, "bind/us/app.001"), "rb").read()).entries[0].data
    (n,) = struct.unpack(">I", d[:4])
    for i in range(n):
        r = 0x50 + 0x50 * i
        name = d[r:r + 0x40].split(b"\0")[0].decode("latin1")
        _, off, _, size = struct.unpack(">4I", d[r + 0x40:r + 0x50])
        if not name or not name.lower().startswith(prefix.lower()):
            continue
        dest = os.path.join(out, name.replace("\\", "/"))
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        open(dest, "wb").write(a[off * 16:off * 16 + size])
        print(f"{name}\t{off * 16:#x}\t{size}")


main()
