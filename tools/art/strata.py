"""Periodic bedrock, grass and river pebbles for the campaign terrain.

Use Blender in background mode with --factory-startup --threads 1 --python tools/art/strata.py.
The red and green axes of the relief maps point along increasing UV in the shader.
"""
import sys
from pathlib import Path

import numpy as np

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from materials import noise, band, png, mix, dye, DEST

SIZE = 1024
v, u = (np.mgrid[:SIZE, :SIZE].astype('f')+.5)/SIZE


def field(freq, seed, ratio=1):
    return noise(u, v, freq, round(freq*ratio), seed)


def shards(x, y, columns, rows, seed, scatter):
    """First two cells on the torus with a persistent pigment and tilt per fragment."""
    rng = np.random.default_rng(seed)
    centres = .5+scatter*(rng.random((4, rows, columns), dtype='f')-.5)
    sx, sy = x*columns, y*rows
    col, row = np.floor(sx).astype('i'), np.floor(sy).astype('i')
    a, b = (sx-col).astype('f'), (sy-row).astype('f')
    first = np.full_like(a, 100)
    second = first.copy()
    hue, tilt, qx, qy = [np.zeros_like(a) for _ in range(4)]
    for i in range(-1, 2):
        for j in range(-1, 2):
            key = ((row+j) % rows)*columns+(col+i) % columns
            ix, iy, tint, slope = (arr.reshape(-1)[key] for arr in centres)
            dx, dy = a-ix-i, b-iy-j
            r = dx*dx+dy*dy
            inside = r < first
            second = np.minimum(second, np.maximum(r, first))
            first = np.minimum(first, r)
            for buffer, sample in zip((hue, tilt, qx, qy), (tint, slope, dx, dy)):
                np.copyto(buffer, sample, where=inside)
    return np.sqrt(second)-np.sqrt(first), np.sqrt(first), hue, tilt, qx, qy


def record(dye_name, relief_name, rgb, depth, occlusion, rough):
    dx = .5*(np.roll(depth, 1, 1)-np.roll(depth, -1, 1))
    dy = .5*(np.roll(depth, 1, 0)-np.roll(depth, -1, 0))
    z = 1./np.sqrt(dx*dx+dy*dy+1.)
    normal = np.dstack((dx*z, dy*z, z))*.5+.5
    for name, img in ((dye_name, np.dstack((rgb, 255.*occlusion))),
                      (relief_name, np.dstack((normal, rough))*255.)):
        assert np.isfinite(img).all()
        bits = np.clip(np.rint(img), 0, 255).astype(np.uint8)
        # Edge-to-edge jump must be comparable to a step within, along either axis.
        changes = []
        for axis in (0, 1):
            steps = np.abs(np.diff(bits.astype('f'), axis=axis, prepend=bits.take([-1], axis=axis)))
            changes.append(float(steps.take(0, axis=axis).mean()/steps.mean()))
        print(name, 'RGBA', SIZE, 'mean', bits.mean(axis=(0, 1)).round(1),
              'edge ratios', np.round(changes, 3), flush=True)
        assert max(changes)<1.68
        png(DEST/(name+'.png'), bits)


def mountain():
    broad, veins, chip, grit, speck = (field(n, 47+n) for n in (5, 22, 97, 268, 816))
    x = u+.018*broad+.005*veins+.00176*chip+.00074*grit
    y = v+.02*field(7, 20)+.006*field(17, 18)+.00196*chip+.00062*speck
    # Two non-parallel families of fractures across discontinuous beds.
    seam, radius, mineral, rake, dx, dy = shards(x+y, y, 7, 9, 552, .88)
    small, r, ore, pitch, ax, ay = shards(x, y-x, 18, 23, 337, .97)
    rim = band(seam, .003, .235)
    blocks = np.sqrt(rim)*(.36+.58*mineral-.413*radius)
    flake = band(small, .008, .45)*(.36+.4*ore-.284*r)
    striation = noise(x+.004*chip, y-x, 18, 91, 893)
    bedding = noise(x+y, y, 18, 42, 626)
    inclusion = band(.32*chip+.484*veins+striation*.52+.42*bedding, .896, 1.2)
    fault = band(seam, .154, .005)*(.41+.51*rake)+band(small, .216, .013)*.436
    depth = (15.*blocks+rim*(10.*(rake-.5)*dx+5.*(.72-mineral)*dy)+8.*flake
             +.453*striation+.566*bedding+.48*chip+.353*grit+.184*speck+1.38*veins)
    base = mix([93, 100, 114], [168, 145, 113], band(.46*mineral+.42*rake+.11*veins+.14*broad, .07, .95))
    col = dye(base, .87+.364*blocks+.369*flake+.042*striation+.079*bedding
              +.074*chip+.046*grit+.076*speck-.424*fault)
    col = mix(col, [206, 200, 177], inclusion*.46)
    ao = .98-.42*fault-.14*(1.-rim)+.053*grit
    record('strata', 'cleavage', col, depth, ao, .821+.06*veins-.146*inclusion+.071*grit)


