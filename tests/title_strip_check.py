"""The title strip of the ONLINE menu, in the game's own data: "Xbox Live" on the disc, "ONLINE" in the copy the game reads from cache:\\.
    python -I tests/title_strip_check.py <the disc's menu folder> <the cache's menu folder>
Compares the letters (the dark pixels) of the strip, texture 9 of match.xpr, with the game's own ONLINE strip, on texture 1. No picture of the
screen is taken. Prints one line for each check; the exit code is the number of failures."""
import os, struct, sys, tempfile

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tools"))
from drb_dump import Drb
from menu_bundle import Bundle
import xtex

X0, X1, Y0, Y1, DX, DY = 152, 336, 12, 48, 58, -60      # the strip's lettering, and how far the other strip is from it (ac4_menu_patch.cpp)


def pictures(folder):
    got = Bundle(folder, "match").get(".xpr")
    xpr = bytes(got[-1] if isinstance(got, (tuple, list)) else got)
    out = {}
    for t in xtex.textures(xpr):
        if t["i"] in (1, 9):
            size = t["w"] // 4 * (t["h"] // 4) * 16
            data = xtex.swap16(xpr[t["hdr"] + t["base"]:t["hdr"] + t["base"] + size])
            out[t["i"]] = (xtex.decode(xtex.untile_blocks(data, t["w"] // 4, t["h"] // 4, 16), t["w"], t["h"], t["fmt"]), t["w"])
    return out


def letters(picture, dx=0, dy=0):
    rgba, w = picture
    return {(x, y) for y in range(Y0, Y1) for x in range(X0, X1) if sum(rgba[((y - dy) * w + x - dx) * 4:][:3]) < 240}


def alike(a, b):
    return len(a & b) / max(1, len(a | b))


failed = 0


def check(name, ok, why):
    global failed
    failed += not ok
    print("%s  %s%s" % ("PASS" if ok else "FAIL", name, "" if ok else " : " + why))


disc, cache = pictures(sys.argv[1]), pictures(sys.argv[2])
online = letters(disc[1], DX, DY)
before, after = alike(letters(disc[9]), online), alike(letters(cache[9]), online)
check("the title strip of the menu the game reads says ONLINE", after > 0.85 and len(online) > 300, "%.2f like the game's ONLINE strip" % after)
check("the disc's says something else (Xbox Live)", before < 0.5, "%.2f like the game's ONLINE strip" % before)
a, b, w = disc[9][0], cache[9][0], disc[9][1]
other = sum(a[i:i + 4] != b[i:i + 4] for i in range(0, len(a), 4) if not (X0 <= i // 4 % w < X1 and Y0 <= i // 4 // w < Y1))
check("nothing but the letters was changed", other == 0 and disc[1][0] == cache[1][0], "%d other pixels" % other)
# The two SYSTEM LINK screens have ONLINE's titles beside their own (ac4_menu_patch.cpp, AddOnlineTitles), each cut from its strip of texture 1.
LINK = {"piece8": (0, 45, 446, 103, 0, 420, 446, 478, 1), "PlayerMatch": (0, 45, 495, 103, 0, 240, 495, 298, 1),
        "RankMatch": (0, 45, 444, 103, 0, 180, 444, 238, 1), "Trade": (0, 45, 316, 103, 0, 300, 316, 358, 1)}


def sprites(folder, dialog):
    with tempfile.TemporaryDirectory() as t:
        path = os.path.join(t, "match.drb")
        got = Bundle(folder, "match").get(".drb")
        with open(path, "wb") as f:
            f.write(bytes(got[-1] if isinstance(got, (tuple, list)) else got))
        d = Drb(path)
        for _, words in d.dialogs():
            if d.s(words[0]) == dialog:
                shapes = [(d.s(o[0]), *d.shape(o[1])) for _, _, o in d.objects(words)]
                return {name: struct.unpack(">9h", d.raw("SHPR", at, 18)) for name, kind, at in shapes if kind == "Sprite" and name in LINK}
    return {}


for dialog in ("SystemLinkMatch", "SessionSystemLink"):
    got = sprites(sys.argv[2], dialog)
    check("%s has the titles SYSTEM LINK, PLAYER MATCH, RANKED MATCH and TRADE" % dialog, got == LINK, str(got))
check("PLAYER MATCH is the one of the game's own screen", sprites(sys.argv[1], "OnlineMatch").get("PlayerMatch") == LINK["PlayerMatch"], "another place")
sys.exit(failed)
