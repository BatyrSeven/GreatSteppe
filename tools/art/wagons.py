"""Moving camps, timber axle and the harnessed animals. Forward along local +X."""
from math import pi, cos, sin, tau
from pathlib import Path
import sys
sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).parent))

from atelier import Sculpt, ORIGIN, UP, Vector, rx, ry, rz, begin, export
from materials import CEDAR, CLOTH, COAT, FELT, HIDE, LAKE, MADDER, RUG, STEEL
from rig import Skin
from steppe import BRASS, ROPE, yurt, chest, vessel
from caravan import shoulders, throat, face, limbs, skeleton, animations

LEVELS = ("Near","Village","Far")
POST = (-1.,.68,-.7)
WHEEL = .57


def axle(m,k):
    # Both wheels rotate about local Z. Allow 0.018 units of clearance to bridge posts.
    n = (36,20,12)[k]
    m.pole((0,0,-.929),(0,0,.929),.094,CEDAR,.647,(12,8,6)[k])
    for side in [-1.,1.]:
        with m.local((0.,0.,side*.854),rotation=rx(.5*pi*side)):
            shape=[(-.059,.526),(-.041,WHEEL),(.042,WHEEL),(.059,.529),(.048,.477),(-.05,.477)]
            m.lathe(ORIGIN,shape,CEDAR,.752,n,closed=True,hard=True,repeat=4,
                    layers=[CEDAR,STEEL,CEDAR,CEDAR,CEDAR,CEDAR],
                    tones=[.785,.406,.83,.931,.69,.77])
            m.lathe(ORIGIN,[(-.099,.091),(-.06,.129),(.048,.144),(.065,.124),(.071,.098)],
                    CEDAR,.824,(16,10,7)[k],hard=True)
            if k<2:
                m.torus((0.,.046,0.),.129,.015,STEEL,.649,12,5)
                m.pole((0.,.066,0.),(0.,.078,0.),.082,STEEL,BRASS,10,end=.061)
            count=(12,10,7)[k]
            for j in range(count):
                with m.local(rotation=ry(tau*j/count)):
                    m.rod((0.,-.013,.096),(0.,0.,.482),.053,.046,CEDAR,.979,.006 if not k else 0.)
                    if k==0:
                        m.pole((0.,.042,.516),(0.,.061,.516),.014,STEEL,.624,7)
                        m.block((0.,.0,.446),(.071,.069,.059),CEDAR,.698)
    converted=[(x,y,-z) for x,z,y in m.points]
    assert max(abs(z) for x,y,z in converted)<.935
    assert abs(min(y for x,y,z in converted)+WHEEL)<.001


def carriage(m,k):
    cut=.014 if not k else 0.
    if k:
        m.block((0.,.723,0.),(2.223,.132,1.546),CEDAR,.839)
    else:
        for i in range(-7,8):
            m.block((i*.151,.729,0.),(.148,.11,1.549),CEDAR,.941-.054*((i+8)%3),cut)
    for i in [-1.,1.]:
        m.block((0.,.634,.651*i),(2.192,.139,.136),CEDAR,.781,cut)
        m.block((0.,.788,.737*i),(2.275,.112,.083),CEDAR,.86,cut)
        m.block((0.,.564,.67*i),(.314,.34,.141),CEDAR,.689,cut)
        m.rod((.117,.613,.508*i),(2.764,1.091,.43*i),.079,.083,CEDAR,.97,cut)
        m.rod((1.057,.699,.699*i),(1.376,.844,.473*i),.071,.078,CEDAR,.891)
        # Bow bandage and a leather loop at the draw collar.
        with m.local((2.573,1.062,.435*i),rotation=rz(-1.394)):
            m.lathe(ORIGIN,[(-.088,.057),(.07,.064)],HIDE,.842,8)
            if not k:
                for y in [-.078,-.054,.038]:
                    m.torus((0.,y,0.),.061,.011,CLOTH,ROPE,8,4)
        if k<2:
            for x in [-.924,-.478,.508,.95]:
                m.rod((x,.61,.603*i),(x,.756,.731*i),.08,.096,CEDAR,.872,cut)
                m.pole((x,.794,.756*i),(x,.794,.795*i),.029,STEEL,.558,7)
            with m.local((-.78,.712,.7*i)):
                m.block((0.,.011,0.),(.094,.171,.137),HIDE,.695,cut)


