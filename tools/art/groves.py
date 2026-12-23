"""Bake reproducible groves, floodplain vegetation and talus into spatial cells.

Uses only Python and NumPy. Run after tools/shu.py, woods.py and outcrops.py. No random work is done at
game start. Axes and interpolation must match valley/surface.gd.
"""
from pathlib import Path
import hashlib
import struct
import zlib
import sys
import numpy as np

sys.dont_write_bytecode=True
from valley_data import (TERRAIN, VALLEY, WORLD, SITES, TARGET, terrain, indices, lattice,
                         altitude, BANDS, PINE, POPLAR, WILLOW, APPLE, SHRUB, RUSH,
                         FLOWERS, GRASS, CRAG, PEBBLE)
from roots import fit

EXTENT=(380,265)
WIDTH=(52,52,52,52,56,56,56,40,52,44)
SHADE=2048
SEED=701465


def plots():
    for s in SITES:
        yield s["x"],s["z"],s["w"],s["d"]
    for d in WORLD["districts"]:
        yield d["x"],d["z"],5.4,3.96
        for key,w,h in (("grain",5.453,3.649),("craft",4.51,3.608)):
            _,x,z=d[key]
            yield x,z,w,h
    for tribe in WORLD["clans"]:
        for a,b in (("x","z"),("sx","sz")):
            yield tribe[a],tribe[b],5.41,3.84
    for _,a,b,c,d,ford in WORLD["crossings"]+[["", -5,0,5,0,False],["",-12,26,4,26,True]]:
        yield (a+c)*.5,(b+d)*.5,(c-a)*.5+1.2,(d-b)*.5+1.3


def exclusions():
    # A conservative mask at the exact field resolution. Scatter is tested at
    # every point, including near the other end of a seasonal clan's route.
    reserve=np.zeros((3073,3073),dtype=bool)
    for x,z,w,d in plots():
        u0,u1=lattice(np.array([x-w-.62,x+w+.62]))
        v0,v1=lattice(np.array([z-d-.52,z+d+.52]))
        reserve[int(v0):int(v1)+2,int(u0):int(u1)+2]=True
    return reserve


def spaced(x,z,scale,minimum=.91):
    # One tree per occupied cell. If either neighbouring crown would engulf
    # the trunk, prefer the one that was planted first. Includes opposite edges.
    stride=1000
    key=np.floor(x+492.).astype(int)+np.floor(z+457.).astype(int)*stride
    _,order=np.unique(key,return_index=True)
    test=np.full(stride*stride,len(x),dtype=int)
    test[key[order]]=order
    survives=np.ones(len(order),bool)
    for offset in [-stride-1,-stride,-stride+1,-1,1,stride-1,stride,stride+1]:
        other=test[key[order]+offset]
        mask=other<order
        a,b=order[mask],other[mask]
        clearance=minimum*(scale[a]+scale[b])*.5
        survives[mask]&=(x[a]-x[b])**2+(z[a]-z[b])**2>clearance**2
    return order[survives]


