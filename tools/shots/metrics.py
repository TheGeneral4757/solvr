# Writes font metrics (DejaVu Sans, close to the Nspire's sans serif) as a Lua table for shots.lua.
import sys
from PIL import ImageFont
REG = "/usr/share/fonts/TTF/DejaVuSans.ttf"
BOLD = "/usr/share/fonts/TTF/DejaVuSans-Bold.ttf"
ITAL = "/usr/share/fonts/TTF/DejaVuSans-Oblique.ttf"
chars = [chr(c) for c in range(32, 127)] + list("±√≈≤≥≠∞·−×÷π²³")
out = ["return {"]
for style, path in (("r", REG), ("b", BOLD), ("i", ITAL), ("bi", BOLD)):
    out.append(f' ["{style}"] = {{')
    for size in (7, 9, 10, 11, 12, 16, 24):
        f = ImageFont.truetype(path, size + 1)
        items = []
        for ch in chars:
            w = f.getlength(ch)
            esc = ch.replace("\\", "\\\\").replace('"', '\\"')
            items.append(f'["{esc}"]={w:.2f}')
        out.append(f'  [{size}] = {{{",".join(items)}}},')
    out.append(" },")
out.append("}")
open(sys.argv[1], "w").write("\n".join(out))
