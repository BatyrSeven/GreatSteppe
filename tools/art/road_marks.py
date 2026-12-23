"""Register gilded dots to the actual commercial routes in the atlas.

A sparse tile index provides true point-to-segment distances without
blurring together the branches at junctions or forward-extrapolating
a short spur over the next few metres.
"""
from pathlib import Path
import hashlib
import struct
import sys
import zlib
import numpy as np

sys.dont_write_bytecode=True
from valley_data import TERRAIN, VALLEY, WORLD, packet, indices

PITCH=1.97


def road(points):
    # Match the local Catmull-Rom spans in tools/shu.py.
    q=np.array([points[0],*points,points[-1]])
    curve=[q[0]]
    for a,b,c,d in zip(q,q[1:],q[2:],q[3:]):
        t=np.linspace(0.,1.,1+max(5,int(np.linalg.norm(c-b)/.42)))[1:,None]
        curve.extend(b+.5*t*(c-a+t*(2*a-5*b+4*c-d+t*(3*(b-c)+d-a))))
    return np.array(curve)


def register(curve,labels):
    distance=np.hypot(*np.diff(curve,axis=0).T).cumsum()
    arclength=np.r_[0.,distance]
    sections=round(distance[-1]/PITCH)
    parts=np.linspace(0.,distance[-1],sections+1)
    points=np.stack([np.interp(parts,arclength,axis) for axis in curve.T],axis=1)
    for x,z in points:
        # Avoid a double dot where city approaches meet.
        if any((x-u)**2+(z-v)**2<1.72**2 for u,v in labels):
            continue
        labels.append((float(x),float(z)))


def tile_index(px,pz):
    return (int(np.floor(pz))+384)*768+int(np.floor(px))+384


