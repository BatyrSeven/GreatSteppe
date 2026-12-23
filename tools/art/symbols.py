"""Build our small fallback face for HUD spacing, arrows and map keys.

Python 3.12, fonttools 4.69.1. No outline or metadata is copied from a
third-party font. Only the resulting TTF is needed to build the game.
"""
from pathlib import Path
import math

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "valley/fonts/SteppeMarks.ttf"
EPOCH = 2082844800 + 946684800  # TrueType seconds at 2000-01-01 UTC


def face(path=OUTPUT):
    forms = {}
    metrics = {}
    cmap = {}

    def draw(name, advance, code=None, contours=()):
        pen = TTGlyphPen(None)
        for points in contours:
            pen.moveTo(points[0])
            for point in points[1:]:
                pen.lineTo(point)
            pen.closePath()
        forms[name] = pen.glyph()
        metrics[name] = (advance, min((x for row in contours for x, _ in row), default=0))
        if code is not None:
            cmap[code] = name

    draw(".notdef", 660, contours=(
        ((80, 0), (80, 700), (580, 700), (580, 0)),
        ((150, 70), (510, 70), (510, 630), (150, 630))))
    draw("thinspace", 200, 0x2009)
    draw("narrownbspace", 200, 0x202F)
    draw("arrowright", 950, 0x2192, (
        ((65, 225), (65, 320), (705, 320), (532, 493), (590, 551),
         (869, 272), (590, -6), (532, 52), (705, 225)),))
    draw("filledsquare", 770, 0x25A0, (
        ((94, -12), (94, 570), (676, 570), (676, -12)),))
    circle = [(385+round(311*math.cos(a*math.tau/48)), 283-round(311*math.sin(a*math.tau/48)))
              for a in range(48)]
    draw("filledcircle", 770, 0x25CF, (circle,))
    draw("checkmark", 875, 0x2713, (
        ((61, 271), (155, 355), (320, 172), (704, 636), (807, 558), (326, -21)),))
    f = FontBuilder(1000, isTTF=True)
    f.font["head"].fontRevision = 1.001
    f.font.recalcTimestamp = False
    f.setupGlyphOrder(list(forms))
    f.setupCharacterMap(cmap)
    f.setupGlyf(forms)
    f.setupHorizontalMetrics(metrics)
    f.setupHorizontalHeader(ascent=900, descent=-200)
    f.setupNameTable({"familyName": "Steppe Marks", "styleName": "Regular",
                      "uniqueFontIdentifier": "GreatSteppe-SteppeMarks-1.001",
                      "fullName": "Steppe Marks Regular", "psName": "SteppeMarks-Regular",
                      "version": "Version 1.001"})
    f.setupOS2(sTypoAscender=900, sTypoDescender=-200, usWinAscent=900, usWinDescent=200)
    f.setupPost()
    f.font["head"].created = EPOCH
    f.font["head"].modified = EPOCH
    f.save(path)


if __name__ == "__main__":
    face()
