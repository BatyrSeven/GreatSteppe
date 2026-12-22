"""Foot guard with independent equipment sockets and alternating planted steps."""
from math import cos, sin, tau, pi, sqrt
from pathlib import Path
import sys
sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).parent))

from atelier import Vector, ORIGIN, UP, RIGHT, BACK, rx, ry, rz, scale_tint, begin, export
from materials import CLOTH, HIDE, STEEL
from rig import Skin, Rig, bend, offset, rotate_to, mid_joint, stride, mix, by_height, retain
from warrior import body, boot, TEAM, SLEEVE, MAIL, BRASS

BASE=Vector((0.,.878,.0))
LENGTH=1.364
SHIELD=BASE+Vector((.161,.211,-.343))
PIKE=BASE+Vector((.303,.264,.322))
LEGS=[("Left",-1),("Right",1)]


def joints(s):
    return (BASE+Vector((0.,0.,.109*s)),Vector((.134,.492,.118*s)),
            Vector((.012,.082,.113*s)))


def skeleton():
    rig=Rig()
    rig.add("Trunk",BASE,BASE+UP*.123)
    rig.add("Seat",BASE,BASE+UP*.161,"Trunk")
    rig.add("Chest",BASE+UP*.131,BASE+UP*.582,"Seat")
    rig.add("Rider",BASE+UP*.619,BASE+UP*.996,"Chest")
    rig.add("Grip",PIKE,PIKE+UP*.2,"Chest")
    rig.add("Rein",SHIELD,SHIELD-BACK*.165,"Chest")
    rig.add("Plume",BASE+UP*1.011,BASE+UP*1.016-RIGHT*.246,"Rider")
    rig.add("Cloak",BASE+UP*.317,BASE+UP*.19-RIGHT*.521,"Chest")
    for name,s in LEGS:
        a,b,c=joints(s)
        rig.add(name+"Thigh",a,b,"Trunk")
        rig.add(name+"Shin",b,c,name+"Thigh")
        rig.add(name+"Foot",c,c+Vector((.165,-.062,0.)),name+"Shin")
    rig.build("Guard")
    return rig


def motion(t,walking=True):
    theta=t*tau
    pace=1. if walking else 0.
    rise=-.022-.043*cos(theta*2.-.459) if walking else .007*sin(theta)
    yaw=-.173*cos(theta-.131)*pace
    sway=(.021 if walking else .01)*sin(theta+.023)
    poses=[]
    for name,s in LEGS:
        a,b,c=joints(s)
        phase=(t+.5*(s<0))%1.
        dx,lift,u=stride(phase,LENGTH,.554,.132) if walking else (.092*s,0.,0.)
        toe=-.626*sin(pi*u)*cos(pi*u)-.266*sin(pi*u)
        foot=c+Vector((dx,lift,0.))
        d1,d2=(b-a).length,(c-b).length
        poses.append((a,b,c,foot,toe,d1,d2,name))
        p=bend(BASE,ry(yaw)) @ a+BACK*sway-foot
        rise=min(rise,sqrt((d1+d2-.003)**2-p.x*p.x-p.z*p.z)-p.y)
    trunk=offset((0.,rise,sway)) @ bend(BASE,ry(yaw))
    out={"Trunk":trunk,"Seat":trunk}
    for a,b,c,foot,toe,d1,d2,name in poses:
        joint=trunk@a
        knee=mid_joint(joint,foot,d1,d2,1)
        out[name+"Thigh"]=rotate_to(a,b,joint,knee)
        out[name+"Shin"]=rotate_to(b,c,knee,foot)
        out[name+"Foot"]=offset(foot-c) @ bend(c,rz(toe))
    angle=-.117*pace+.016*sin(theta+.8)
    out["Chest"]=trunk @ bend(BASE+UP*.138,ry(-1.648*yaw) @ rz(angle))
    gaze=.193*cos(theta-.213) if not walking else .038*sin(theta)
    out["Rider"]=out["Chest"] @ bend(BASE+UP*.619,ry(.524*yaw+gaze) @ rz(-angle*.698))
    out["Cloak"]=out["Chest"] @ bend(BASE+UP*.317,rz(.526-.17*pace+.11*sin(theta+.194)))
    out["Plume"]=out["Rider"] @ bend(BASE+UP*1.011,rz(.132*sin(theta-.453)))
    out["Grip"]=out["Chest"] @ bend(PIKE,rz(-angle*.863+.047*sin(2.*theta)))
    out["Rein"]=out["Chest"] @ bend(SHIELD,rz(-angle*.619-.039*sin(2.*theta)))
    return out


def legs(m,k):
    for name,s in LEGS:
        a,b,c=joints(s)
        thigh,shin,foot=name+"Thigh",name+"Shin",name+"Foot"
        weights=by_height([(.39,shin),(.584,thigh),(.776,thigh),(.971,"Seat")])
        with m.bind(weights):
            rows=[(.316,.069,.057,.082,c.z),(.421,.09,.076,.114,c.z),
                  (.482,.101,.084,.134,c.z),(.546,.097,.082,.119,c.z),
                  (.623,.103,.091,.084,c.z),(.763,.114,.099,.047,c.z),
                  (.856,.119,.1,.023,c.z),(.961,.097,.08,.0,c.z)]
            m.lathe(ORIGIN,retain(rows,k),CLOTH,SLEEVE,(10,7,5)[k])
            if k<=0:
                m.egg(b+RIGHT*.069,(.066,.082,.077),STEEL,MAIL,9,5,rz(-.123))
        with m.bind(by_height([(.094,foot),(.16,shin)])):
            boot(m,k,c,s,False)


def author():
    mat=begin()
    rig=skeleton()
    for k,lod in enumerate(["Near","Village","Far"]):
        m=Skin()
        with m.local(BASE): body(m,k,False)
        legs(m,k)
        m.attach(rig,"Guard"+lod,(9100,4300,2110)[k],mat)
    for i in range(401): motion(i/400.)
    rig.clip("Rest",123,lambda t:motion(t,False))
    rig.clip("Pace",30,motion)
    export("infantry",True,export_animation_mode='ACTIONS',export_frame_range=False)


if __name__=="__main__": author()
