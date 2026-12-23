"""Equipment held in the moving hand. The origin is the centre of the grip."""
from math import cos, sin, pi, tau
from pathlib import Path
import sys
sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).parent))

from atelier import Sculpt, Vector, ORIGIN, UP, rx, ry, rz, scale_tint, begin, export
from materials import CEDAR, CLOTH, HIDE, STEEL, MADDER, RUG, LAKE, COAT
from warrior import TEAM, TRIM, BRASS, MAIL, GOLD, LINEN, PEWTER, RAW


def shaft(m,k,standard):
    n=(8,6,5)[k]
    h=2.479 if standard else 1.376
    r=.034 if standard else .026
    m.pole((0.,-.869,0.),(0.,h,.0),r,CEDAR,.881,n,end=r*.738)
    m.pole((0.,h-.046,.0),(0.,h+.071,.0),r*1.469,STEEL,GOLD,n)
    if standard:
        m.lathe(ORIGIN,[(h+.027,.046),(h+.083,.089),(h+.14,.062),(h+.238,.009)],STEEL,GOLD,n)
    else:
        m.lathe(ORIGIN,[(h+.038,.037,.022),(h+.093,.052,.025),
                         (h+.324,.003,.003)],STEEL,PEWTER,n)
    if k<2:
        m.pole((0.,-.888,.0),(0.,-.752,.0),r*1.124,STEEL,MAIL,n)
        m.pole((0.,-.161,.0),(0.,.148,.0),r*1.19,HIDE,.716,n)
        for y in [.14,-.164,h-.229,h-.166]:
            m.pole((0.,y,.0),(0.,y+.027,.0),r*1.286,STEEL,BRASS,n)
        if not standard:
            for i in [-1.,1.]:
                m.pipe([(.0,h-.011,.0),(-.079,h-.088,.041*i),(-.181,h-.223,.022*i)],
                       [.041,.047,.009],CLOTH,TRIM,6)


def bow(m,k):
    n=(8,6,5)[k]
    m.pole((0.,-.121,0.),(0.,.121,0.),.026,HIDE,.739,n)
    for side in [-1.,1.]:
        with m.local(rotation=rx(pi if side<0. else .0)):
            arm=[(.0,.078,.0),(-.007,.16,0.),(-.044,.274,.0),
                 (-.134,.422,.0),(-.184,.524,.0),(-.173,.638,.0),(-.136,.717,.0)]
            m.pipe(arm,[.026,.029,.025,.024,.021,.018,.014],
                   CEDAR,.901,n)
            if k<2:
                for a,b,w in [(arm[0],arm[1],.032),(arm[-1],arm[-2],.02),
                              ((-.052,.261,.0),(-.078,.294,.0),.025)]:
                    m.pole(a,b,w,CLOTH,LINEN,6)
    m.pole((-.155,-.676,0.),(-.155,.676,0.),.005,CLOTH,"d0b285",5)
    if k==0:
        for i in [-1.,1.]:
            m.torus((.0,.103*i,.0),.031,.009,STEEL,BRASS,8,4)


def saber(m,k):
    n=(8,6,5)[k]
    m.pole((0.,-.173,0.),(0.,.119,0.),.028,HIDE,.781,n)
    m.egg((.011,-.162,.0),(.041,.053,.028),STEEL,BRASS,n,4,rz(.471))
    m.pole((-.13,.102,.0),(.13,.102,.0),.018,STEEL,BRASS,n)
    m.lathe(ORIGIN,[(.081,.039,.014),(.368,.037,.012),(.533,.031,.013,-.019),
            (.818,.029,.008,-.123),(.94,.002,.002,-.206)],STEEL,PEWTER,n,hard=True)
    if k<2:
        m.pipe([(.021,.117,.009),(.02,.355,.009),(.0,.535,.009),(-.101,.811,.006)],
               [.012,.01,.007,.006],STEEL,.561,5)


def shield(m,k):
    n=(14,10,6,32)[k]
    with m.local(rotation=rx(-.5*pi)):
        m.lathe(ORIGIN,[(.017,.296),(.034,.314),(.068,.309),(.096,.211),
                        (.112,.071)],CLOTH,TEAM,n,hard=True)
        m.lathe(ORIGIN,[(.033,.317),(.069,.318),(.082,.287),(.066,.278)],STEEL,GOLD,
                n,closed=True,hard=True)
        m.lathe(ORIGIN,[(.097,.091),(.132,.086),(.165,.051),(.178,.011)],STEEL,
                BRASS,n,hard=True)
        if k<=0:
            for j in range(12 if k<0 else 8):
                with m.local(rotation=ry(j*tau/(12 if k<0 else 8))):
                    m.egg((.0,.085,.246),(.021,.017,.022),STEEL,GOLD,6,3)
                    if k<0:
                        m.block((0.,.096,.166),(.027,.011,.094),STEEL,BRASS,.004,rotation=rx(.089))
        if k<0:
            for r in [.116,.226,.299]:
                m.torus((.0,.118-r*.119,.0),r,.006,STEEL,BRASS,28,5)
            m.rod((-.066,.021,.0),(-.06,-.05,.0),.021,.03,HIDE,.65)
            m.rod((.066,.021,.0),(.06,-.05,.0),.021,.03,HIDE,.65)
            m.rod((-.069,-.049,.0),(.069,-.049,.0),.026,.031,HIDE,.82)


def lance(m):
    m.pole((-.939,.0,.0),(1.934,.0,.0),.025,CEDAR,.971,12,end=.019)
    m.pole((-.952,.0,.0),(-.793,.0,.0),.035,STEEL,MAIL,11)
    m.pole((-.172,.0,.0),(.143,.0,.0),.039,HIDE,.734,11)
    for x in [-.915,-.806,-.187,.146,1.698,1.869]:
        m.pole((x,.0,.0),(x+.032,.0,.0),.041,STEEL,GOLD,11)
    with m.local((1.878,0.,0.),rotation=rz(-.5*pi)):
        m.lathe(ORIGIN,[(0.,.026),(.127,.03),(.131,.063,.027),(.216,.047,.02),
                (.375,.003,.004)],STEEL,PEWTER,8,hard=True)
    for j in [-1,1]:
        m.pipe([(1.841,.0,.0),(1.774,-.044,.017*j),(1.651,-.062,.047*j),
                (1.558,-.086,-.033*j),(1.413,-.039,-.079*j)],
               [.016,.032,.018,.023,.005],CLOTH,TRIM,7)


def author():
    mat=begin()
    for k,lod in enumerate(["Near","Village","Far"]):
        for key,fn in [("Standard",lambda m,k:shaft(m,k,True)),("Pike",lambda m,k:shaft(m,k,False)),
                       ("Bow",bow),("Saber",saber),("Shield",shield)]:
            m=Sculpt()
            fn(m,k)
            m.finish(key+lod,(1050,612,396)[k],mat)
    m=Sculpt()
    shield(m,-1)
    m.finish("DuelShield",3650,mat)
    m=Sculpt()
    lance(m)
    m.finish("DuelLance",1600,mat)
    export("arms")


if __name__=="__main__": author()
