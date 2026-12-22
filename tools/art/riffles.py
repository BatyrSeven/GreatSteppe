"""Bake seamless current, foam, cracks and ice. Generated entirely from equations.

Use Blender's Python with --factory-startup --threads 1 --python tools/art/riffles.py.
Packed data is linear. Do not import as a tangent-space normal or colour texture.
"""
import sys
from pathlib import Path

import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from materials import band, png, noise, DEST
from strata import field, u, v, shards, SIZE


def pack(name, channels):
    data = np.dstack(channels)
    assert np.isfinite(data).all()
    raw = np.clip(np.rint(255.*data), 0, 255).astype(np.uint8)
    mean = raw.mean(axis=(0, 1)).round(2)
    assert np.all((mean > 4) & (mean < 250))
    seams = []
    for axis in (0, 1):
        jump = np.abs(np.diff(raw.astype('f'), axis=axis, prepend=raw.take([-1], axis=axis)))
        seams.append(float(jump.take(0, axis=axis).mean()/jump.mean()))
    assert max(seams) < 1.7
    print(name, SIZE, 'RGBA. Mean', mean, 'edge jump ratios', np.round(seams, 3))
    png(DEST/(name+'.png'), raw)


def ripples():
    # Short crossing ripples ride long waves. Upstream is at decreasing V.
    long = field(9, 1937, 2.4)
    back = field(17, 473, 1.4)
    shoulder = field(5, 347)
    x = u+.0082*back+.006*long
    y = v+.012*shoulder+.006*field(13, 13)
    ripple = noise(x, y, 31, 112, 126)
    wave = noise(x+y, y, 19, 63, 658)
    wind = noise(x, y-x, 43, 153, 72)
    ruffle = noise(x, y, 121, 367, 397)
    surface = 3.176*long+2.41*back+1.604*wave+1.32*ripple+.54*wind+.183*ruffle
    dx = np.roll(surface, 1, 1)-np.roll(surface, -1, 1)
    dy = np.roll(surface, 1, 0)-np.roll(surface, -1, 0)
    # Pinched rims form bubbles where a rapid tumbles over gravel.
    broken, _, tint, _, _, _ = shards(x+.001*wind, y+.0004*ruffle, 83, 62, 3538, .95)
    rims = band(broken, .269, .037)
    fleck = field(377, 707)
    froth = band(rims*.616+ripple*.257+wind*.19+fleck*.157+tint*.36+ruffle*.258, .22, .856)
    height = .5+.134*wave+.126*ripple+.091*wind+.078*long
    pack('riffles', (.5+dx*.405, .5+dy*.376, froth, height))


def frazil():
    # Broad polygonal pans, sometimes split by a hairline fracture.
    ripple = field(62, 57)
    seeds = field(318, 391)
    x = u+.004*field(8, 73)+.00172*ripple+.000351*seeds
    y = v+.005*field(14, 87)+.00102*field(96, 199)+.000471*seeds
    crack, radius, tint, mass, _, _ = shards(x, y, 13, 15, 100, .985)
    rim, r, _, _, _, _ = shards(x, y, 26, 22, 27, .957)
    vein = band(rim, .079, .015)*band(field(8, 941), -.054, 1.19)
    scratches = .053*ripple+.043*seeds+.067*field(39, 146)
    exposed = .564+.29*tint-.088*radius+scratches-.064*r+.121*vein
    pack('frazil', (crack*2.24, mass, exposed, vein*.77+.071*seeds+.075))


if __name__ == '__main__':
    DEST.mkdir(parents=True, exist_ok=True)
    ripples()
    frazil()
