"""Map audit on the stored terrain grids, independent from the runtime."""
from pathlib import Path
import argparse
import json
import hashlib
import sys
sys.dont_write_bytecode=True
import numpy as np
from valley_data import terrain, packet, SITES, VALLEY, indices, altitude

parser=argparse.ArgumentParser()
parser.add_argument("--terrain",type=Path,default=VALLEY/"shu.bin")
parser.add_argument("--regions",type=Path,default=VALLEY/"regions.json")
parser.add_argument("--check",action="store_true")
parser.add_argument("--wear-only",type=Path,help="Reference terrain before a cosmetic repaint")
args=parser.parse_args()
WORLD=json.loads(args.regions.read_text(encoding="utf-8"))
h,bio,paths=terrain(args.terrain)
print("Terrain",hashlib.sha256(args.terrain.read_bytes()).hexdigest())
print("Regions",hashlib.sha256(args.regions.read_bytes().replace(b"\r\n",b"\n")).hexdigest())

def layout():
    for s in SITES:
        yield s["title"],s["x"],s["z"],s["w"],s["d"],s["y"],s["id"]
    for d in WORLD["districts"]:
        yield d["name"],d["x"],d["z"],5.4,3.96,d["h"],"city"
        for key,w,t in (("grain",5.453,3.649),("craft",4.51,3.608)):
            name,x,z=d[key]
            yield name,x,z,w,t,d["h"]+(-.2 if key=="grain" else .2),key
    for c in WORLD["clans"]:
        for px,pz in (("x","z"),("sx","sz")):
            yield c["name"],c[px],c[pz],5.41,3.84,2.75,"tribe"


def sample(road):
    points=np.asarray([road[0],*road,road[-1]])
    t=np.linspace(0.,1.,101)[:,None]
    result=[]
    for a,b,c,d in zip(points,points[1:],points[2:],points[3:]):
        step=b+.5*t*(c-a+t*(2*a-5*b+4*c-d+t*(3*(b-c)+d-a)))
        result.extend(step[:-1])
    result.append(points[-1])
    return np.asarray(result)


def survey():
    q=np.arange(3073)-1536.
    core=np.clip(q,-512.,512.)
    axis=core*.15625+(q-core)*.5
    incline=np.hypot(*np.gradient(h,axis,axis))
    print("Sites, inner trail samples, minimum distance to through road, steepest adjacent slope, approach grade")
    failures=0
    worst_lane=0.
    worst_site=0.
    for title,px,pz,w,t,y,kind in layout():
        x,z=np.meshgrid(np.arange(-w-6.,w+6.,.25),np.arange(-t-6.,t+6.,.25))
        key=indices(x+px,z+pz)
        trail=paths[key][:,:,1]/255.*4
        main=paths[key][:,:,2]/255.*4
        area=(abs(x)<w-1.)&(abs(z)<t-1.)
        clearance=np.hypot(np.maximum(abs(x)-w,0.),np.maximum(abs(z)-t,0.))
        slope=incline[key]
        limit=(clearance>0.)&(clearance<4.)
        way=(trail<.7)&limit
        hit=np.count_nonzero((trail<.78)&area)
        worst=float(np.max(slope[limit]))
        passage=float(np.max(slope[way])) if np.any(way) else 0.
        if hit: failures+=1
        worst_lane=max(worst_lane,passage)
        worst_site=max(worst_site,worst)
        print(f"{title:20} {hit:4}  {np.min(main[area]):.3f}  {worst:.3f}  {passage:.3f}")
    print("Inner trails",failures,"Max terrain rise",round(worst_site,3),"nearby lane",round(worst_lane,3))
    print("Route, samples, closest wall, max sustained grade away from crossings, coordinates, below water")
    closest=99.
    steepest=0.
    wet=0
    for i,branch in enumerate(WORLD["roads"]):
        curve=sample(branch)
        x,z=curve.T
        margin=min(float(np.min(np.maximum(abs(x-px)-w,abs(z-pz)-d)))
                   for title,px,pz,w,d,y,kind in layout())
        closest=min(closest,margin)
        travel=np.gradient(curve,axis=0)
        travel/=np.linalg.norm(travel,axis=1)[:,None]
        u,v=travel.T
        grade=abs(altitude(h,x+u*.75,z+v*.75)-altitude(h,x-u*.75,z-v*.75))/1.5
        valid=(abs(x)<335)&(abs(z)<220)
        for _,a,b,c,d,_ in WORLD["crossings"]:
            valid&=(abs(x-(a+c)*.5)>(c-a)*.5+1.75)|(abs(z-(b+d)*.5)>(d-b)*.5+1.75)
        underwater=int(np.count_nonzero(valid&(altitude(h,x,z)<.06)))
        wet+=underwater
        grade[~valid]=0.
        top=np.argmax(grade)
        steepest=max(steepest,grade[top])
        print(f"{i:2}  {len(curve):4}  {margin:6.2f}  {grade[top]:.3f}  ({x[top]:7.2f}, {z[top]:7.2f}) {underwater:4}")
    print("Closest",round(closest,3),"Steepest",round(float(steepest),3),"wet samples",wet)
    with args.terrain.open("rb") as file:
        file.seek(12)
        for _ in range(4):
            file.read(4)
            file.seek(int.from_bytes(file.read(4),"little"),1)
        nav=np.frombuffer(packet(file),"u1").reshape((673,673))&15
    blocked=[]
    total=0
    for region in WORLD["grazing"]:
        for site,px,pz,kind,owner in region["sites"]:
            total+=1
            cx,cz=px+336,pz+336
            tents=nav[cz-3:cz+4,cx-5:cx+6]
            guards=nav[cz,cx+6:cx+8]
            if not np.isin(tents,[4,6]).all() or not (guards>=3).all(): blocked.append(site)
    print("Camp clearings",total,"conflicts",blocked)
    if args.check:
        assert total==27 and not blocked
        assert failures==0 and closest>1. and wet==0
        assert worst_lane<.67 and steepest<.5
        print("Survey complete")


def verify_repaint(old):
    print("Before repaint",hashlib.sha256(old.read_bytes()).hexdigest())
    with old.open("rb") as source,args.terrain.open("rb") as target:
        assert source.read(12)==target.read(12)
        for section in ("Elevation","Biome","Routes","Grain","Navigation","Caravan"):
            if section=="Caravan":
                before,after=source.read(),target.read()
            else:
                before,after=packet(source),packet(target)
            if section!="Routes":
                assert before==after,section
                print(section,len(before),"bytes match")
                continue
            a,b=[np.frombuffer(v,"u1").reshape((3073,3073,4)) for v in [before,after]]
            edited=a[:,:,0]!=b[:,:,0]
            assert np.array_equal(a[:,:,1:],b[:,:,1:])
            assert (a[:,:,0]<=b[:,:,0]).all()
            outside=edited.copy()
            count=0
            for name,x,z,w,depth,level,kind in layout():
                if kind not in ["city","grain","craft"]: continue
                u,v=indices(x,z)
                region=np.s_[u-48:u+49,v-48:v+49]
                assert np.any(edited[region]),name
                outside[region]=False
                count+=1
            assert count==18 and not outside.any()
            print(f"Yards {count}. Wear cells changed {np.count_nonzero(edited)}")
            print("Access roads, caravan route and border bytes match")


if __name__=="__main__":
    if args.wear_only: verify_repaint(args.wear_only)
    survey()
