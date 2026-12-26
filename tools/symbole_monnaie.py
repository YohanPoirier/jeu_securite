"""Ajoute le symbole du pyastre (U+29B6) aux polices DejaVu du jeu : un rond bien rond, barré d'un trait
vertical fin qui dépasse un peu en haut et en bas."""
import math, sys
from fontTools.ttLib import TTFont
from fontTools.pens.ttGlyphPen import TTGlyphPen

CP = 0x29B6
NAME = "uni29B6"


def circle(pen, cx, cy, r, clockwise):
    n = 8
    step = -2 * math.pi / n if clockwise else 2 * math.pi / n
    a0 = math.pi / 2
    rc = r / math.cos(math.pi / n)
    pen.moveTo((round(cx + r * math.cos(a0)), round(cy + r * math.sin(a0))))
    for k in range(n):
        am = a0 + step * (k + 0.5)
        a1 = a0 + step * (k + 1)
        pen.qCurveTo((round(cx + rc * math.cos(am)), round(cy + rc * math.sin(am))),
                     (round(cx + r * math.cos(a1)), round(cy + r * math.sin(a1))))
    pen.closePath()


def build(path, out, adv, r, ring, bar, depasse, mono):
    f = TTFont(path)
    order = f.getGlyphOrder()
    if NAME in order:
        order.remove(NAME)
    cy = 745
    cx = adv / 2
    pen = TTGlyphPen(None)
    circle(pen, cx, cy, r, True)
    circle(pen, cx, cy, r - ring, False)
    x0, x1 = round(cx - bar / 2), round(cx + bar / 2)
    y0, y1 = round(cy - r - depasse), round(cy + r + depasse)
    pen.moveTo((x0, y0)); pen.lineTo((x0, y1)); pen.lineTo((x1, y1)); pen.lineTo((x1, y0)); pen.closePath()
    g = pen.glyph()
    f.setGlyphOrder(order + [NAME])
    f["glyf"].glyphOrder = order + [NAME]
    f["glyf"][NAME] = g
    g.recalcBounds(f["glyf"])
    f["hmtx"][NAME] = (adv, g.xMin)
    for t in f["cmap"].tables:
        if t.isUnicode():
            t.cmap[CP] = NAME
    for tag in ["hdmx", "LTSH", "VDMX"]:
        if tag in f:
            del f[tag]
    f.save(out)


## Usage : python3 tools/symbole_monnaie.py fonts/DejaVuSans.ttf fonts/DejaVuSans.ttf C
## (variante A : la barre dépasse ; C : elle dépasse un peu ; B : elle reste dans le rond). À relancer sur
## les quatre polices de fonts/ ; le symbole déjà présent est remplacé.
if __name__ == "__main__":
    src, dst, variante = sys.argv[1], sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else "C"
    bold = "Bold" in src
    mono = "Mono" in src
    adv = 1233 if mono else (1640 if bold else 1580)
    r = 545 if mono else 700
    ring = 200 if bold else 125
    bar = 130 if bold else 78
    dep = {"A": 230, "B": 0, "C": 110}[variante]
    build(src, dst, adv, r, ring, bar, dep, mono)
