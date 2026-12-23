"""Check that each root or stone meets the terrain at its actual map transform.

Reads the Blender GLBs (single indexed surface) and the packed Godot placements.
Run with Python and NumPy. Measure in map units with fixed, undeformed vertices.
"""
import hashlib
import json
import struct
import sys
import argparse
from pathlib import Path
import numpy as np
sys.dont_write_bytecode=True
from valley_data import VALLEY, TARGET, terrain, lattice, packet, BANDS, indices, altitude


def geometry(name):
    data=(VALLEY/"art"/"workshop"/(name+".glb")).read_bytes()
    size=struct.unpack_from("<I",data,12)[0]
    doc=json.loads(data[20:20+size])
    start=28+size

    def read(idx):
        acc=doc["accessors"][idx]
        view=doc["bufferViews"][acc["bufferView"]]
        base=start+view.get("byteOffset",0)+acc.get("byteOffset",0)
        dtype={5121:"u1",5123:"<u2",5125:"<u4",5126:"<f4"}[acc["componentType"]]
        n={"VEC3":3,"SCALAR":1}[acc["type"]]
        stride=view.get("byteStride",np.dtype(dtype).itemsize*n)
        return np.ndarray((acc["count"],n),dtype,data,offset=base,strides=(stride,np.dtype(dtype).itemsize))

    print(name,hashlib.sha256(data).hexdigest())
    return {m["name"]:(read(p["attributes"]["POSITION"]),read(p["indices"]).reshape(-1,3))
            for m in doc["meshes"] for p in m["primitives"]}


def pieces(raw,tri):
    # Weld UV seams only to measure connected parts. Keep the original positions.
    xyz,ids=np.unique(raw,axis=0,return_inverse=True)
    faces=ids.reshape(-1)[tri]
    # Two flared roots may share the centre of the cap at the trunk.
    # They support themselves separately, so join faces at edges, never at points.
    count=len(xyz)
    side=np.roll(faces,1,axis=1)
    pairs=np.minimum(faces,side)*count+np.maximum(faces,side)
    edge,inverse=np.unique(pairs,return_inverse=True)
    ids=inverse.reshape(faces.shape)
    labels=np.arange(len(faces))
    for _ in range(len(labels)):
        before=labels.copy()
        lo=np.full(len(edge),len(faces))
        np.minimum.at(lo,ids,labels[:,None])
        labels=lo[ids].min(axis=1)
        labels=labels[labels]
        if np.array_equal(labels,before): break
    return [xyz[np.unique(faces[labels==k])] for k in np.unique(labels)]


def instances(path):
    with path.open("rb") as f:
        magic,cells,count,_=struct.unpack("<4sIII",f.read(16))
        assert magic==b"GSF1"
        f.seek(112)
        code,n=np.frombuffer(f.read(cells*8),"<u4").reshape(-1,2).T
        data=np.frombuffer(packet(f),"<f4").reshape(count,12)
        names=np.array(BANDS)[np.repeat(code>>10,n)]
    return {k:data[k==names] for k in BANDS}


def base(h,x,z):
    # Test the support interpolation as well as the finest rendered PlaneMesh.
    # Indices (0,1,3),(1,4,3) on a 2x2 plane share the u + v = 1 diagonal.
    u,v=lattice(x),lattice(z)
    i,j=u.astype(int),v.astype(int)
    a,b=u-i,v-j
    nw,ne,sw,se=h[j,i],h[j,i+1],h[j+1,i],h[j+1,i+1]
    bilinear=(1.-b)*((1.-a)*nw+a*ne)+b*((1.-a)*sw+a*se)
    tri=np.where(a+b<=1.,nw+(ne-nw)*a+(sw-nw)*b,se+(ne-se)*(1.-b)+(sw-se)*(1.-a))
    return np.minimum(tri,bilinear)


def clearance(points,data,h):
    x,y,z=points.T
    result=[]
    for i in range(0,len(data),1024):
        batch=data[i:i+1024]
        a,b,r,u,v,w=(batch[:,j:j+1] for j in [0,2,5,3,7,11])
        bottom=base(h,u+a*x+b*z,w-b*x+a*z)
        delta=v+r*y-bottom
        result.append(delta.min(axis=1))
    return np.concatenate(result)


