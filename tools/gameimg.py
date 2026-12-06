"""Which game's unpacked image the analysis tools read (Armored Core 4)."""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
IMG_PATH = os.path.join(ROOT, "work", "default.img")
PARTITION = os.path.join(ROOT, "ac4", "generated", "default", "codegen.partition.json")
CODE_START, CODE_END = 0x82190000, 0x82A77000


def load():
    img = open(IMG_PATH, "rb").read()
    known = sorted(int(k, 16) for k in json.load(open(PARTITION))["assignments"])
    return img, known
