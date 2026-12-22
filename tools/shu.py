"""Bake scalar fields for the Shu valley. Requires Python 3 and NumPy only.
All distances in this local projection are game units. The same fields drive
rendering, surface queries, foliage placement and the cartographic overlay.
"""
from pathlib import Path
import json
import struct
import zlib

import numpy as np

OUT = Path(__file__).resolve().parents[1] / "valley" / "shu.bin"
N, R = 2048, 320.0
STEP = 160./(N/2)
sites = json.loads(OUT.with_name('sites.json').read_text(encoding='utf8'))
rng = np.random.default_rng(1465)
# Keep the full-resolution centre. The outer ring trades resolution for reach.
axis = np.linspace(-160,160,N+1,dtype='f')
axis += 2*np.sign(axis)*np.maximum(abs(axis)-80,0)
x, z = axis[None, :], axis[:, None]


def sat(t):
    return np.clip(t, 0., 1.)


def smooth(a, b, t):
    f = sat((t-a)/(b-a))
    return f*f*(3.-2.*f)


def mix(a, b, t):
    return a+(b-a)*t


def noise(u, v, period=256):
    """Periodic, differentiable gradient noise, in lattice coordinates."""
    theta = rng.uniform(0, 2*np.pi, (period, period)).astype('f')
    gx, gz = np.cos(theta), np.sin(theta)
    i, j = np.floor(u).astype('i'), np.floor(v).astype('i')
    s, t = u-i.astype('f'), v-j.astype('f')
    a, b = smooth(0., 1., s), smooth(0., 1., t)

    def dot(dx, dz):
        m, n = (i+dx)%period, (j+dz)%period
        return gx[n, m]*(s-dx)+gz[n, m]*(t-dz)
    return 1.8*mix(mix(dot(0,0), dot(1,0), a), mix(dot(0,1), dot(1,1), a), b)


def field(scale):
    return noise(x/scale + 17.3, z/scale + 81.7)


def path(points, commercial=False):
    """Unsigned distance to a Catmull-Rom trail. Work locally along each span."""
    result = np.full((N+1, N+1), 30, dtype='f')
    p = np.array([points[0],*points,points[-1]])
    samples = [p[0]]
    for a,b,c,d in zip(p,p[1:],p[2:],p[3:]):
        for t in np.linspace(0., 1., 1+max(5,int(np.linalg.norm(c-b)/.42)))[1:]:
            samples.append(b+.5*t*(c-a+t*(2*a-5*b+4*c-d+t*(3*(b-c)+d-a))))
    if commercial:
        road.extend(samples)
        grade = np.zeros_like(result)
        coords = np.array(samples)
        xx,zz = np.searchsorted(axis,coords.T).clip(0,N)
        level = height[zz,xx].copy()
        # Round out climbs along the road and cut a narrow bench into steep banks.
        for _ in range(3):
            level = np.convolve(np.pad(level,10,'edge'),np.ones(21)/21,mode='valid')
        for order in [range(1,len(level)),range(len(level)-2,-1,-1)]:
            for i in order:
                k = i-order.step
                rise = .20*np.linalg.norm(coords[k]-coords[i])
                level[i] = np.clip(level[i],level[k]-rise,level[k]+rise)
    start = samples[0]
    for idx,end in enumerate(samples[1:]):
        lo, hi = np.minimum(start,end)-7, np.maximum(start,end)+7
        ix, iz = [slice(*np.searchsorted(axis, [i,j])) for i,j in zip(lo, hi)]
        u, v = x[:,ix]-start[0], z[iz,:]-start[1]
        dx,dz = end-start
        f = sat((u*dx+v*dz)/(dx*dx+dz*dz))
        region = result[iz,ix]
        dist = np.hypot(u-f*dx,v-f*dz)
        if commercial:
            plane = grade[iz,ix]
            np.copyto(plane,mix(level[idx],level[idx+1],f),where=dist<region)
        np.minimum(region,dist,out=region)
        start=end
    if commercial:
        apron = smooth(3.45,.84,result+.18*warp)*smooth(5,11,abs(x))
        height[:] = mix(height,np.maximum(.59,grade)+.021*grit,apron)
    return result


def river(s):
    return 6.2*np.sin(.128*s) - 3.65*np.sin(.237*s) - 3*np.sin(.063*s)


def gate(s):
    return 36.0+4.3*np.sin((s+53)*.139)+2*np.sin((s+53)*.28)


print("Survey",flush=True)
coarse, low, mid, small, grit = [field(q) for q in (27,10,4.1,1.63,.53)]
warp = mid + .38*small + .14*grit
rd = river(z)
bank = abs(x-rd) / np.sqrt(1+((river(z+.1)-rd)*10)**2)
ford = smooth(2.6,.7,abs(z-26))
margin = bank - (2.6+.33*np.sin(.28*z)+.18*small+.25*ford+.11*grit+
                 11*smooth(57,88,z)*smooth(120,94,z))