class Scatter:
    def __init__(self):
        self.height,self.bio,self.paths=terrain()
        self.busy=exclusions()
        self.rng=np.random.default_rng(SEED)
        self.parts=[]

    def sample(self,x,z,road):
        key=indices(x,z)
        bio=self.bio[key]
        clear=(~self.busy[key])&(self.paths[key][:,1]>road)
        return clear,self.height[key],bio[:,0]/255.,bio[:,1]/255.

    def add(self,k,x,z,s):
        self.parts.append(np.column_stack(np.broadcast_arrays(k,x,z,s)))

    def clusters(self,count,repeats,radius,centre=False):
        span=(88,72) if centre else EXTENT
        p=self.rng.uniform(-np.array(span),np.array(span),(count,2))
        r=self.rng.uniform(radius*.26,radius,(count,1))
        offset=self.rng.normal(0.,1.,(count,repeats,2))
        candidates=p[:,None,:]+offset*r[:,None,:]
        return candidates.reshape((-1,2)).T

    def trees(self):
        x,z=self.clusters(13600,7,3.06)
        side_x,side_z=self.clusters(1040,6,2.63,True)
        near=[(-6.7,-3.7),(7.,4.8),(4.7,-7.8),(-12.,5.6),(-6.6,13.3),(8.,15.1),
              (30.47,-14.2),(19.1,-9.3),(13.32,19.06),(26.92,18.63)]
        loc=np.repeat(near,5,axis=0)+self.rng.normal(0.,1.,(len(near)*5,2))
        x=np.concatenate((loc[:,0],x,side_x))
        z=np.concatenate((loc[:,1],z,side_z))
        outside,h,fertile,rock=self.sample(x,z,96)
        droplet=self.rng.random(len(x))
        bank=h<1.06
        alpine=(h>3.79)|((rock>.49)&(h>2.86))
        wet=(fertile>.752)&~alpine
        chance=np.where(alpine,.12+fertile*.149,np.where(wet,.26,.016+fertile**5*.176))
        chance[bank]=.359
        chance[:len(loc)]=.687
        valid=outside&(droplet<chance)&(h>.32)&(h<7.3)&(rock<.675)
        for px,pz in [(-11,10),(13,-7),(-15,6),(24,-3)]:
            valid&=np.hypot(x-px,(z-pz-.533)*.858)>3.64
        a=self.rng.random(len(x))
        k=np.where(alpine,PINE,np.where(a<.41,POPLAR,np.where((a<.78)|bank,WILLOW,APPLE)))
        s=self.rng.uniform(.521,1.,len(x))*np.where(h>2.9,.997,.869)
        k[:len(loc)]=np.where(a[:len(loc)]<.41,POPLAR,WILLOW)
        x,z,s,k=(value[valid] for value in (x,z,s,k))
        i=spaced(x,z,s,1.161)
        self.add(k[i],x[i],z[i],s[i])

    def gardens(self):
        # Planned fruit and shade trees in the courtyards, plus an orchard
        # beside each village. Local coordinates stay clear of future annexes.
        for i,d in enumerate([SITES[0]]+WORLD["districts"]):
            size=(.6,.44,.60,.55,.59,.51)[i]
            slots=[(-4.879,1.486,.752),(4.91,1.416,.993),(4.781,2.682,.829)]
            if i==0: slots=[(-4.88,1.821,.947),(2.248,2.14,.656),(4.992,1.344,.921)]
            if i==1: slots.append((-4.263,-.029,.752))
            for j,(u,v,k) in enumerate(slots):
                a,b=d["x"]+u*size,d["z"]+v*size
                if self.paths[indices(a,b)][1]>96:
                    self.add(POPLAR if j in (0,2) else APPLE,a,b,size*k)
            for key in ("craft","grain"):
                if i==0:
                    spec=SITES[1 if key=="grain" else 2]
                    x,z=spec["x"],spec["z"]
                else: _,x,z=d[key]
                offset=(6.837 if key=="grain" else 5.918)*(1. if i%2==0 else -1.)
                for j in range(6):
                    a=x+offset+self.rng.uniform(-.227,.227)
                    b=z+(j-2.5)*1.362+self.rng.uniform(-.146,.134)
                    if self.sample(np.array([a]),np.array([b]),99)[0][0]:
                        self.add(POPLAR if j in (0,5) else APPLE,a,b,self.rng.uniform(.514,.776))


    def shore(self):
        # Sample only the littoral band, including the lakes far from the Shu.
        axis=np.arange(3073)-1536.
        strip=np.clip(axis,-512.,512.)
        axis=.15625*strip+.5*(axis-strip)
        coast=(self.height>-.56)&(self.height<.968)
        coast&=(np.abs(axis)<EXTENT[0])&(np.abs(axis[:,None])<EXTENT[1])
        b,a=np.nonzero(coast)
        prob=(np.where(abs(axis[a])<80.,.15625,.5)*np.where(abs(axis[b])<80.,.15625,.5))
        sel=self.rng.random(len(a))<prob*1.18
        n=int(sel.sum())
        x,z=(axis[data[sel]]+self.rng.uniform(-.144,.144,n) for data in (a,b))
        outside,h,fertile,rock=self.sample(x,z,87)
        # Break long bands into pockets instead of placing a fence along the water.
        curl=np.sin(x*.671+z*1.07)+.62*np.cos(z*.47-x*.33)+.49*np.sin(z*1.1-x*1.411)
        reeds=(h>-.139)&(curl>.267)&(h<.563)
        s=self.rng.uniform(.396,.983,n)*np.where(reeds,1.,.659)
        valid=outside&(h>np.where(reeds,-.16,-.289*s))&(h<.667)
        self.add(np.where(reeds[valid],RUSH,PEBBLE),x[valid],z[valid],s[valid])

    def undergrowth(self):
        for tier,n in enumerate([26600,2150]):
            x,z=self.clusters(n,11,1.695,centre=bool(tier))
            outside,h,green,rock=self.sample(x,z,69)
            curve=.5+.5*np.sin(x*.251+np.sin(z*.25)*1.25)
            depth=self.rng.random(len(x))
            flowers=(green>.541)&(curve>.564)&(h<4.271)
            sage=(depth<.054)&(green>.39)
            k=np.where(sage,SHRUB,np.where(flowers&(depth<.617),FLOWERS,GRASS))
            size=self.rng.uniform(.48,1.103,len(x))*np.where(k==GRASS,.722,np.where(k==SHRUB,.878,1.))
            valid=outside&(h>.174)&(rock<.48)&(h<6.819)&(green>.176)
            self.add(k[valid],x[valid],z[valid],size[valid])

    def boulders(self):
        x,z=self.clusters(12108,4,1.438)
        outside,h,green,rock=self.sample(x,z,104)
        cliff=rock>.487
        chance=np.where(cliff,.841,.177)
        valid=outside&(h>.42)&(self.rng.random(len(x))<chance)&(rock<.997)&(h<10.7)
        for px,pz in [(-11,10),(13,-7)]: valid&=np.hypot(x-px,z-pz)>3.1
        s=self.rng.uniform(.319,1.071,len(x))*np.where(cliff,.847,.51)
        self.add(CRAG,x[valid],z[valid],s[valid])

    def write(self,output):
        self.trees()
        wild=sum(len(group) for group in self.parts)
        self.gardens()
        planted=sum(len(group) for group in self.parts)
        self.shore()
        self.undergrowth()
        self.boulders()
        kind,x,z,k=np.concatenate(self.parts,axis=0).T
        kind=kind.astype(int)
        assert abs(x).max()<486. and abs(z).max()<407.
        y=altitude(self.height,x,z)
        n=len(kind)
        angle=self.rng.uniform(0.,2.*np.pi,n)
        height=k*self.rng.uniform(.853,1.179,n)
        # Transform3D 3x4 row-major, no instance colour buffer. The shader
        # derives colour and wind phase from the pivot for consistency across LODs.
        data=np.zeros((n,12),"<f4")
        data[:,0]=data[:,10]=np.cos(angle)*k
        data[:,2]=np.sin(angle)*k
        data[:,8]=-data[:,2]
        data[:,5]=height
        data[:,3],data[:,7],data[:,11]=x,y,z
        fit(self.height,kind,data,self.busy,self.paths)
        assert np.isfinite(data).all()
        # A rounded cobble can be in contact with a cliff and still appear
        # suspended. Leave the steep cuts bare, with visible stone bedding.
        x,z=data[:,3].astype(float),data[:,11].astype(float)
        lo=(kind==RUSH)|(kind==PEBBLE)
        keep=np.ones(n,dtype=bool)
        u,v=x[lo],z[lo]
        dx=altitude(self.height,u+.18,v)-altitude(self.height,u-.18,v)
        dz=altitude(self.height,u,v+.18)-altitude(self.height,u,v-.18)
        keep[lo]=np.hypot(dx,dz)<.36*np.where(kind[lo]==RUSH,.96,.779)
        print("Excluded from steep banks",n-int(keep.sum()))
        # Preserve the planned shade trees. Random massing used to plant an
        # extra willow and poplar in the same row as the four Sarybulak apples.
        # Cull after assigning transforms to keep all other trees unchanged.
        crown=np.asarray([1.12,.59,1.52,1.016])[kind[:planted]]*k[:planted]
        for j in range(wild,planted):
            space=np.square(x[:wild]-x[j])+np.square(z[:wild]-z[j])
            keep[:wild]&=space>np.square(crown[:wild]+crown[j]+.068)
        print("Excluded from gardens",int((~keep[:wild]).sum()),"planned trees",planted-wild)
        x,z,kind,k,data=(a[keep] for a in (x,z,kind,k,data))
        n=len(data)
        dimensions=np.asarray(WIDTH)[kind]
        cells=(np.floor(x/dimensions).astype(int)+16+(np.floor(z/dimensions).astype(int)+16)*32)
        group=cells+kind*1024
        order=np.argsort(group,kind="stable")
        keys,start,counts=np.unique(group[order],return_index=True,return_counts=True)
        print("Instances",n,"cells",len(keys))
        for i,title in enumerate(BANDS):
            num=np.count_nonzero(kind==i)
            assert num>80, (title,num)
            print(title,num,"batches",np.count_nonzero(keys//1024==i))
        shade=self.contact(x,z,k,kind)
        with output.open("wb") as f:
            f.write(struct.pack("<4sIII",b"GSF1",len(keys),n,SHADE))
            f.write(hashlib.sha256(TERRAIN.read_bytes()).digest())
            for src in ("sites.json","regions.json"):
                f.write(hashlib.sha256((VALLEY/src).read_bytes().replace(b"\r\n",b"\n")).digest())
            for key,a,count in zip(keys,start,counts):
                f.write(struct.pack("<II",key,count))
            for raw in [data[order].tobytes(),shade.tobytes()]:
                blob=zlib.compress(raw,6)
                f.write(struct.pack("<II",len(raw),len(blob)))
                f.write(blob)
        print(output.name,output.stat().st_size,hashlib.sha256(output.read_bytes()).hexdigest())

    @staticmethod
    def contact(x,z,k,kind):
        # Soft contact shadow for foliage and stones in world space. The same
        # coverage also gives the renderer a distant woodland trace at atlas zoom.
        shade=np.zeros((SHADE,SHADE),dtype="f")
        valid=(kind<=SHRUB)|(kind==CRAG)|(kind==PEBBLE)
        width=(k[valid]*np.asarray((1.596,1.134,1.903,1.674,.812,0.,0.,0.,1.088,.83))[kind[valid]])
        x=x[valid]*2.+SHADE*.5-.5
        z=z[valid]*2.+SHADE*.5-.5
        strength=np.where(kind[valid]<4,.934,.581)
        r=np.maximum(width*2.,.865)
        ix,iz=np.rint(x).astype(int),np.rint(z).astype(int)
        assert r.max()<5.5
        for a in range(-5,6):
            for b in range(-5,6):
                d2=((ix+a-x)**2+(iz+b-z)**2)/r**2
                mask=d2<1.
                amount=(1.-d2[mask])**2*strength[mask]
                np.maximum.at(shade,(iz[mask]+b,ix[mask]+a),amount)
        return np.rint(shade*255.).astype("u1")


if __name__=="__main__":
    Scatter().write(Path(sys.argv[1]) if len(sys.argv)>1 else TARGET)
