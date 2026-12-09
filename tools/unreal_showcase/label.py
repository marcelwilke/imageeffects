#!/usr/bin/env python3
"""Beschriftet die CamFX-Screenshots: Render + Seitenleiste mit Effekten/Werten + 3x-Lupen."""
import json
import pathlib
import re
import sys
import textwrap

from PIL import Image, ImageDraw, ImageFont

REPO = pathlib.Path(sys.argv[1])           # Repo-Wurzel (hlsl/)
SRC = pathlib.Path(sys.argv[2])            # rohe Shots
DST = pathlib.Path(sys.argv[3])            # Ausgabe
MAN = json.load(open(sys.argv[4], encoding="utf-8"))
CROPS = json.loads(sys.argv[5]) if len(sys.argv) > 5 else [[860, 420, 1100, 555], [80, 90, 320, 225], [1500, 600, 1740, 735]]

F = "/usr/share/fonts/opentype/inter/Inter-%s.otf"
f_title = ImageFont.truetype(F % "Bold", 30)
f_h = ImageFont.truetype(F % "SemiBold", 19)
f_b = ImageFont.truetype(F % "Regular", 15)
f_bb = ImageFont.truetype(F % "SemiBold", 15)
f_s = ImageFont.truetype(F % "Regular", 13)
mono = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf", 14)

BG = (18, 20, 24)
FG = (232, 234, 238)
DIM = (140, 146, 156)
ACC = (255, 184, 64)
LOCC = {"before": (90, 170, 255), "replace": (190, 120, 255), "after": (90, 210, 150)}
LOCN = {"before": "Before Tonemapping", "replace": "Replacing the Tonemapper", "after": "After Tonemapping"}

files = {p.stem: p for p in REPO.glob("hlsl/**/*.hlsl")}


def params(stem):
    out = []
    for line in files[stem].read_text(encoding="utf-8").splitlines():
        m = re.match(r"\s*//\s*@(Param|Color)\s+(\S+)\s+(\S+)\s+(\S+)\s+(\S+)", line)
        if m:
            k, n, a, b, c = m.groups()
            out.append((n, float(a) if k == "Param" else [float(a), float(b), float(c)]))
    return out


def loc(stem):
    k = stem.split("_")[0]
    if stem.startswith("Chain") or k in ("11", "12", "13", "14", "15", "16", "21", "22", "23", "24", "25", "31"):
        return "before"
    if k in ("32", "CamFX"):
        return "replace"
    return "after"


def fmt(v):
    if isinstance(v, list):
        return "(" + ",".join("%g" % x for x in v) + ")"
    return "%g" % v


def effect_blocks(eff):
    stems = MAN["chains"].get(eff["m"], [eff["m"]])
    lines = []
    for st in stems:
        vals = []
        for n, d in params(st):
            v = eff["p"].get(n, d)
            vals.append((n, v, n in eff["p"] and eff["p"][n] != d))
        lines.append((st, vals))
    return lines


def draw_wrapped_kv(d, x, y, w, vals):
    cx = x
    lh = 19
    for n, v, ov in vals:
        tok = "%s=%s" % (n, fmt(v))
        tw = d.textlength(tok + "   ", font=mono)
        if cx + tw > x + w:
            cx = x
            y += lh
        d.text((cx, y), tok, font=mono, fill=ACC if ov else FG)
        cx += tw
    return y + lh


SIDE = 620
STRIP = 330
def measure(shot):
    tmp = Image.new("RGB", (10, 10)); d = ImageDraw.Draw(tmp)
    return layout(d, shot, 0, dry=True)

def layout(d, shot, x0, dry=False):
    y = 20; wcol = SIDE - 44
    if not dry: d.text((x0, y), "Effektkette (Reihenfolge = Pipeline)", font=f_h, fill=FG)
    y += 32
    if not shot["effects"]:
        if not dry: d.text((x0, y), "keine – unverändertes Bild (Lumen, UE-Tonemapper)", font=f_b, fill=DIM)
        y += 26
    for eff in shot["effects"]:
        for st, vals in effect_blocks(eff):
            l = loc(st)
            if not dry:
                d.rectangle([x0, y + 3, x0 + 6, y + 19], fill=LOCC[l])
                d.text((x0 + 14, y), st, font=f_bb, fill=FG)
                lt = LOCN[l]
                d.text((x0 + wcol - d.textlength(lt, font=f_s), y + 2), lt, font=f_s, fill=LOCC[l])
            y += 22
            if eff["m"] in MAN["chains"]:
                if not dry: d.text((x0 + 14, y), "↳ im selben Material verkettet (" + eff["m"] + ")", font=f_s, fill=DIM)
                y += 18
            if dry:
                tmpd = d
                y = draw_wrapped_kv(_Null(d), x0 + 14, y, wcol - 14, vals) + 8
            else:
                y = draw_wrapped_kv(d, x0 + 14, y, wcol - 14, vals) + 8
    if not dry: d.text((x0, y + 4), "orange = vom Repo-Default abweichender Wert", font=f_s, fill=ACC)
    return y + 30

class _Null:
    def __init__(self, d): self.d = d
    def textlength(self, *a, **k): return self.d.textlength(*a, **k)
    def text(self, *a, **k): pass

for shot in MAN["shots"]:
    src = SRC / (shot["id"] + ".png")
    if not src.exists():
        print("fehlt", src); continue
    im = Image.open(src).convert("RGB")
    if im.size != (1920, 1080):
        im = im.resize((1920, 1080), Image.LANCZOS)
    H = max(1080 + STRIP, measure(shot) + 30)
    W = 1920 + SIDE
    can = Image.new("RGB", (W, H), BG)
    can.paste(im, (0, 0))
    d = ImageDraw.Draw(can)
    band = Image.new("RGBA", (1920, 64), (0, 0, 0, 170))
    can.paste(band, (0, 0), band)
    d.text((24, 14), shot["title"], font=f_title, fill=FG)
    tag = "CamFX · " + shot["id"]
    d.text((1920 - 24 - d.textlength(tag, font=f_h), 22), tag, font=f_h, fill=DIM)
    layout(d, shot, 1920 + 22)
    # Lupen-Streifen unter dem Bild
    n = len(CROPS); gap = 16; cw = (1920 - gap * (n + 1)) // n; ch = STRIP - 50
    for ci, (a, b, c, e) in enumerate(CROPS):
        z = min(cw / (c - a), ch / (e - b))
        crop = im.crop((a, b, c, e)).resize((int((c - a) * z), int((e - b) * z)), Image.NEAREST)
        x = gap + ci * (cw + gap); yy = 1080 + 30
        d.text((x, 1080 + 8), "Lupe %d · %d%% · Bereich (%d,%d)-(%d,%d)" % (ci + 1, round(z * 100), a, b, c, e), font=f_s, fill=DIM)
        can.paste(crop, (x, yy))
        d.rectangle([a, b, c, e], outline=ACC, width=2)
        d.text((a + 5, b + 2), str(ci + 1), font=f_bb, fill=ACC)
    d.text((22, H - 20), "UE 5.8.4 · Vehicle Template · 1920×1080 HighResShot · CamFX imageeffects", font=f_s, fill=DIM)
    DST.mkdir(parents=True, exist_ok=True)
    out = DST / (shot["id"] + ".jpg")
    can.save(out, quality=92)
    print("ok", out.name)