height = (.55 + smooth(0,8,margin)*(.48+.24*mid+.32*low)+
          smooth(6,25,bank)*(1.6+1.25*coarse+.70*low)+.12*small+.034*grit)
# Broken alpine ranges. The cut of the river and two passes is made after
# layering the ridges, so the valley floor stays continuous.
print("Ridges",flush=True)
u = x+3.45*low+.98*mid+.24*small
v = z+3.15*field(12)+1.02*field(4)+.27*field(1.6)
mass = np.zeros_like(u)
amp = 1.
weight = 1.
for scale in (21,9.6,4.6,2.33,1.18,.59):
    ridge = (1.-abs(noise(u/scale, v/scale)))**2
    mass += amp*ridge*weight
    weight = sat(1.7*ridge)
    amp *= .51
    u,v = .8*u+.6*v, .8*v-.6*u
del u,v,weight,ridge
north = -z + 5*low + 3.4*coarse + .45*warp
envelope = smooth(16,53,north)*(1-.35*smooth(64,96,north))
envelope += (.64*smooth(52,96,abs(x)+12*low) + .44*smooth(35,72,z+7*low))*(1-envelope)
envelope *= 1.-.87*smooth(83,140,np.maximum(abs(x),abs(z))+coarse*16)
# Easier westward passage between the spurs, instead of a road over the crest.
envelope *= 1.-.79*smooth(18,1,abs(z+6+7*np.sin(x*.101))+warp)*smooth(47,69,-x)
saddle = abs(x-gate(z))
pass_zone = smooth(-20,-40,z)*smooth(14,2,saddle)*smooth(-123,-87,z)
peaks = (3.5 + 8.8*mass + 3.4*coarse)*envelope
height += mix(peaks, 4.4+low+.3*mid, pass_zone)*smooth(2.5,16,bank)
height = np.maximum(height,.3+.04*mid)
height *= 1-.65*smooth(14,6,np.hypot(x-26,z+5))
# Ensure both ends of the boardwalk have a stable deck and embankment.
height = mix(height,.65,smooth(9,4,abs(x))*smooth(4,1.2,abs(z)))
height = mix(height, .19+.05*grit, ford*smooth(8,2,bank))
height = mix(-.9+.81*ford,height,smooth(-1.5,1.76,margin))
height = np.maximum(height, -.98).astype('f')
for site in sites[:-1]:
    distance = np.maximum(abs(x-site["x"])-site["w"],abs(z-site["z"])-site["d"])
    height = mix(height,site["y"],smooth(4.5,.15,distance))
print("Trails",flush=True)
road = []
main = path([(-332,-23),(-180,6),(-112,-14),(-85,2),(-67,-1),(-49,4),(-33,2),(-25,-.9),(-11,.6),(-4,0),
             (4,0),(13,-1.4),(22,.8),(31,.6),(39,-5),(39,-13),
             (33,-19),(36,-22),(41,-25),(38,-29),(34,-31),(37,-35)] +
            [(float(gate(t)),t) for t in range(-38,-89,-3)] +
            [(43,-97),(52,-105),(61,-116),(84,-154),(135,-210),(140,-330)], True)
spur = path([(-34,2),(-36,7),(-30,13),(-19,16),(-17,24),(-9,26),(-4,26),(6,24),(11,19),(15,13),(26,10),(31,.6)])
links = [ [(23.6,1.0),(23.6,-2.65),(23.6,-4.84)], [(39,-5),(43,-4),(44,-4)], [(16,12.6),(17,14.4)],
          [(-21,0),(-21,2.6)], [(-47,4),(-51,-3),(-50,-11.6)] ]
for branch in links:
    spur = np.minimum(spur,path(branch))
track = np.minimum(main,spur*1.56)
for _ in range(4):
    avg = sum(np.roll(height,i,ax) for i in (-1,1) for ax in (0,1))*.25
    height = mix(height, avg, smooth(2,.5,track))
# A single eastern province. Floodplain meanders determine its western edge.
edge = np.minimum.reduce([x-rd-.35*warp-5.3-3.4*low+np.zeros_like(z),
                          47+coarse*7+low*2-z+np.zeros_like(x),
                          z+51+low*5+warp+np.zeros_like(x),
                          79-x+coarse*5+2*warp])
