"""Share proportions, colours and pose conventions between strategic and duel figures."""
from pathlib import Path
import sys
sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).parent))
from horse import Skin, SEAT, BRASS, CEDAR, HIDE, CLOTH, TEAM, LINEN, TRIM, begin, export, rz, rx
from horse import equine, skeleton, animate
from warrior import body


def quiver(m,k):
    if k==2: return
    with m.bind("Seat"), m.local((-.296,1.573,.314),rotation=rx(.213) @ rz(.511)):
        n=(9,7,6,16)[k]
        m.lathe((0,0,0),[(-.301,.073,.049),(-.209,.081,.064),(.127,.094,.059),
                          (.217,.092,.066)],HIDE,.648,n)
        for h in [-.261,.138]:
            m.lathe((0.,0.,0.),[(h,.095,.063),(h+.041,.098,.068)],CLOTH,BRASS,n)
        for i in range((5,3,0,8)[k]):
            x=.029*((i%4)-1.5)
            z=.02*((i%3)-1.)
            high=.391+.019*(i%3)
            m.pole((x,.19,z),(x*1.6,high,z*1.56),.009,CEDAR,.791,5)
            m.pole((x*1.31,high-.076,z*1.36),(x*1.57,high,z*1.55),
                   .011,CLOTH,LINEN if i%2 else TRIM,5,end=.024)


def author(duel):
    mat=begin()
    rig=skeleton(duel)
    for k,lod in ([(-1,"Close")] if duel else [(0,"Near"),(1,"Village"),(2,"Far")]):
        m=Skin()
        equine(m,k)
        with m.local(SEAT): body(m,k)
        quiver(m,k)
        m.attach(rig,"Rider"+lod,(19452,9350,3700,52500)[k],mat)
    animate(rig,duel)
    export("champion" if duel else "riders",True,export_animation_mode="ACTIONS",export_frame_range=False)


if __name__=="__main__":
    author(False)
    author(True)
