# Renders shots.lua output to PNGs (2x scale, SCALE=3 for README images). Usage: python3 render.py <ops.txt> <outdir> [names...]
import sys, os
from PIL import Image, ImageDraw, ImageFont
SCALE = int(os.environ.get("SCALE", 2))
FONTS = {"r": "/usr/share/fonts/TTF/DejaVuSans.ttf", "b": "/usr/share/fonts/TTF/DejaVuSans-Bold.ttf",
         "i": "/usr/share/fonts/TTF/DejaVuSans-Oblique.ttf", "bi": "/usr/share/fonts/TTF/DejaVuSans-BoldOblique.ttf"}
cache = {}
def font(st, sz):
    k = (st, sz)
    if k not in cache: cache[k] = ImageFont.truetype(FONTS.get(st, FONTS["r"]), (sz + 1) * SCALE)
    return cache[k]
def render(name, ops, outdir):
    img = Image.new("RGB", (318 * SCALE, 212 * SCALE), (0, 0, 0))
    layer = img.copy(); d = ImageDraw.Draw(layer)
    col, f, clip, pen = (255, 255, 255), font("r", 11), None, 1
    def flush():
        nonlocal layer, d
        if clip:
            x, y, w, h = clip
            mask = Image.new("L", img.size, 0); ImageDraw.Draw(mask).rectangle([x * SCALE, y * SCALE, (x + w) * SCALE - 1, (y + h) * SCALE - 1], fill=255)
            img.paste(layer, (0, 0), mask)
        else:
            img.paste(layer, (0, 0))
        layer = img.copy(); d = ImageDraw.Draw(layer)
    for o in ops:
        p = o.split("\t"); t = p[0]
        if t == "C": col = tuple(int(float(v)) for v in p[1:4])
        elif t == "F": f = font(p[1], int(p[2]))
        elif t == "P": pen = 2 if p[1] in ("medium", "thick") else 1
        elif t == "CLIP": flush(); clip = tuple(float(v) for v in p[1:5])
        elif t == "CLIPR": flush(); clip = None
        elif t == "R":
            x, y, w, h = (float(v) for v in p[1:5])
            if w > 0 and h > 0: d.rectangle([x * SCALE, y * SCALE, (x + w) * SCALE - 1, (y + h) * SCALE - 1], fill=col)
        elif t == "D":
            x, y, w, h = (float(v) for v in p[1:5])
            d.rectangle([x * SCALE, y * SCALE, (x + w) * SCALE, (y + h) * SCALE], outline=col, width=max(1, SCALE // 2))
        elif t == "L":
            a, b, c, e = (float(v) for v in p[1:5])
            d.line([a * SCALE, b * SCALE, c * SCALE, e * SCALE], fill=col, width=pen * SCALE // 2 + 1)
        elif t in ("A", "AF"):
            x, y, w, h, s, sw = (float(v) for v in p[1:7])
            box = [x * SCALE, y * SCALE, (x + w) * SCALE, (y + h) * SCALE]
            if sw >= 360:
                (d.ellipse(box, fill=col) if t == "AF" else d.ellipse(box, outline=col, width=2))
            else:
                d.arc(box, -(s + sw), -s, fill=col, width=2)
        elif t == "T":
            x, y, a, s = float(p[1]), float(p[2]), p[3], "\t".join(p[4:])
            anchor = {"top": "la", "baseline": "ls", "middle": "lm", "bottom": "ld"}.get(a, "la")
            d.text((x * SCALE, y * SCALE), s, font=f, fill=col, anchor=anchor)
    flush()
    img.save(os.path.join(outdir, name + ".png"))
ops, name, want = [], None, set(sys.argv[3:])
os.makedirs(sys.argv[2], exist_ok=True)
for line in open(sys.argv[1], encoding="utf-8"):
    line = line.rstrip("\n")
    if line.startswith("SCREEN\t"):
        if name and (not want or name in want): render(name, ops, sys.argv[2])
        name, ops = line.split("\t", 1)[1], []
    elif line: ops.append(line)
if name and (not want or name in want): render(name, ops, sys.argv[2])
