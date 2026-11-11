"""Research prototype: add a "QUIT TO DESKTOP" row to the System menu layout.

The game does this itself at launch now (ac4/src/ac4_menu_patch.cpp), with
more changes than this script makes. Kept for --check and for experiments.

The layout's tables run in parallel: SHAP and CTRL each hold, per dialog, the
dialog's own entry followed by one entry per object, in the same order as the
DLG and DLGO tables, and SHPR / CTPR hold the parameter blocks in that order
too. So new objects are inserted in place and every table is re-serialised,
rather than appended, and each section is padded to 16 bytes with the padding
counted in its size. `--check` proves the model by rebuilding an unmodified
file byte for byte.

usage: drb_patch.py <in.drb> <out.drb>
       drb_patch.py --check <in.drb>
"""
import struct
import sys

NEW_BUTTON_ID = 0x2400  # kAc4QuitToDesktopButtonId in ac4_hooks.h. Unused by the game; 0x232F-0x2331 and 0x2346 are taken by other buttons
LABEL = "QUIT TO DESKTOP"


class Obj:
    """A dialog or a dialog object: what it draws and how it behaves."""

    def __init__(self):
        self.name = 0          # STR offset
        self.shape_type = 0    # STR offset
        self.shape = b""       # SHPR block
        self.ctrl_type = 0     # STR offset
        self.ctrl = b""        # CTPR block
        self.rest = ()         # remaining table words, kept as they are
        self.objects = []      # dialogs only


class Layout:
    def __init__(self, raw):
        self.header = raw[:0x10]
        self.secs = []
        o = 0x10
        while o < len(raw):
            tag = raw[o:o + 4]
            size, count, pad = struct.unpack_from(">III", raw, o + 4)
            self.secs.append([tag, count, pad, bytearray(raw[o + 16:o + 16 + size])])
            if tag[::-1].strip(b"\0") == b"END":
                break
            o += 16 + ((size + 15) & ~15)
        self.sec = {s[0][::-1].strip(b"\0").decode(): s for s in self.secs}
        self.wide = self.sec["STR"][3][0] == 0  # UTF-16BE in the localised layouts
        self._parse()

    # -- strings --
    def s(self, off):
        data = self.sec["STR"][3]
        if self.wide:
            e = off
            while data[e:e + 2] != b"\0\0":
                e += 2
            return data[off:e].decode("utf-16-be", "replace")
        return data[off:data.index(b"\0", off)].decode("shift-jis", "replace")

    def add_string(self, text):
        sec = self.sec["STR"]
        off = len(sec[3])
        sec[3] += text.encode("utf-16-be") + b"\0\0" if self.wide else text.encode("ascii") + b"\0"
        sec[1] += 1
        return off

    # -- model --
    def _parse(self):
        SHAP, CTRL, SHPR, CTPR = (self.sec[k][3] for k in ("SHAP", "CTRL", "SHPR", "CTPR"))
        DLGO, DLG = self.sec["DLGO"], self.sec["DLG"]

        def lengths(index, params):
            starts = sorted({struct.unpack_from(">I", index, i + 4)[0]
                             for i in range(0, len(index), 8)}) + [len(params)]
            return {a: b - a for a, b in zip(starts, starts[1:])}

        # Sections are zero-padded to 16 bytes; look only at the counted entries.
        SHAP, CTRL = SHAP[:self.sec["SHAP"][1] * 8], CTRL[:self.sec["CTRL"][1] * 8]
        shape_len, ctrl_len = lengths(SHAP, SHPR), lengths(CTRL, CTPR)

        def fill(obj, shap_off, ctrl_off):
            obj.shape_type, p = struct.unpack_from(">II", SHAP, shap_off)
            obj.shape = bytes(SHPR[p:p + shape_len[p]])
            obj.ctrl_type, p = struct.unpack_from(">II", CTRL, ctrl_off)
            obj.ctrl = bytes(CTPR[p:p + ctrl_len[p]])

        self.dialogs = []
        for i in range(DLG[1]):
            w = struct.unpack_from(">16I", DLG[3], i * 64)
            dlg = Obj()
            dlg.name, dlg.rest = w[0], w[3:8] + w[10:]
            fill(dlg, w[1], w[2])
            for j in range(w[8]):
                o = struct.unpack_from(">8I", DLGO[3], w[9] + j * 32)
                obj = Obj()
                obj.name, obj.rest = o[0], o[3:]
                fill(obj, o[1], o[2])
                dlg.objects.append(obj)
            self.dialogs.append(dlg)

    def build(self):
        shap, ctrl, shpr, ctpr, dlgo, dlg = (bytearray() for _ in range(6))

        def emit(obj):
            s_off, c_off = len(shap), len(ctrl)
            shap.extend(struct.pack(">II", obj.shape_type, len(shpr)))
            shpr.extend(obj.shape)
            ctrl.extend(struct.pack(">II", obj.ctrl_type, len(ctpr)))
            ctpr.extend(obj.ctrl)
            return s_off, c_off

        for d in self.dialogs:
            s_off, c_off = emit(d)
            first = len(dlgo)
            for o in d.objects:
                os_, oc = emit(o)
                dlgo.extend(struct.pack(">8I", o.name, os_, oc, *o.rest))
            dlg.extend(struct.pack(">16I", d.name, s_off, c_off, *d.rest[:5], len(d.objects),
                                   first, *d.rest[5:]))

        total = sum(1 + len(d.objects) for d in self.dialogs)
        for key, data, count in (("SHAP", shap, total), ("CTRL", ctrl, total), ("SHPR", shpr, None),
                                 ("CTPR", ctpr, None), ("DLGO", dlgo, total - len(self.dialogs)),
                                 ("DLG", dlg, len(self.dialogs))):
            self.sec[key][3] = data
            if count is not None:
                self.sec[key][1] = count

        out = bytearray(self.header)
        # A section's size field is its padded size: the loader steps from one
        # section to the next by it, so it must be a multiple of 16.
        for tag, count, pad, data in self.secs:
            data = bytes(data) + b"\0" * (-len(data) % 16)
            out += tag + struct.pack(">III", len(data), count, pad) + data
        return bytes(out)


