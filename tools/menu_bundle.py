"""Read and rebuild an Armored Core 4 split menu bundle (name.000/.001/.002...).

Each part is a one-entry BND3 archive (zlib). Part .000 holds an index:
  u32 count, u32 16, u32 16 (block size), u32 0x800000 (part size limit),
  padding to 0x50, then per file 0x50 bytes: name[0x40], u32 part number,
  u32 offset in blocks, u32 size in blocks, u32 size in bytes.
The other parts hold the files' bytes, block-aligned, uncompressed.

usage:
  menu_bundle.py list <dir> <name>
  menu_bundle.py extract <dir> <name> <out-dir>
"""
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bnd3 import Bnd3  # noqa: E402

BLOCK = 16


class Bundle:
    def __init__(self, folder, name):
        self.name = name
        self.bnds = {}
        index_bnd = Bnd3(open(os.path.join(folder, f"{name}.000"), "rb").read())
        self.bnds[0] = index_bnd
        idx = index_bnd.entries[0].data
        self.index_header = bytes(idx[:0x50])
        (count,) = struct.unpack_from(">I", idx, 0)
        self.files = []  # [name, part, data]
        parts = {}
        for i in range(count):
            o = 0x50 + i * 0x50
            fname = idx[o:o + 0x40].split(b"\0")[0].decode("shift-jis")
            part, off, _blocks, size = struct.unpack_from(">4I", idx, o + 0x40)
            if part not in parts:
                self.bnds[part] = Bnd3(open(os.path.join(folder, f"{name}.{part:03d}"), "rb").read())
                parts[part] = self.bnds[part].entries[0].data
            self.files.append([fname, part, bytes(parts[part][off * BLOCK:off * BLOCK + size])])

    def get(self, suffix):
        for f in self.files:
            if f[0].lower().endswith(suffix):
                return f
        raise KeyError(suffix)

    def write(self, folder):
        os.makedirs(folder, exist_ok=True)
        idx = bytearray(self.index_header)
        payload = {}
        for fname, part, data in self.files:
            buf = payload.setdefault(part, bytearray())
            off = len(buf) // BLOCK
            buf += data + b"\0" * (-len(data) % BLOCK)
            idx += fname.encode("shift-jis").ljust(0x40, b"\0")
            idx += struct.pack(">4I", part, off, (len(data) + BLOCK - 1) // BLOCK, len(data))
        self.bnds[0].entries[0].data = bytes(idx)
        for part, buf in payload.items():
            self.bnds[part].entries[0].data = bytes(buf)
        for part, bnd in self.bnds.items():
            open(os.path.join(folder, f"{self.name}.{part:03d}"), "wb").write(bnd.build())


def main():
    cmd, folder, name = sys.argv[1:4]
    b = Bundle(folder, name)
    if cmd == "list":
        for fname, part, data in b.files:
            print(f"part {part}  {len(data):9}  {fname}")
    elif cmd == "extract":
        out = sys.argv[4]
        os.makedirs(out, exist_ok=True)
        for fname, part, data in b.files:
            dest = os.path.join(out, os.path.basename(fname.replace("\\", "/")))
            open(dest, "wb").write(data)
            print(dest, len(data))


if __name__ == "__main__":
    main()
