"""Synthesize the workshop's tileable surfaces from equations, without input media.

Run with Blender's bundled Python via blender -b --factory-startup --python tools/art/materials.py.
UVs in Blender point north. Row zero of the PNG is the top of our first cell.
"""
from math import tau
from pathlib import Path
import struct
import zlib

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
DEST = ROOT / "valley/art/workshop"
CELL = 512
BORDER = 16
SIDE = CELL - 2 * BORDER
SPAN = CELL * 4
FELT, MADDER, RUG, CEDAR, HIDE, STEEL, LAKE, CLOTH = range(8)
ADOBE, BRICK, GLAZE, MOSAIC, GATE, COAT, WOOL, STONE = range(8, 16)

# Pixel centres on the repeatable part only. Padding is a repeat of the opposite edge.
v, u = np.mgrid[:SIDE, :SIDE].astype('f')
u = (u + .5) / SIDE
v = 1. - (v + .5) / SIDE


def noise(x, y, nx, ny, seed):
    """Periodic cubic interpolation with an independent, reproducible grid per octave."""
    grid = np.random.default_rng(seed).standard_normal((ny, nx), dtype='f')
    px = x * nx
    py = y * ny
    ix = np.floor(px).astype('i')
    iy = np.floor(py).astype('i')
    a, b = px - ix, py - iy
    a, b = a*a*(3.-2.*a), b*b*(3.-2.*b)
    x1, x2 = ix % nx, (ix+1) % nx
    y1, y2 = iy % ny, (iy+1) % ny
    lo = grid[y1, x1] + a * (grid[y1, x2] - grid[y1, x1])
    hi = grid[y2, x1] + a * (grid[y2, x2] - grid[y2, x1])
    return (lo + b*(hi-lo)).astype('f')


def band(x, a, b):
    return np.clip((x-a)/(b-a), 0., 1.)


def edge(x, threshold, soften=.002):
    return band(x, threshold+soften, threshold-soften)


def mix(a, b, mask):
    m = np.asarray(mask, 'f')[..., None]
    return np.asarray(a, 'f')*(1.-m) + np.asarray(b, 'f')*m


def dye(rgb, brightness):
    return np.asarray(rgb, 'f') * np.asarray(brightness, 'f')[..., None]


def point_line(x, y, ax, ay, bx, by):
    length2 = (bx-ax)**2 + (by-ay)**2
    t = np.clip(((x-ax)*(bx-ax)+(y-ay)*(by-ay))/length2, 0., 1.)
    return np.hypot(x-ax-t*(bx-ax), y-ay-t*(by-ay))


def diamond(x, y, r, stripe):
    return edge(abs(abs(x)+abs(y)-r), stripe)


