"""Bake scalar fields for the Great Steppe. Requires Python 3 and NumPy only.
All distances in this local projection are game units. The same fields drive
rendering, surface queries, foliage placement and the cartographic overlay.
"""
from pathlib import Path
import json
import sys
import struct
import zlib

import numpy as np

OUT = Path(__file__).resolve().parents[1] / "valley" / "shu.bin"
N, R, NAV = 3072, 592., 336
STEP = .15625
world = json.loads(OUT.with_name('regions.json').read_text(encoding='utf8'))
foundations = []
ports = []
for d in world['districts']:
    for name,px,pz,h,w,depth in [(d['name'],d['x'],d['z'],d['h'],5.4,3.96),
                                (*d['grain'],d['h']-.2,5.453,3.649),
                                (*d['craft'],d['h']+.2,4.51,3.608)]:
        foundations.append(dict(id='house',x=px,z=pz,y=h,w=w,d=depth))
        ports.append((px,pz+6))
for c in world['clans']:
    for a,b in [('x','z'),('sx','sz')]:
        foundations.append(dict(id='tribe',x=c[a],z=c[b],y=2.75,w=5.41,d=3.84))
        ports.append((c[a],c[b]+6))
sites = json.loads(OUT.with_name('sites.json').read_text(encoding='utf8'))
rng = np.random.default_rng(1465)
# Keep the full-resolution centre. The outer ring trades resolution for reach.
samples = np.arange(-N//2,N//2+1,dtype='f')
core = samples.clip(-512,512)
axis = core*STEP+(samples-core)*.5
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


def path(points, commercial=False, grade_route=False):
    """Unsigned distance to a Catmull-Rom trail. Work locally along each span."""
    result = np.full((N+1, N+1), 30, dtype='f')
    p = np.array([points[0],*points,points[-1]])
    samples = [p[0]]
    for a,b,c,d in zip(p,p[1:],p[2:],p[3:]):
        for t in np.linspace(0., 1., 1+max(5,int(np.linalg.norm(c-b)/.42)))[1:]:
            samples.append(b+.5*t*(c-a+t*(2*a-5*b+4*c-d+t*(3*(b-c)+d-a))))
    if commercial:
        road.extend(samples)
    if commercial or grade_route:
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
                if grade_route:
                    level[i] = min(level[i],level[k]+rise)
                else:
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
        if commercial or grade_route:
            plane = grade[iz,ix]
            np.copyto(plane,mix(level[idx],level[idx+1],f),where=dist<region)
        np.minimum(region,dist,out=region)
        start=end
    if commercial or grade_route:
        # Round a narrow cut through the hills. Widen just the shoulders of
        # deeper cuts to meet the uphill face without a straight vertical wall.
        width = 3.45+1.97*smooth(1.16,5.34,np.abs(height-grade))
        apron = smooth(width,.84,result+.227*warp)
        apron *= np.maximum(smooth(5,11,abs(x)),smooth(80.,94.,abs(z)))
        apron *= smooth(.24,1.63,margin)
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
# The Talas fades into a chain of shallow pools. The Syr lowlands form
# a second route along the western edge of the mountain belt.
talas = -148+12*np.sin(z*.055)-5*np.sin(.12*z)
syr = 126+.57*(x+240)+5*np.sin(.061*(x+253))-3*np.sin(.105*(x+253))
wetlands = np.minimum(np.hypot(x-talas,np.maximum(abs(z+53)-104,0))-2.64-.31*warp,
                      abs(z-syr)-4.32-.47*warp+np.maximum(x+46,0))
wetlands = np.minimum(wetlands, (np.hypot((x-216)/2.4,z+147)-17.+2.45*low+.44*warp))
wetlands = np.minimum(wetlands, (np.hypot((x+142)/1.38,z+155)-7.+1.88*low+.32*warp))
margin = np.minimum(margin, wetlands)
height = (.55 + smooth(0,8,margin)*(.48+.24*mid+.32*low)+
          smooth(6,25,np.minimum(bank,wetlands+2.6))*(1.6+1.25*coarse+.70*low)+.12*small+.034*grit)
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
# Irregular eastern and southern foothills, a rain shadow in the west,
# and open summer pasture to the north. Keep the original interior relief.
outer = smooth(89,137,np.maximum(abs(x),abs(z)))
crest = smooth(43,4,abs(z-146-16*np.sin(x*.063)+11*coarse))
east = smooth(90,146,x)*smooth(54,1,abs(x-254-.42*z+14*coarse+8*low))
gorge = smooth(100,142,-x)*smooth(25,3,abs(z+22+.62*(x+289)+6*coarse))
ranges = .09+.83*east+.88*crest*smooth(-109,42,x)+.39*gorge
ranges += smooth(231,301,abs(z)+12*coarse)*.45
envelope = mix(envelope,ranges*smooth(1,16,wetlands),outer)
peaks = (3.5 + 8.8*mass + 3.4*coarse)*envelope
height += mix(peaks, 4.4+low+.3*mid, pass_zone)*smooth(2.5,16,bank)
# Pastoral corridors follow a hollow between the seasonal benches. Prepare
# them before roads so traders and herds use the same ground at crossings.
for c in world['clans']:
    a,b = c['x'],c['z']+6
    u,w = c['sx']-a,c['sz']+6-b
    t = sat(((x-a)*u+(z-b)*w)/(u*u+w*w))
    offset = 2.5*np.sin(t*np.pi*2)
    radius = np.hypot(x-a-t*u,z-b-t*w-offset)
    meadow = 2.7+.28*mid+.38*low+.06*small+.5*np.sin(t*np.pi)
    height = mix(height,meadow,smooth(20.,4.8,radius+.88*warp))
# Ease meadows into the local relief before laying roads. Otherwise each
# road can be left on a high artificial shelf when the camp is levelled.
for area in world['grazing']:
    for name,px,pz,kind,owner in area['sites']:
        if max(abs(px),abs(pz))<70: continue
        a0,a1=np.searchsorted(axis,[px-40,px+40])
        b0,b1=np.searchsorted(axis,[pz-34,pz+34])
        sl=np.s_[b0:b1,a0:a1]
        dx=x[:,sl[1]]-px
        dz=z[sl[0],:]-pz
        bounds=np.maximum(abs(dx+px),abs(dz+pz))
        hollow=np.hypot((dx+1.8*low[sl])/1.21,dz+1.5*coarse[sl])
        blend=smooth(30.,10.,hollow+.34*warp[sl])*smooth(66.,74.,bounds)
        floor=3.65+.53*coarse[sl]+.25*mid[sl]+.07*small[sl]+.035*grit[sl]
        height[sl]=mix(height[sl],np.minimum(floor,height[sl]),.97*blend)
height = np.maximum(height,.3+.04*mid)
# Riparian terraces: join the low waterline gradually and ease into the
# hillside beyond the floodplain. Suppress extreme spikes beyond the board.
height = mix(.56+.084*small+.06*coarse+.03*grit,height,smooth(0.,12.,wetlands))
height = np.minimum(height,32.+.7*low+2.*coarse)
height *= 1-.65*smooth(14,6,np.hypot(x-26,z+5))
# Ensure both ends of the boardwalk have a stable deck and embankment.
height = mix(height,.65,smooth(9,4,abs(x))*smooth(4,1.2,abs(z)))
height = mix(height, .19+.05*grit, ford*smooth(8,2,bank))
for name,ax,az,bx,bz,ford_link in world['crossings']:
    longitudinal,cross = ((abs(x-(ax+bx)*.5),abs(z-az)) if az==bz else
                          (abs(z-(az+bz)*.5),abs(x-ax)))
    apron = smooth((bx-ax+bz-az)*.5+6.,3.,longitudinal)*smooth(6.,1.35,cross)
    height = mix(height, .32 if ford_link else .65, apron)
    if ford_link:
        ford = np.maximum(ford,apron)
height = mix(-.9+.81*ford,height,smooth(-1.5,1.76,margin))
height = np.maximum(height, -.98).astype('f')
# The central trough broadens between two mountains. Widening along the
# river normal alone projects each sharp bend into a pointed cape. Instead
# place two overlapping pools and a shallow bay inside the old flood line.
# Only build out from the shore. Keep crossings, roads and old dry cells.
left,right=np.searchsorted(axis,[-32.,32.])
back,front=np.searchsorted(axis,[55.,124.])
sl=np.s_[back:front,left:right]
px,pz=x[:,sl[1]],z[sl[0],:]
north_pool=np.hypot((px-4.4+.21*(pz-77.))*.79,pz-77.4)-8.7
deep_pool=np.hypot((px+6.6+.24*(pz-86.))*.956,(pz-87.4)*1.07)-11.77
south_bay=np.hypot((px-3.-.51*(pz-101.))*1.147,(pz-100.)*.673)-8.92
banks=np.minimum(np.minimum(north_pool,deep_pool),south_bay)
bars=.97*mid[sl]+1.83*low[sl]+.332*small[sl]+.147*grit[sl]
riverbed=bank[sl]-2.77-.33*np.sin(.28*pz)-.18*small[sl]-.11*grit[sl]
mudflat=np.minimum(banks+bars,riverbed-.65*np.abs(low[sl]))
shore=margin[sl]
deposit=.429+.159*mid[sl]+.143*low[sl]+.045*small[sl]+.023*grit[sl]
bar=mix(-.93,deposit,smooth(-1.89,.88,mudflat))
bar+=smooth(1.,11.,mudflat)*(.22+.194*mid[sl]+.57*low[sl])
bar=np.minimum(bar,.49+.028*small[sl]+smooth(.3,-4.,shore)*.97)
floor=height[sl]
height[sl]=np.maximum(floor,bar)
margin[sl]=np.maximum(shore,mudflat)
del floor,bar,mudflat,deposit,shore,riverbed,bars,banks,north_pool,deep_pool,south_bay
# Broad alluvial approaches. A crossing over a narrow stream must not end
# in an abrupt rise into the ridgeline a couple of steps beyond either bank.
for _,ax,az,bx,bz,ford_link in world['crossings']:
    mid_x,mid_z=(ax+bx)*.5,(az+bz)*.5
    left,right=np.searchsorted(axis,[mid_x-88,mid_x+88])
    back,front=np.searchsorted(axis,[mid_z-88,mid_z+88])
    sl=np.s_[back:front,left:right]
    dx=np.maximum(np.abs(x[:,sl[1]]-mid_x)-(bx-ax)*.5,0.)
    dz=np.maximum(np.abs(z[sl[0],:]-mid_z)-(bz-az)*.5,0.)
    if ax==bx: dx=dx*1.523
    else: dz=dz*1.523
    river_distance=np.hypot(dx,dz)
    hill=river_distance+smooth(.71,21.,river_distance)*(1.2*mid[sl]+2.3*low[sl]+.27*small[sl])
    lowland=(.46 if ford_link else .68)+.186*hill+.048*grit[sl]
    weight=smooth(69.,26.,hill)*smooth(.74,1.74,margin[sl])
    height[sl]=mix(height[sl],np.minimum(height[sl],lowland),weight)

def terrace(site):
    # Let a level town plot open into a shallow apron before meeting the
    # harder slopes. Cap the rise by distance, not a fraction of cliff height.
    px,pz=site["x"],site["z"]
    left,right=np.searchsorted(axis,[px-41,px+41])
    back,front=np.searchsorted(axis,[pz-40,pz+40])
    sl=np.s_[back:front,left:right]
    dx=np.maximum(0.,np.abs(x[:,sl[1]]-px)-site["w"])
    dz=np.maximum(0.,np.abs(z[sl[0],:]-pz)-site["d"])
    distance=np.hypot(dx,dz)
    curve=distance+smooth(.447,9.,distance)*(.989*mid[sl]+.461*small[sl]+1.304*low[sl])
    fade=smooth(32.,13.,curve)*smooth(-.31,1.24,margin[sl])
    d=np.maximum(.0,curve-.27)
    rise=.145*d+.0249*d*d
    delta=height[sl]-site["y"]
    cap=rise*np.tanh(delta/(rise+.0001))
    floor=site["y"]+cap+.052*grit[sl]*smooth(.43,3.,d)
    height[sl]=mix(height[sl],floor,fade)

for site in foundations: terrace(site)
for site in sites[:-1]:
    distance = np.maximum(abs(x-site["x"])-site["w"],abs(z-site["z"])-site["d"])
    height = mix(height,site["y"],smooth(4.5,.15,distance))
print("Trails",flush=True)
road = []
main = path([*world["roads"][0],(-166,-5),(-155,-5),(-141,-5),(-112,-14),(-85,2),(-67,-1),(-49,4),(-33,2),(-25,-.9),(-11,.6),(-4,0),
             (4,0),(13,-1.4),(22,.8),(31,.6),(39,-5),(39,-13),
             (33,-19),(36,-22),(41,-25),(38,-29),(34,-31),(37,-35)] +
            [(float(gate(t)),t) for t in range(-38,-89,-3)] +
            [(43,-97),(52,-105),(61,-116),(84,-154),(135,-210),(140,-330)], True)
spur = path([(-34,2),(-36,7),(-30,13),(-19,16),(-17,24),(-9,26),(-4,26),(6,24),(11,19),(15,13),(26,10),(31,.6)])
links = [ [(23.6,1.0),(23.6,-2.65),(23.6,-4.84)], [(39,-5),(43,-4),(44,-4)], [(16,12.6),(17,14.4)],
          [(-21,0),(-21,2.6)], [(-47,4),(-51,-3),(-50,-10.25)] ]
for branch in links:
    spur = np.minimum(spur,path(branch))
print("High roads",flush=True)
for branch in world['roads'][1:]:
    main = np.minimum(main,path(branch,grade_route=True))
for d in world['districts']:
    gate_x,gate_z = d["x"],d["z"]+6
    for name,px,pz in [d['grain'],d['craft']]:
        side = np.sign(px-gate_x)
        middle_x = gate_x+side*9
        branch = [(gate_x,gate_z),(middle_x,gate_z+1),
                  (px-7*side,pz+6),(px,pz+6)]
        if d["id"]==12 and name==d["grain"][0]:
            branch=[(gate_x,gate_z),(-118,-12),(-117,-4),(-116,0),(px,pz+6)]
        spur = np.minimum(spur,path(branch,grade_route=True))
for px,pz in ports[:15]:
    spur = np.minimum(spur,path([(px,pz+1),(px,pz-2.2)]))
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
# Keep the central valley unchanged. The outer meadows are tended ground,
# with a level clearing for pitching tents, notches for roads and soft edges.
meadow_cover=np.zeros_like(height)
for area in world['grazing']:
    for name,px,pz,kind,owner in area['sites']:
        if max(abs(px),abs(pz))<70: continue
        a=np.searchsorted(axis,px)
        b=np.searchsorted(axis,pz)
        sl=np.s_[b-128:b+129,a-128:a+129]
        dx=x[:,sl[1]]-px
        dz=z[sl[0],:]-pz
        bounds=np.maximum(abs(dx+px),abs(dz+pz))
        radius=np.hypot(dx/1.21,dz)
        level=np.clip(height[b,a],.70,3.88)
        clearing=smooth(16.,6.,radius+.63*warp[sl])*smooth(2.,6.,margin[sl])
        clearing*=smooth(1.,2.8,track[sl])*smooth(66.,74.,bounds)
        turf=level+.008*dx+.024*small[sl]+.026*mid[sl]+.025*grit[sl]
        height[sl]=mix(height[sl],turf,clearing)
        meadow_cover[sl]=np.maximum(meadow_cover[sl],clearing)
# The deck and fords tie back to level shoulders on each bank.
for name,ax,az,bx,bz,ford_link in world['crossings']:
    along,cross = ((abs(x-(ax+bx)*.5),abs(z-az)) if az==bz else
                   (abs(z-(az+bz)*.5),abs(x-ax)))
    span = (bx-ax+bz-az)*.5
    patch = smooth(span+5.,span-1.,along)*smooth(4.,1.22,cross)
    if ford_link:
        level = mix(-.09,.43,smooth(-.5,1.6,margin))
    else:
        level = mix(-1.,.65,smooth(-1.,1.15,margin))
    height = mix(height,level,patch)
# Re-seat the foundations after grading the approach roads.
for site in foundations: terrace(site)
for s in sites[:-1]+foundations:
    dist = np.maximum(abs(x-s["x"])-s["w"], abs(z-s["z"])-s["d"])
    height = mix(height,s["y"],smooth(.88,0.,dist))
for s in foundations:
    porch = np.hypot((x-s["x"])*.88,z-s["z"]-5.5)
    height = mix(height,s["y"]+.028*grit,smooth(7.,2.7,porch)*smooth(0.,1.2,z-s["z"]-s["d"]))
print("Biome and occlusion",flush=True)
dz,dx = np.gradient(height,axis,axis)
incline = np.hypot(dz,dx)
# Ambient occlusion from the height of shelter along four axes at five scales.
occlusion = np.zeros_like(height)
for r in (2,5,13,32,72):
    horizon = sum(np.roll(height,i,ax) for i in (-r,r) for ax in (0,1))*.25
    occlusion += sat((horizon-height)/(r*STEP))
cover = sat(.50+.24*coarse+.24*low+.14*warp+.09*grit+.34*smooth(7,1,margin))
dry = smooth(112,274,-x)*smooth(-120,75,z)*smooth(3.,19.,wetlands)
cover = sat(cover-.29*dry+.12*smooth(119,257,x)+.09*smooth(-104,-182,z))
cover = mix(cover,.68+.12*coarse+.08*mid+.085*warp+.074*grit,.82*meadow_cover)
rock = smooth(.28,.98,incline+.14*warp+.08*grit + smooth(3,9,height)*.45)
rock = np.maximum(rock, smooth(.94,.25,margin+.32*warp))
snow = smooth(6.6,10.7,height+1.9*warp+grit-.98*dz-1.1*incline)
alpine = smooth(2.3,6.7,height)*smooth(-13,-30,z)
dirt = smooth(1.03,.40,track*(1+.55*alpine)+.16*small+.14*grit)
dirt *= 1.-.15*alpine
# Foot traffic is a mark in the albedo layer only. Never route a cavalry
# column through a doorway, the potter's yard, or the strip between crops.
def yard(kind,px,pz,scale,local=False):
    ix = slice(*np.searchsorted(axis,[px-8.,px+8.]))
    iz = slice(*np.searchsorted(axis,[pz-8.,pz+8.]))
    area=np.s_[iz,ix]
    u,v = (x[:,ix]-px)/scale,(z[iz,:]-pz)/scale
    edge_noise=.167*grit[area]+.118*small[area]
    strength=.934-.081*grit[area]-.074*mid[area]
    def walk(width,points,weight=1.):
        for (ax,az),(bx,bz) in zip(points,points[1:]):
            dx,dz=bx-ax,bz-az
            t=sat(((u-ax)*dx+(v-az)*dz)/(dx*dx+dz*dz))
            distance=np.hypot(u-ax-t*dx,v-az-t*dz)
            worn=smooth(width+.373,width*.43,distance+edge_noise)*strength*weight
            np.maximum(dirt[area],worn,out=dirt[area])
    if kind=="city":
        gate=-4. if local else 0.
        walk(.944,[(gate,5.91),(gate,4.511/scale),(gate,5.86/scale)])
        walk(.633,[(gate-1.36,6.528),(gate,6.32),(gate+1.31,6.6)],.73)
    elif kind=="grain":
        walk(.619,[(-4.63,-1.),(-2.1,-.83),(.163,-.954),(1.94,-.76),(4.538,-.886)])
        walk(.438,[(-2.923,-1.79),(-3.06,-.48),(-6.076,.126),(-6.388,1.27),(-5.86,1.808)])
        walk(.459,[(2.609,-1.666),(2.471,-.672),(5.814,-.44),(6.337,.34),(6.42,1.72),(5.778,1.817)])
        if local:
            walk(.52,[(-4.896,-5.153),(-5.123,-4.191),(-6.416,-3.752),(-6.883,-1.622),(-6.076,.126)])
        else:
            walk(.54,[(0.,5.68),(-.187,4.512),(-3.336,4.369),(-6.1,4.17),(-6.388,1.27)])
        walk(.421,[(-6.134,1.814),(-3.3,1.843),(1.84,1.7),(5.788,1.817)],.716)
    else:
        walk(1.18,[(-3.97,-.739),(-2.166,-.618),(.216,-.928),(2.677,-.712),(3.873,-.619)])
        walk(1.227,[(-3.457,-.739),(-3.238,1.16),(-2.43,2.086),(-3.271,3.578)])
        walk(.742,[(-4.249,3.934),(-2.798,3.95),(-1.28,3.553),(-.236,3.19),(1.881,3.867),(3.634,3.205)])
        walk(.954,[(-.587,2.947),(.54,2.298),(.939,.66),(.423,-.72)])
        walk(.785,[(-2.91,1.374),(-1.92,2.241),(.178,2.783),(2.585,2.378)])
        if local: walk(.56,[(-5.009,.594),(-3.833,1.456),(-2.782,1.605)])
        else: walk(.621,[(0.,5.74),(-.484,4.425),(-.236,3.19)])
for s in sites[:3]:
    yard(s["id"],s["x"],s["z"],s["scale"],True)
for d,k in zip(world["districts"],[.44,.60,.55,.59,.51],strict=True):
    yard("city",d["x"],d["z"],k)
    for name in ["grain","craft"]:
        yard(name,*d[name][1:],.82)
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
q = np.arange(-NAV,NAV+1, dtype='f')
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
for site in sites[:-1]+foundations:
    if site["id"] in ("horde", "tribe"):  # Mobile obstacle placed by the simulation.
        continue
    occupied = ((abs(q[:,None]-site["z"]) <= site["d"]+.57) &
                (abs(q[None,:]-site["x"]) <= site["w"]+.57))
    surface[occupied] = 2
surface[abs(q)>220,:] = 0
# A single isolated navigable cell in a rock basin must not accept an order.
# All banks are checked for connectivity, including the southern road.
from collections import deque
seen = np.zeros_like(surface,dtype=bool)
span_map = {}
def pair(px,pz): return pz+NAV,px+NAV
for _,ax,az,bx,bz,_ in world['crossings']+[['',-5,0,5,0,0],['',-12,26,4,26,1]]:
    span_map[pair(ax,az)] = pair(bx,bz)
    span_map[pair(bx,bz)] = pair(ax,az)
queue = deque([pair(-11,10)])
while queue:
    j,i = pos = queue.popleft()
    if seen[pos] or surface[pos]<3: continue
    seen[pos]=True
    if pos in span_map: queue.append(span_map[pos])
    for p,q in [(j+1,i),(j-1,i),(j,i+1),(j,i-1)]:
        if 0<=q<2*NAV+1 and not seen[p,q]: queue.append((p,q))
isolated = (surface>=3)&~seen
print('Inaccessible cells',np.count_nonzero(isolated),flush=True)
surface[isolated] = 0
navigation = surface | (foreign.astype('uint8')*16) | (high.astype('uint8')*32)
for _,ax,az,bx,bz,_ in world['crossings']:
    ports.extend([(ax,az),(bx,bz)])
invalid = []
for x0,z0 in ports+[(-5,0),(5,0),(-12,26),(4,26),(-11,10),(-15,6),(13,-7),(24,-3)]:
    if (navigation[z0+NAV,x0+NAV]&15)<3: invalid.append((x0,z0,navigation[z0+NAV,x0+NAV]&15))
assert not invalid, invalid
if len(sys.argv)>1: OUT=Path(sys.argv[1])
print("Compressing",flush=True)
with OUT.open('wb') as out:
    out.write(struct.pack('<4sIf',b'SHU5',N,R))
    for a in (height.astype('<f4'),biome,paths,detail,navigation):
        raw = a.tobytes()
        blob = zlib.compress(raw, 4)
        out.write(struct.pack('<II',len(raw),len(blob)))
        out.write(blob)
    out.write(np.array(road,dtype='<f4').tobytes())
print("Written",OUT,OUT.stat().st_size,'peak',height.max(),'ford',river(26))