KINDS=("Pine","Poplar","Willow","Apple","Rush","Crag","Pebble")


def kernels(key,models):
    variants=("Near","Village","Far") if key=="Crag" else ("Near","Village")
    for lod in variants:
        all_parts=pieces(*models[key+lod])
        # Skip sheets in the crown and branches growing from the trunk.
        trunks=[part for part in all_parts if part[:,1].min()<-.05 and part[:,1].max()>.0
                and (key in ("Crag","Pebble","Rush") or len(part)>9)]
        if key in ("Crag","Pebble","Rush"):
            assert len(trunks)==len(all_parts)
        else:
            assert len(trunks)==(6 if lod=='Near' else 1), (key,lod,len(trunks))
        assert trunks
        yield lod,[part[part[:,1]<=.0] for part in trunks]


def gaps(points,data,h):
    return np.column_stack([clearance(p,data,h) for p in points])


def inspect(h,groups,models):
    failures=0
    for key in KINDS:
        for lod,cut in kernels(key,models):
            data=groups[key]
            disps=gaps(cut,data,h)
            hanging=disps>.001
            failures+=int(hanging.sum())
            peak=float(disps.max())
            row,col=np.unravel_index(disps.argmax(),disps.shape)
            print(key+lod,"bases",disps.size,"clear",int(hanging.sum()),
                  "whole",int(hanging.all(axis=1).sum()),"max",round(peak,4),
                  "@",np.round(data[row,[3,11]],3),"part",col)
    print("Unsupported bases",failures)
    return failures


def fit(h,kind,data,busy,paths):
    models=geometry("outcrops")|geometry("woods")
    for key in KINDS:
        cut=[p for _,bases in kernels(key,models) for p in bases]
        rows=np.flatnonzero(kind==BANDS.index(key))
        fresh=data[rows].copy()
        old=fresh.copy()
        score=gaps(cut,old,h).max(axis=1)
        target=-.009
        needing=int((score>target).sum())
        # Prefer rotating on the spot to moving any origin.
        # Only natural arrangements can be nudged. Keep gardens inside their walls.
        variants=[(.0,.0)]
        if key in ("Crag","Pebble"):
            variants.extend([(.13,.0),(-.13,.0),(.0,.13),(.0,-.13),
                             (.18,.18),(-.18,.18),(-.18,-.18),(.18,-.18)])
        for dx,dz in variants:
            sel=np.flatnonzero(score>target)
            if not len(sel): break
            trials=old[sel]
            if dx or dz:
                trials[:,3]+=dx
                trials[:,11]+=dz
                x,z=trials[:,3],trials[:,11]
                trials[:,7]=altitude(h,x,z)
                pix=indices(x,z)
                clear=(~busy[pix])&(paths[pix][:,1]>104)&(trials[:,7]>(-.13 if key=="Pebble" else .42))
                sel,trials=sel[clear],trials[clear]
                if not len(sel): continue
            initial=np.arctan2(trials[:,2],trials[:,0])
            length=np.hypot(trials[:,2],trials[:,0])
            for step in range(24):
                rotate=initial+step*np.pi/12.
                trials[:,0]=trials[:,10]=np.cos(rotate)*length
                trials[:,2]=np.sin(rotate)*length
                trials[:,8]=-trials[:,2]
                test=gaps(cut,trials,h).max(axis=1)
                take=test<score[sel]
                fresh[sel[take]]=trials[take]
                score[sel[take]]=test[take]
        print(key,"candidates",needing,"adjusted",int(np.any(old!=fresh,axis=1).sum()),
              "moved",int(np.any(old[:,[3,11]]!=fresh[:,[3,11]],axis=1).sum()),
              "remaining",int((score>.001).sum()),"max",round(float(score.max()),4))
        assert np.allclose(np.hypot(fresh[:,0],fresh[:,2]),np.hypot(old[:,0],old[:,2]))
        assert score.max()<=0., (key,score.max(),"revisit support")
        data[rows]=fresh


if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--check",action="store_true")
    parser.add_argument("--input",type=Path,default=TARGET,help="GSF1 placement file")
    args=parser.parse_args()
    h,_,_=terrain()
    groups=instances(args.input)
    models=geometry("outcrops")|geometry("woods")
    failed=inspect(h,groups,models)
    sys.exit(int(args.check and failed>0))