def hay(rng):
    """Overlapping bundles of bowed, tapering blades, including seed stalks."""
    count = 28500
    tufts = 6
    n = count*tufts
    x, y = rng.uniform(0, SIZE, (2, count))
    x, y = np.repeat(x, tufts), np.repeat(y, tufts)
    exposed = np.repeat(rng.uniform(.15, .84, count), tufts)
    bend = rng.uniform(-3.6, 3.6, n)
    angle = .515+np.repeat(rng.normal(0., .942, count), tufts)+rng.normal(0., .63, n)
    length = rng.uniform(3., 12.3, n)
    heads = np.where(rng.random(n)<.054, 1., 0.)
    length += 5.8*heads
    height = np.zeros_like(u)
    width = rng.uniform(.57, 1.36, n)
    tint = rng.uniform(.35, .94, n)+.12*heads
    dx, dy = np.cos(angle), np.sin(angle)
    for t in np.linspace(0., 1., 16):
        c = bend*4*t*(1.-t)
        px, py = x+length*dx*t+dy*c, y+length*dy*t-dx*c
        left, top = np.floor(px).astype('i'), np.floor(py).astype('i')
        thick = width*(1.-.53*t)+heads*.67*max(0., 1.-abs(t-.819)*6)
        value = tint*(exposed*.51+.24+.456*t)
        for i, j in ((0, 0), (0, 1), (1, 0), (1, 1)):
            ink = value*np.clip(thick+.34-np.hypot(px-left-i, py-top-j), 0., 1.)
            np.maximum.at(height, ((top+j) % SIZE, (left+i) % SIZE), ink)
    return height


def prairie():
    broad, grass, straw, grit, fleck = (field(n, 89+n) for n in (9, 37, 114, 279, 864))
    tuft = field(168, 922, .61)
    stalk = hay(np.random.default_rng(922))
    sod = band(.48*broad+.374*grass+.304*straw+.231*grit+.355, -.414, .074)
    base = mix([105, 96, 53], [124, 139, 57], sod)
    blade = mix([157, 163, 63], [224, 195, 108], band(.42+.26*tuft+.27*broad-.19*grass, .21, .72))
    blade = mix(blade, [252, 229, 151], band(stalk, .654, .87))
    leaf = sod*stalk
    col = mix(base, blade, leaf*.954)
    col = dye(col, .944+.072*broad+.084*grass+.102*straw+.106*tuft+.063*grit+.065*fleck)
    depth = 1.57*leaf+.62*sod+.73*grass+.51*straw+.327*tuft+.178*grit+.08*fleck
    ao = .887+.17*leaf+.046*tuft+.044*straw+.038*fleck
    record('sward', 'litter', col, depth, ao, .869-.147*leaf+.045*tuft+.039*fleck)


def gravel():
    silt, sand, dust, point = (field(n, 978+n) for n in (18, 104, 257, 856))
    x, y = u+.009*silt+.0011*sand+.00051*dust, v+.006*field(11, 539)+.0011*dust
    stones = shards(x, y, 41, 48, 472, .98)
    gap, r, tint, width, dx, dy = stones
    shape = (1.-np.hypot(dx+dy*.26, dy*(1.+.56*tint))/(.181+width*.349))
    dome = np.sqrt(band(np.minimum(shape, 1.142*gap-.054), 0., .609))
    buried = band(.684*field(6, 96)+.139*silt+.21*dust, -.393, .586)
    stone = dome*(1.-.838*buried)
    depth = .91*silt+.38*sand+.295*dust+.237*point+stone*(1.52+4.21*width)
    earth = mix([127, 101, 72], [194, 166, 120], band(.56+.291*silt+.225*sand+.13*dust, .03, .85))
    pebble = mix([83, 82, 89], [189, 162, 131], tint)
    pebble = mix(pebble, [216, 206, 180], band(width, .751, .913)*.888)
    col = mix(earth, pebble, band(stone, .002, .47))
    col = dye(col, .985+.084*point+.073*dust+.04*sand)
    ao = .888+.127*stone-.164*band(gap, .14, .015)*(1.-buried)+.049*dust
    record('shingle', 'gravel', col, depth, ao, .864+.037*dust-.201*stone)


if __name__ == '__main__':
    DEST.mkdir(parents=True, exist_ok=True)
    mountain()
    prairie()
    gravel()