def add_quit_to_desktop_row(layout):
    dlg = next(d for d in layout.dialogs if layout.s(d.name) == "SystemSelect")
    by_name = {layout.s(o.name): o for o in dlg.objects}

    def top(name):
        return struct.unpack_from(">H", by_name[name].shape, 2)[0]

    row_dy = top("Exit") - top("Regulation")

    def shifted(params):
        x1, y1, x2, y2 = struct.unpack_from(">4H", params, 0)
        return struct.pack(">4H", x1, y1 + row_dy, x2, y2 + row_dy) + params[8:]

    # Stretch the frames around the list by one row.
    for name in ("ベース黒", "ベース黒1", "formspr1"):
        o = by_name[name]
        y2 = struct.unpack_from(">H", o.shape, 6)[0]
        o.shape = o.shape[:6] + struct.pack(">H", y2 + row_dy) + o.shape[8:]

    label = layout.add_string(LABEL)
    for src_name, new_name in (("formspr10", "formspr11"), ("Exit", "Desktop"), ("obj12", "obj40"),
                               ("piece17", "piece18")):
        src = by_name[src_name]
        new = Obj()
        new.name = layout.add_string(new_name)
        new.shape_type, new.ctrl_type, new.rest = src.shape_type, src.ctrl_type, src.rest
        new.shape, new.ctrl = shifted(src.shape), src.ctrl
        if src_name == "obj12":
            # Text: 28 common bytes, then a string offset (literal text, kind
            # byte 0) or 1 + a message id (kind byte 1). Use the literal form.
            new.shape = new.shape[:0x17] + b"\0" + new.shape[0x18:0x1C] + struct.pack(">I", label)
        if src_name == "Exit":   # button: first word is its id
            new.ctrl = struct.pack(">I", NEW_BUTTON_ID) + new.ctrl[4:]
        dlg.objects.insert(dlg.objects.index(src) + 1, new)


def main():
    if sys.argv[1] == "--check":
        raw = open(sys.argv[2], "rb").read()
        same = Layout(raw).build() == raw
        print("rebuild of the unmodified file is", "identical" if same else "DIFFERENT")
        sys.exit(0 if same else 1)
    raw = open(sys.argv[1], "rb").read()
    layout = Layout(raw)
    if layout.build() != raw:
        raise SystemExit("layout model does not reproduce the input; refusing to patch")
    layout = Layout(raw)
    add_quit_to_desktop_row(layout)
    open(sys.argv[2], "wb").write(layout.build())
    print(f"wrote {sys.argv[2]}")


if __name__ == "__main__":
    main()