def index_map(curves,labels):
    # The first 768² texels locate the list for each one-unit square.
    # Every entry following the directory encodes one segment in local
    # coordinates. Both endpoints coincide for a gold dot.
    cells={}
    def trace(x,z,u,v,radius):
        p,q,r,s=np.rint(np.array([x,z,u,v])*64.).astype(int)
        if p==r and q==s and radius<1.:
            assert np.hypot(u-x,v-z)<.023
            return
        for j in range(int(np.floor(min(z,v)-radius)),int(np.floor(max(z,v)+radius))+1):
            for i in range(int(np.floor(min(x,u)-radius)),int(np.floor(max(x,u)+radius))+1):
                key=tile_index(i,j)
                a,b=i*64-96,j*64-96
                item=(p-a,q-b,r-a,s-b)
                assert min(item)>=0 and max(item)<256, (item,x,z,u,v)
                cells.setdefault(key,[]).append(item)
    for curve in curves:
        for (x,z),(u,v) in zip(curve,curve[1:]):
            trace(x,z,u,v,.697)
    for x,z in labels:
        trace(x,z,x,z,1.376)
    raw=np.zeros((1024*768,4),dtype="u1")
    start=768*768
    maximum=0
    for key,entries in sorted(cells.items()):
        maximum=max(maximum,len(entries))
        end=start+len(entries)
        assert key<768*768 and end<=len(raw) and maximum<=64
        raw[key]=(start%256,(start//256)%256,start//65536,len(entries))
        raw[start:end]=entries
        start=end
    print("Mapped cells",len(cells),"entries",start-768*768,"longest list",maximum)
    return raw


def distances(p,raw):
    # Mirror the projection and min reductions in the terrain shader.
    base=np.floor(p).astype(int)
    idx=(base[:,1]+384)*768+base[:,0]+384
    data=raw[idx].astype(int)
    start=data[:,0]+data[:,1]*256+data[:,2]*65536
    local=p-base-.5
    line=np.full(len(p),4.)
    dot=line.copy()
    for k in range(data[:,3].max()):
        j=np.flatnonzero(data[:,3]>k)
        entries=(raw[start[j]+k].astype(float)-128.)/64.
        offset=local[j]-entries[:,:2]
        axis=entries[:,2:]-entries[:,:2]
        size=(axis**2).sum(axis=1)
        t=np.clip((offset*axis).sum(axis=1)/np.maximum(.0001,size),0.,1.)
        dist=np.hypot(*(offset-axis*t[:,None]).T)
        line[j]=np.where(size>0,np.minimum(dist,line[j]),line[j])
        dot[j]=np.where(size==0,np.minimum(dist,dot[j]),dot[j])
    return line,dot


def verify(curves,labels,raw):
    points=np.concatenate([np.linspace(c[:-1],c[1:],11).reshape(-1,2) for c in curves])
    d,_=distances(points,raw)
    _,m=distances(labels,raw)
    print("Line samples",len(d),"max",float(d.max()),"p99",float(np.percentile(d,99)),
          "outside ink",np.count_nonzero(d>.039))
    print("Marker error",float(m.max()))
    assert max(d.max(),m.max())<.012
    # Check the shoulder, including at forks. A previously interpolated
    # vector field correctly covered all the lines, but also filled gaps.
    v=np.concatenate([np.diff(c,axis=0) for c in curves])
    side=np.stack([v[:,1],-v[:,0]],axis=1)/np.hypot(*v.T)[:,None]
    centres=np.concatenate([(c[:-1]+c[1:])*.5 for c in curves])
    cloud=np.concatenate([centres+w*side for w in [-.39,-.17,.17,.39]])
    drawn,_=distances(cloud,raw)
    # Independent reference against every nearby, unquantized segment.
    exact=np.full(len(cloud),5.)
    for k in range(0,len(cloud),128):
        sl=slice(k,k+128)
        segment=cloud[sl]
        possible=np.all((centres>=segment.min(axis=0)-1.2)&
                        (centres<=segment.max(axis=0)+1.2),axis=1)
        a=v[possible]
        b=segment[:,None,:]-centres[possible]
        t=np.clip((b*a).sum(axis=2)/(a*a).sum(axis=1),-.5,.5)
        exact[sl]=np.sqrt(((b-a*t[:,:,None])**2).sum(axis=2).min(axis=1))
    print("Shoulders",len(drawn),"worst width error",float(np.abs(exact-drawn).max()))
    assert np.max(np.abs(exact-drawn))<.012


def make(output):
    with TERRAIN.open("rb") as f:
        assert f.read(4)==b"SHU5"
        f.seek(12)
        for _ in range(2): packet(f)
        paths=packet(f)
        for _ in range(2): packet(f)
        caravan=f.read()
    coordinates=np.frombuffer(caravan,"<f4").reshape((-1,2)).astype(float)
    labels=[]
    curves=[coordinates]+[road(branch) for branch in WORLD["roads"][1:]]
    for branch in curves: register(branch,labels)
    labels=np.asarray(labels)
    print("Roads",len(WORLD["roads"]),"Markers",len(labels))
    assert np.max(np.abs(labels))<380
    y,x=indices(*labels.T)
    grid=np.frombuffer(paths,"u1").reshape(3073,3073,4)
    outside=float(np.max(grid[y,x,2]))*4./255.
    print(f"Largest sampled road distance {outside:.4f}")
    assert outside<.388
    raw=index_map(curves,labels)
    verify(curves,labels,raw)
    blob=zlib.compress(raw.tobytes(),9)
    with output.open("wb") as f:
        f.write(struct.pack("<4sI",b"DOT3",len(labels)))
        f.write(hashlib.sha256(paths).digest())
        f.write(struct.pack("<II",raw.nbytes,len(blob)))
        f.write(blob)
    print(output.name,output.stat().st_size,hashlib.sha256(output.read_bytes()).hexdigest())


if __name__=="__main__":
    make(Path(sys.argv[1]) if len(sys.argv)>1 else VALLEY/"road_marks.bin")