def tent(m,k,royal):
    carriage(m,k)
    yurt(m,(-.028,.787,0.),.695,k,blue=royal,yaw=-pi*.5,tint=.992 if royal else .899,
         royal=True,seed=9 if royal else 5,mobile=True)
    # Folded rear step and poles lashed to the side.
    for x in [-1.011,-.952]:
        m.block((x,.874,0.),(.049,.044,1.255),CEDAR,.892)
    if k<2:
        for i in range(3):
            m.pole((-.67,.923+i*.069,.738),(.942,.895+i*.069,.687),.039,CEDAR,.891,7)
        for sign in [-1.,1.]:
            m.pole((sign*.505,.866,.732),(sign*.5,1.119,.721),.031,CLOTH,ROPE,7)
            m.rod((.863,.643,.605*sign),(.971,1.02,.605*sign),.045,.046,CEDAR,.863)
        with m.local((.91,.782,.231),.489,ry(.218)):
            chest(m,0.,0.,0.,k)
        vessel(m,.929,-.28,.126,.394,k)
    with m.local(POST):
        m.pole(ORIGIN,(0.,3.52,0.),.049,CEDAR,.795,(12,8,6)[k],end=.039)
        m.lathe(ORIGIN,[(3.438,.065),(3.529,.061),(3.581,.101),(3.716,.011)],STEEL,BRASS,10)
        if k<2:
            for h in [.113,.368,2.352,3.398]:
                m.torus((.0,h,.0),.05,.013,CLOTH,ROPE,9,4)
            m.rod((0.,.831,0.),(.512,.064,.016),.039,.046,CEDAR,.754)


def supplies(m,k):
    carriage(m,k)
    cut=.023 if k<2 else 0.
    for i in [-1.,1.]:
        for h in [.916,1.17]:
            m.block((.0,h,.688*i),(2.191,.132,.063),CEDAR,.85,cut)
        for x in [-.94,0,.94]:
            m.rod((x,.706,.712*i),(x,1.463,.724*i),.083,.091,CEDAR,.729,cut)
        m.block((i*1.052,1.092,0.),(.065,.271,1.387),CEDAR,.843,cut)
    for i in range(3):
        x=(i-1)*.692
        m.block((x,1.1,0.),(.688,.656,1.311),[RUG,FELT,MADDER][i],.948,cut,taper=.897)
        for j in [-.201,.201]:
            m.block((x+j,1.144,0.),(.067,.636,1.35),HIDE,.793,cut)
    for j in range(3):
        x=(j-1)*.623
        with m.local((x,1.591,0.),rotation=rx(pi*.5)):
            m.lathe(ORIGIN,[(-.624,.119),(-.538,.237),(-.218,.243),(.482,.224),(.603,.164)],
                    [CLOTH,RUG,LAKE][j],"efce94" if j==0 else 1.,(14,10,6)[k])
            if k<2:
                for z in [-.4,.38]: m.torus((0.,z,0.),.234,.021,HIDE,.751,11,5)
    m.block((.051,1.816,0.),(.994,.199,1.194),FELT,.955,.066,taper=.817)
    if k<2:
        for i in [-1.,1.]:
            m.pipe([(-.779,.816,.741*i),(-.674,1.443,.681*i),(-.516,1.796,.634*i),
                    (-.314,1.923,.511*i),(.299,1.922,-.516*i),(.641,1.714,-.603*i),(.767,.786,-.746*i)],
                   .018,CLOTH,ROPE,6)


def harness(m,k):
    for fn in (shoulders,throat,face,limbs): fn(m,k)
    n=(24,14,9)[k]
    for x,y,h,w in [(.047,1.114,.415,.397),(.497,1.139,.351,.342)]:
        with m.local((x,y,0.),rotation=rz(-pi*.5)):
            # Hollow, fitted collar. Only the outside is tooled.
            loop=[(-.061,h,w),(.039,h,w),(.048,h-.023,w-.018),(-.052,h-.023,w-.018)]
            m.lathe(ORIGIN,loop,HIDE,.857,n,closed=True,layers=[HIDE,HIDE,HIDE,HIDE])
            if k==0:
                m.lathe(ORIGIN,[(-.019,h+.002,w+.002),(.004,h+.002,w+.002)],CLOTH,"d8a763",n)
    for i in [-1.,1.]:
        m.pipe([(.664,1.223,.266*i),(.473,1.181,.329*i),(.148,1.098,.427*i),
               (-.298,1.128,.36*i),(-.609,1.188,.259*i)],.034,HIDE,.86,(9,7,5)[k])
        with m.local((.114,1.094,.426*i),rotation=ry(pi*.5) @ rx(pi*.5)):
            m.torus(ORIGIN,.079,.022,STEEL,BRASS,(12,9,6)[k],5)
        if k<2:
            m.pipe([(.036,1.487,0.),(.113,1.344,.316*i),(.157,1.094,.423*i)],.021,CLOTH,ROPE,7)
            m.pole((.186,1.171,.381*i),(.248,1.016,.414*i),.019,CLOTH,ROPE,7)
            m.pole((.259,1.158,.376*i),(.318,1.047,.397*i),.018,CLOTH,ROPE,7)


def author():
    mat=begin()
    for k,level in enumerate(LEVELS):
        for key,fn in [("Axle",axle),("Supply",supplies),("RoyalCart",lambda m,l:tent(m,l,True)),
                        ("ClanCart",lambda m,l:tent(m,l,False))]:
            m=Sculpt()
            fn(m,k)
            m.finish(key+level,(21000,9500,4100)[k],mat)
    export("wagons")
    mat=begin()
    rig=skeleton()
    for k,level in enumerate(LEVELS):
        m=Skin()
        harness(m,k)
        m.attach(rig,"Draught"+level,(17400,6800,2500)[k],mat)
    animations(rig)
    export("draught",True,export_animation_mode='ACTIONS',export_frame_range=False)


if __name__=="__main__":
    author()