def weave(x, y, count):
    warp = np.sin(tau*count*x)
    weft = np.cos(tau*count*y)
    twill = np.sin(tau*(count//4)*(y-x))
    return (warp*(1.+twill)+weft*(1.-twill))*.47


def woollen_band(blue, yarn, grain, broad):
    # Paired curls and stepped triangles. Repeated in pairs around the walls.
    light = [237, 209, 158]
    dark = [20, 48, 59] if blue else [74, 33, 31]
    field = [23, 105, 115] if blue else [151, 47, 31]
    gold = [220, 153, 63]
    x, y = u+.002*broad, v+.002*grain
    h = abs(y-.5)
    a = abs(x-.5)
    curl = np.full_like(u, 8.)
    px, py = .026, .23
    # One hook in each direction, drawn with descending radius.
    for t in np.linspace(0., 1., 28):
        radius = .21 - .174*t
        qx, qy = .267-radius*np.cos(t*tau*1.19), .49+radius*np.sin(t*tau*1.19)
        curl = np.minimum(curl, point_line(a, y, px, py, qx, qy))
        px, py = qx, qy
    curl = np.minimum(curl, point_line(a, y, .0, .227, .234, .227))
    curl = np.minimum(curl, point_line(a, y, .0, .227, .0, .75))
    ornament = np.maximum(edge(curl, .033), diamond(a, y-.685, .088, .022))
    tails = edge(abs(a-.5)+h, .105)
    tri = np.abs((x*16 % 1.)-.5)
    braid = edge(abs(h-.377+.049*tri), .009)
    outer = edge(abs(h-.306), .017) + edge(abs(h-.441), .016)
    colour = mix(light, field, edge(h, .302))
    colour = mix(colour, dark, np.maximum(edge(abs(h-.484), .013), edge(curl, .047)))
    colour = mix(colour, light, ornament)
    colour = mix(colour, field, np.maximum(braid, outer))
    colour = mix(colour, gold, np.maximum(tails, edge(abs(h-.413), .011)))
    thread = .055*yarn+.022*grain+.027*broad
    relief = .53*ornament+.38*outer+.27*braid+.22*tails+.41*yarn+.12*grain
    return dye(colour, 1.+thread), relief, .97+.01*yarn, .85+.065*broad, 0.


def carpet(broad, yarn, grain):
    a, b = abs(u-.5), abs(v-.5)
    x, y = a+.001*broad, b+.001*grain
    field = mix([141, 43, 32], [88, 22, 24], band(x+y, .06, .62))
    rim = np.maximum(x, y)
    field = mix(field, [26, 58, 66], edge(abs(rim-.409), .036))
    end = abs((x+y)*18 % 1.-.5)
    stitch = edge(abs(rim-.409)-end*.043, .004)
    teeth = (abs(x*18 % 1.-.5)+abs(y*18 % 1.-.5))
    inlay = diamond(x, y, .278, .018)+diamond(x, y, .245, .004)
    inlay = np.maximum(inlay, diamond(x-.25, y-.25, .05, .012))
    field = mix(field, [210, 148, 64], np.maximum(inlay, stitch))
    heart = edge(np.minimum(np.maximum(x, y)*1.43, x+y), .179)
    field = mix(field, [27, 69, 81], heart)
    trim = np.maximum(edge(abs(rim-.363), .006), edge(abs(rim-.457), .005))
    cream = np.maximum(trim, np.maximum(diamond(x, y, .128, .01), diamond(x, y, .09, .013)))
    field = mix(field, [240, 207, 146], np.maximum(cream, edge(teeth,.29)*heart))
    height = .18*yarn+.19*grain+.33*stitch+.36*cream
    return dye(field, 1.+.079*yarn+.078*grain+.04*broad), height, .98, .96, 0.


def bricks(glazed, broad, middle, grain):
    n, m = (8, 8) if glazed else (5, 12)
    damage = (.002 if glazed else .012) * (broad+.47*middle+.28*grain)
    row = (v+damage) * m
    xx = (u+damage)*n + (0. if glazed else np.floor(row)*.5)
    x, y = np.minimum(xx%1, 1-xx%1)/n, np.minimum(row%1, 1-row%1)/m
    joint = np.minimum(x, y)
    strength = band(joint, .0009, .007 if glazed else .013)
    tile = np.random.default_rng(311).standard_normal((m, n), dtype='f')
    tile = tile[np.floor(row).astype('i')%m, np.floor(xx).astype('i')%n]
    if glazed:
        col = mix([11, 76, 98], [37, 152, 159], np.clip(.55+tile*.23, 0., 1.))
        col = mix([78, 83, 62], col, strength)
        colour = dye(col, 1.+.05*broad+.07*middle+.023*grain)
        return colour, strength*1.02+.11*middle+.04*grain, .66+.34*strength, .51-.25*strength+.06*middle, 0.
    tile_rgb = dye([202, 148, 96], 1.+.091*tile+.043*middle)
    col = mix([167, 133, 95], tile_rgb, strength)
    return dye(col, 1.+.077*broad+.052*grain), 1.49*strength+.29*middle+.12*grain, .61+.38*strength, .90+.06*middle, 0.


def wood(gates, broad, middle, grain):
    centre = u+.023*broad+.002*middle
    rings = np.sin(tau*(centre*17+.6*noise(u,v,7,3,220)))
    heart = np.cos(tau*(centre*37+.41*rings))
    fibres = noise(centre, v, 131, 10, 457)
    grainline = .09*rings+.034*heart+.085*fibres+.059*grain
    colour = dye([155, 99, 55], 1.+.16*broad+grainline)
    relief = .11*rings+.18*heart+.22*fibres+.11*grain
    if not gates:
        return colour, relief, .96+.04*fibres, .72+.083*broad, 0.
    a, b = abs(u-.5), abs(v-.5)
    groove = edge(abs(u*8 % 1. - .5), .037)
    panels = edge(abs(np.maximum(a, abs(2*b-.5))-.39), .023)
    carving = np.maximum(diamond(a, 2*b-.5, .278, .026), diamond(a, 2*b-.5, .13, .025))
    iron = edge(abs(b-.32), .026)
    nail = edge(np.hypot(abs((a*8 % 1.)-.5)/8., b-.32), .012)
    colour = mix(colour, [89, 50, 29], panels)
    colour = mix(colour, [201, 132, 60], carving)
    colour = mix(colour, [37, 20, 11], groove)
    colour = mix(colour, [55, 51, 42], iron)
    colour = mix(colour, [194, 132, 52], nail)
    height = relief - 1.23*groove-.99*panels+.63*carving+1.51*iron+.99*nail
    return colour, height, .96-.34*groove-.11*panels, .78-.34*iron, iron*.84


def tilework(broad, middle, grain):
    x, y = (u+.001*middle)*2, (v+.001*grain)*2
    a, b = abs(x%1-.5), abs(y%1-.5)
    star = np.minimum(np.maximum(a, b), (a+b)*.70711)
    small = np.minimum(np.maximum(.5-a, .5-b), (1.-a-b)*.70711)
    edge8 = edge(abs(star-.282), .024)
    centre = edge(star,.158)
    diagonal = edge(abs(a-b),.029)
    lattice = edge(abs(np.maximum(a,b)-.345),.022)
    border = np.maximum(edge8, edge(abs(small-.13), .027))
    colour = mix([15, 49, 90], [22, 117, 136], edge(star,.262))
    colour = mix(colour, [232, 181, 93], np.maximum(centre, diagonal*edge(star,.232)))
    colour = mix(colour, [42, 159, 168], lattice)
    colour = mix(colour, [224, 205, 157], border)
    relief = .44*border+.21*lattice+.12*middle+.05*grain
    return dye(colour, 1.+.061*broad+.047*middle+.018*grain), relief, .97, .31+.063*broad, 0.


def surface(tile):
    seed = 1465+tile*17
    broad = noise(u, v, 5, 5, seed)
    middle = noise(u, v, 27, 27, seed+1)
    fine = noise(u, v, 107, 107, seed+2)
    grain = np.random.default_rng(seed+3).standard_normal((SIDE, SIDE), dtype='f')
    weave_yarn = weave(u+.0008*middle, v+.0007*broad, 96)
    if tile == FELT:
        tow = noise(u+.003*broad, v, 133, 35, seed+8)
        compress = edge(abs(u-.5), .008)
        line = edge(abs(abs(u-.5)-.013), .003)
        stitches = line*edge(abs(v*48 % 1.-.5), .29)
        relief = .25*fine+.25*grain+.15*tow-.47*compress+.49*stitches+.13*broad
        col = dye([227, 214, 188], 1.+.043*broad+.028*middle+.043*fine+.03*tow+.047*grain-.16*compress)
        return col, relief, .993-.14*compress, .95+.024*middle, 0.
    if tile in (MADDER, LAKE):
        return woollen_band(tile == LAKE, weave_yarn, grain, broad)
    if tile == RUG:
        return carpet(broad, weave_yarn, grain)
    if tile in (CEDAR, GATE):
        return wood(tile == GATE, broad, middle, grain)
    if tile == HIDE:
        crease = np.maximum(.0, -middle-.83)
        colour = dye([136, 76, 44], 1.+.148*broad+.075*grain+.073*fine-.21*crease)
        return colour, .19*fine+.16*grain-.47*crease, .97-.09*crease, .62+.082*middle, 0.
    if tile == STEEL:
        score = noise(u, v+.02*broad, 11, 231, seed+12)
        streaks = np.maximum(.0, -score-1.32)
        colour = dye([210, 211, 203], 1.+.045*broad+.036*grain-.25*streaks)
        return colour, .086*middle+.06*grain-.19*streaks, .97, .37+.079*middle+.073*streaks, .91
    if tile == CLOTH:
        relief = .29*weave_yarn+.105*fine+.13*grain
        col = dye([238, 232, 218], 1.+.03*broad+.03*fine+.07*weave_yarn+.031*grain)
        return col, relief, .98, .87+.05*broad, 0.
    if tile in (BRICK, GLAZE):
        return bricks(tile == GLAZE, broad, middle, grain)
    if tile == MOSAIC:
        return tilework(broad, middle, grain)
    if tile == COAT:
        lock = noise(u+.011*broad, v, 187, 23, seed+7)
        col = dye([218, 203, 183], 1.+.066*grain+.059*middle+.088*lock+.069*broad)
        return col, .15*grain+.19*lock, .977, .699+.06*lock, 0.
    if tile == WOOL:
        curl = np.sin(tau*(u*33+v*41+middle*.45))
        col = dye([233, 215, 182], 1.+.077*grain+.079*middle+.044*curl+.064*broad)
        return col, .18*grain+.67*middle+.24*curl+.23*fine, .952+.034*middle, .96, 0.
    if tile in (ADOBE, STONE):
        fractures = noise(u+.011*middle, v+.002*fine, 9, 11, 811)
        fissure = edge(abs(fractures), .097)*edge(broad, .1, .6)
        sand = .086*fine+.071*grain+.081*broad+.048*middle-.172*fissure
        col = dye([207, 158, 104] if tile==ADOBE else [169, 152, 136], 1.+sand)
        height = .54*middle+.79*broad+.31*fine+.14*grain-1.13*fissure
        return col, height, .95+.021*fine-.16*fissure, .882+.061*middle, 0.
    raise ValueError(tile)


def png(path, rgb):
    """Write a plain RGB or cutout RGBA texture with no display transform, metadata or time stamps."""
    def chunk(name, data):
        return (struct.pack(">I", len(data))+name+data
                +struct.pack(">I", zlib.crc32(name+data)))
    height, width, channels = rgb.shape
    assert channels in (3,4) and rgb.dtype==np.uint8
    ihdr = struct.pack(">2I5B", width, height, 8, 6 if channels==4 else 2, 0, 0, 0)
    scan = b"".join(b"\0"+row.tobytes() for row in rgb)
    path.write_bytes(b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR", ihdr)
                     +chunk(b"IDAT", zlib.compress(scan, 8))+chunk(b"IEND", b""))


def generate():
    textures = np.zeros((3, SPAN, SPAN, 3), dtype=np.uint8)
    for tile in range(16):
        rgb, height, occlusion, roughness, metal = surface(tile)
        # Central differences. PNG top to bottom is -V for an OpenGL normal map.
        x = (np.roll(height,1,1)-np.roll(height,-1,1))*.46
        y = (np.roll(height,-1,0)-np.roll(height,1,0))*.46
        z = np.ones_like(x)
        normal = np.dstack((x, y, z))/np.sqrt(x*x+y*y+1.)[..., None]
        orm = np.dstack((occlusion*z, roughness*z, metal*z))
        top, left = (tile//4)*CELL, (tile%4)*CELL
        for index, cell in enumerate((rgb, normal*127.5+127.5, orm*255)):
            assert np.isfinite(cell).all()
            raster = np.pad(np.clip(cell.round(), 0, 255), ((BORDER, BORDER), (BORDER, BORDER), (0, 0)), mode="wrap")
            textures[index, top:top+CELL, left:left+CELL, :] = raster
    DEST.mkdir(parents=True, exist_ok=True)
    for name, pixels in zip(("pigment", "normal", "orm"), textures):
        png(DEST/(name+".png"), pixels)
        print(name, SPAN, "x", SPAN, "RGB")


if __name__ == "__main__":
    generate()