# The open strip on both banks belongs to neither polity.
edge = np.minimum(edge, x-rd-6.2)
edge = np.minimum(edge, x-5.8+np.maximum(0,abs(z-26)-2.0))
# Broad, gently graded benches for the summer and winter camps. Preserve roads.
for px,pz,level in [(-34,-20,3.35),(53,-20,3.45)]:
    radius = np.hypot((x-px)/1.4,z-pz)
    height = mix(height,level+.025*(x-px),smooth(10.,5.,radius)*smooth(1.,2.,track))
# Re-seat the foundations after grading the approach roads.
for s in sites[:-1]:
    dist = np.maximum(abs(x-s["x"])-s["w"], abs(z-s["z"])-s["d"])
    height = mix(height,s["y"],smooth(.88,0.,dist))
print("Biome and occlusion",flush=True)
dz,dx = np.gradient(height,axis,axis)
incline = np.hypot(dz,dx)
# Ambient occlusion from the height of shelter along four axes at five scales.
occlusion = np.zeros_like(height)
for r in (2,5,13,32,72):
    horizon = sum(np.roll(height,i,ax) for i in (-r,r) for ax in (0,1))*.25
    occlusion += sat((horizon-height)/(r*STEP))
cover = sat(.50+.24*coarse+.24*low+.14*warp+.09*grit+.34*smooth(7,1,margin))
rock = smooth(.28,.98,incline+.14*warp+.08*grit + smooth(3,9,height)*.45)
rock = np.maximum(rock, smooth(.94,.25,margin+.32*warp))
snow = smooth(6.6,10.7,height+1.9*warp+grit-.98*dz-1.1*incline)
alpine = smooth(2.3,6.7,height)*smooth(-13,-30,z)
dirt = smooth(1.03,.40,track*(1+.55*alpine)+.16*small+.14*grit)
dirt *= 1.-.15*alpine
darkness = 1.-sat(occlusion*.38)*.61
# Pack fields, not screen colours. Normals are reconstructed from the height
# grid by the terrain shader. The fourth map is periodic fine grain.
def pack(floats):
    return np.stack([np.rint(sat(q)*255).astype('uint8') for q in floats],axis=2)


biome = pack([cover,rock,snow,darkness])
paths = pack([dirt,track/4,main/4,.5+edge/12])
line = np.arange(1024, dtype='f')/1024
def tile(k):
    return noise(line[None,:]*k,line[:,None]*k,k)

detail = pack([.5+.35*tile(6)+.17*tile(13)+.07*tile(28),
               .5+.35*tile(53)+.21*tile(108)+.13*tile(226),
               .5+.36*tile(185)+.36*tile(349),
               rng.random((1024,1024),dtype='f')])
# Tactical surface. Each one-unit square conservatively samples the four
# corners and its centre. The graph uses explicit bridge and ford links.
q = np.arange(-144,145, dtype='f')
ix = np.searchsorted(axis,q)
sample = np.ix_(ix,ix)
water = np.zeros((len(q),len(q)),dtype=bool)
foreign = water.copy()
for dx,dz in [(0,0),(-.5,-.5),(.5,.5),(-.5,.5),(.5,-.5)]:
    probe = np.ix_(np.searchsorted(axis,q+dz),np.searchsorted(axis,q+dx))
    water |= (margin[probe] < .25) | (height[probe] < .08)
    foreign |= edge[probe] > 0
rise = incline[sample]
road_cell = (main[sample]<.87) | (track[sample]<1.0)
high = (height[sample]>4.9) | ((q[:,None]<-35) & (abs(q[None,:]-gate(q[:,None]))<8))
surface = np.where(high,8,np.where(rise>.30,6,4)).astype('uint8')
surface[road_cell] = 3
surface[(rise>1.09) & ~road_cell] = 0
surface[water] = 1
for site in sites[:-1]:
    if site["id"] in ("horde", "tribe"):  # Mobile obstacle placed by the simulation.
        continue
    occupied = ((abs(q[:,None]-site["z"]) <= site["d"]+.57) &
                (abs(q[None,:]-site["x"]) <= site["w"]+.57))
    surface[occupied] = 2
navigation = surface | (foreign.astype('uint8')*16) | (high.astype('uint8')*32)
for x0,z0 in [(-5,0),(5,0),(-12,26),(4,26),(-11,10),(-15,6),(13,-7),(24,-3)]:
    assert (navigation[z0+144,x0+144]&15)>=3, (x0,z0)
with OUT.open('wb') as out:
    out.write(struct.pack('<4sIf',b'SHU4',N,R))
    for a in (height.astype('<f4'),biome,paths,detail,navigation):
        raw = a.tobytes()
        blob = zlib.compress(raw, 4)
        out.write(struct.pack('<II',len(raw),len(blob)))
        out.write(blob)
    out.write(np.array(road,dtype='<f4').tobytes())
print("Written",OUT,OUT.stat().st_size,'peak',height.max(),'ford',river(26))
