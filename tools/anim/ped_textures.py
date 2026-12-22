#!/usr/bin/env python3
"""Converts the Rocketbox .tga textures for tools/anim/build_peds.gd.
Usage: ped_textures.py <Microsoft-Rocketbox/Assets/Avatars> <repo>/assets/characters/peds
Colour stays 2048 (jpg), normals 1024 (flipped to OpenGL's green), hair cards (512) keep their alpha."""
import concurrent.futures as cf, glob, os, sys
from PIL import Image

src, out = sys.argv[1], sys.argv[2]

PARTS = ("glasses", "helmet", "tools", "stetoskop", "equipment", "pistol", "hat", "opacity", "head", "body")
SMALL = PARTS[:7]

def one(f):
    who = f.split(os.sep)[-3].lower()
    base = os.path.basename(f).lower()
    if base.startswith("m156"):   # Police_Male_03 ships a second man's textures as well
        return None
    part = next((p for p in PARTS if p in base), None)
    if part is None or "wrinkle" in base:
        return None
    kind = "color" if "_color" in base else "normal"
    if part not in ("head", "body") and kind == "normal":
        return None
    im = Image.open(f)
    os.makedirs(os.path.join(out, who), exist_ok=True)
    dst = os.path.join(out, who, f"{part}_{kind}")
    if part in ("opacity", "glasses"):
        im = im.convert("RGBA"); im.thumbnail((512, 512), Image.LANCZOS); im.save(dst + ".png", optimize=True)
        return dst
    im = im.convert("RGB")
    if part in SMALL:
        im.thumbnail((512, 512), Image.LANCZOS)
    if kind == "normal":
        im.thumbnail((1024, 1024), Image.LANCZOS)
        r, g, b = im.split()
        im = Image.merge("RGB", (r, g.point(lambda v: 255 - v), b))
    im.save(dst + ".jpg", quality=80 if kind == "normal" else 86)
    return dst

files = glob.glob(os.path.join(src, "*", "*", "Textures", "*.tga"))
files = [f for f in files if "Child" not in f]
with cf.ThreadPoolExecutor(4) as ex:
    print(len([x for x in ex.map(one, files) if x]), "textures from", len(files))
