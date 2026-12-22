"""Coat, cuirass, helmet, face and boots shared by the mounted and standing figures."""
from math import pi,tau,cos,sin
from pathlib import Path
import sys
from random import Random
sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).parent))

from atelier import Vector, ORIGIN, UP, RIGHT, BACK, frame, rx, ry, rz, scale_tint, begin, export
from materials import COAT, CLOTH, CEDAR, STEEL, MADDER, RUG, HIDE, LAKE, FELT, WOOL
from steppe import BRASS, ROPE
from rig import Skin, bend, offset, mix, contour, strand, retain, by_height
from horse import SEAT, GRIP, HIGH_HAND, ELBOW, REINS, GAZE, FEATHER, TEAM, TRIM, LINEN, SOOT, RAW, DARK, PEWTER

SKIN = (1.,1.,1.,.87)
BEARD = (1.,1.,1.,.731)
CAP = (1.,1.,1.,.306)
BELT = "8c3e2f"
LACQUER = "2a303c"
MAIL = "939eb0"
GOLD = "ffc576"
EYES = "271d1c"
BONE = "ebe0bc"
SLEEVE = (.845,.845,.845,.452)


def visage(m,k,whiskers=True):
    n=(11,9,6,26)[k]
    with m.bind("Rider"):
        m.lathe(ORIGIN,[(.456,.081,.081),(.608,.068,.066),(.724,.065,.067)],CLOTH,SKIN,n)
        # Brow, cheekbones, lower jaw and under-chin. Face looks along +X.
        head=[(.591,.048,.037,.053),(.607,.071,.057,.047),(.626,.079,.074,.031),
              (.648,.092,.084,.026),(.679,.098,.091,.023),(.708,.101,.097,.018),
              (.729,.097,.095,.018),(.746,.103,.094,.016),(.768,.105,.09,.013),
              (.821,.101,.084,.004),(.858,.079,.071,-.004),(.879,.029,.026,.0)]
        m.lathe(ORIGIN,retain(head,k),CLOTH,SKIN,n)
        nose=[(.661,.009,.017,.117),(.674,.017,.023,.124),(.688,.021,.017,.125),
              (.71,.018,.013,.118),(.746,.009,.011,.111)]
        m.lathe(ORIGIN,nose,CLOTH,SKIN,(6,5,4,14)[k])
        for side in [-1.,1.]:
            m.egg((.111,.718,.041*side),(.011,.006,.019),CLOTH,EYES,(7,6,5,13)[k],(4,3,3,6)[k],
                  rotation=ry(-.326*side) @ rx(-.121*side))
            if k==2: continue
            m.pipe([(.116,.73,.021*side),(.11,.739,.048*side),(.081,.738,.078*side)],
                    [.004,.009,.003],CLOTH,BEARD,5)
            if k<0:
                # Lids catch the fill light. Leave a thin line of the dark eye visible.
                with m.local((.114,.716,.043*side),rotation=ry(-.363*side) @ rx(-.114*side)):
                    m.egg(ORIGIN,(.007,.007,.021),CLOTH,"f1d4b5",12,6)
                    m.egg((.006,.0,-.002*side),(.004,.006,.008),CLOTH,"402819",11,5)
                    m.egg((.009,.003,.001),(.002,.002,.002),CLOTH,1.,6,4)
                    m.pipe([(.00,.002,-.021),(.006,.007,-.008),(.006,.008,.007),(.001,.0,.021)],
                           [.001,.002,.002,.001],CLOTH,BEARD,6)
                m.egg((.131,.676,.015*side),(.011,.009,.01),CLOTH,scale_tint(SKIN,.963),9,5)
                m.egg((.133,.673,.014*side),(.005,.004,.006),CLOTH,"703935",8,4)
                m.egg((.003,.695,.091*side),(.02,.036,.014),CLOTH,SKIN,12,6)
        if k<=0:
            m.pipe([(.116,.643,-.032),(.124,.644,0.),(.116,.643,.032)],
                   [.003,.005,.003],CLOTH,"7d403b",6)
            if not whiskers: return
            for side in [-1.,1.]:
                m.pipe([(.125,.662,.002*side),(.124,.662,.022*side),(.115,.659,.039*side),
                        (.101,.646,.064*side),(.087,.64,.078*side)],
                       [.005,.011,.009,.007,.002],CLOTH,BEARD,6)
        if not whiskers: return
        beard=[(.549,.014,.014,.084),(.589,.051,.059,.075),(.618,.064,.077,.064),
               (.639,.056,.082,.052)]
        m.lathe(ORIGIN,beard,COAT,BEARD,n)
        if k<2:
            for side in [-1.,1.]:
                m.pipe([(.034,.721,side*.091),(.044,.671,side*.089),(.061,.632,.071*side),
                       (.081,.605,.041*side)],[.011,.018,.022,.019],COAT,BEARD,6)
        if k<0:
            for j in range(19):
                a=(j-9)*.169
                strand(m,(.061+.051*cos(a),.631,.072*sin(a)),
                       (.076+.048*cos(a),.597,.062*sin(a)),
                       (.084+.033*cos(a),.533+abs(a)*.03+.012*cos(j*1.732),.044*sin(a)),
                       .013,COAT,scale_tint(BEARD,.754+.24*sin(j*2.71)),5)


def helmet(m,k):
    n=(13,9,6,30)[k]
    with m.bind("Rider"):
        # Leather nape and ear guards, gilt rim, seamed cone and finial.
        with m.local((-.065,.0,0.)):
            m.lathe(ORIGIN,[(.514,.074,.136,-.034),(.686,.069,.124),(.809,.052,.103)],
                    HIDE,.552,n,hard=True)
        rows=[(.754,.119,.113,-.004),(.774,.132,.124,-.004),(.81,.136,.126,-.004),
              (.854,.121,.117,-.008),(.907,.096,.093,-.013),(.946,.058,.058,-.022),
              (.989,.028,.028,-.031),(1.018,.018,.018,-.042)]
        shape=retain(rows,k)
        m.lathe(ORIGIN,shape,STEEL,CAP,n,hard=True)
        m.lathe(ORIGIN,[(.754,.138,.124,-.002),(.777,.146,.131,.001),(.807,.141,.131)],
                STEEL,BRASS,n,hard=True)
        if k<=0:
            m.lathe(ORIGIN,[(.773,.146,.131,.002),(.795,.148,.133)],CLOTH,TEAM,n)
            for i in range(0,n,2):
                a=tau*i/n
                m.egg((.147*cos(a),.784,.134*sin(a)),(.009,.009,.008),STEEL,BRASS,6,3)
            for i in range(0,8,1 if k<0 else 2):
                a=tau*i/8.
                path=[(dx+(r+.002)*cos(a),y,(d+.002)*sin(a)) for y,r,d,dx in rows[2:]]
                m.pipe(path,.004,STEEL,BRASS,5)
            m.egg((.141,.78,0.),(.018,.041,.031),STEEL,GOLD,8,5)
            m.egg((.153,.777,0.),(.012,.024,.016),CLOTH,TEAM,7,5)
        for i in [-1,1]:
            with m.local((-.051,.571,.108*i),rotation=rz(-.073) @ rx(-.076*i)):
                m.block((0.,.108,0.),(.139,.224,.026),STEEL,MAIL,.013,taper=.868)
                if k<0:
                    for j in range(5):
                        m.block((.0,.022+.039*j,.019*i),(.126,.036,.012),STEEL,
                                scale_tint(MAIL,.613+.042*j),.005)
                    m.rod((.07,.027,.019*i),(.064,.203,.019*i),.012,.014,STEEL,GOLD)
        m.pole((-.031,.981,0.),(-.047,1.046,.0),.032,STEEL,BRASS,n,end=.013)
    with m.bind("Plume"):
        rng=Random(14651)
        for j in range((5,3,1,18)[k]):
            z=rng.uniform(-.053,.053)
            p=[(-.047,1.014,.0),(-.111,1.079+.009*sin(j),z*.421),
               (-.203,1.083+.018*sin(j),z*.79),(-.331+rng.uniform(-.045,.081),1.011+.047*sin(j),z)]
            w=(.023,.031,.042,.014)[k]
            m.pipe(p,[w*.668,w,w,w*.094],COAT,TRIM,5)


def coat(m,k,mounted):
    n=(14,10,7,28)[k]
    with m.bind("Seat"):
        # Riding coats are split above the knee. Infantry have a longer, flared skirt.
        hem=-.12 if mounted else -.222
        skirt=[(hem,.213,.264,-.048),(.021,.164,.223,-.027),(.106,.124,.186,.0),
               (.186,.118,.171,.0)]
        m.lathe(ORIGIN,skirt,CLOTH,TEAM,n)
        m.lathe(ORIGIN,[(hem,.215,.266,-.048),(hem+.021,.213,.267,-.046)],
                CLOTH,LINEN,n,hard=True)
        m.lathe(ORIGIN,[(.103,.14,.194,.0),(.164,.131,.186,.0)],HIDE,.773,n,hard=True)
        m.block((.133,.134,0.),(.024,.057,.086),STEEL,BRASS,.01)
        if k<=0:
            for r in range(1,n,2):
                a=r*tau/n
                m.egg((.137*cos(a),.135,.193*sin(a)),(.013,.016,.012),STEEL,GOLD,6,3)
    with m.bind("Chest"):
        body=[(.121,.122,.175),(.176,.133,.173),(.271,.146,.187),(.398,.159,.215),
              (.479,.153,.228),(.535,.13,.197),(.554,.094,.133)]
        m.lathe(ORIGIN,retain(body,k),CLOTH,TEAM,n)
        m.lathe(ORIGIN,[(.51,.099,.148),(.562,.098,.119),(.587,.089,.101)],CLOTH,TRIM,n)
        # Curved breastplate and bound lower edge.
        armor=[(.173,.136,.194),(.257,.153,.207),(.361,.169,.218),(.432,.168,.222),
               (.492,.144,.204)]
        m.lathe(ORIGIN,armor,STEEL,MAIL,n,hard=True)
        m.lathe(ORIGIN,[(.17,.139,.194),(.191,.14,.199)],STEEL,GOLD,n,hard=True)
        if k<2:
            for h,x,z in [(.256,.157,.208),(.329,.167,.221),(.396,.173,.224)]:
                m.lathe(ORIGIN,[(h-.011,x,z),(h+.008,x,z)],STEEL,LACQUER,n)
            for side in [-1.,1.]:
                m.pipe([(.039,.526,.171*side),(.134,.479,.123*side),
                        (.169,.401,.061*side),(.171,.352,.0)],.016,CLOTH,LINEN,6)
            m.egg((.168,.37,.0),(.019,.046,.047),STEEL,BRASS,8,5)
        if k<0:
            for j in range(3):
                for i in range(27):
                    a = tau*(i+.5*(j%2))/27.
                    r=(.153,.168,.168)[j]
                    d=(.208,.216,.225)[j]
                    with m.local((r*sin(a),.218+.071*j,d*cos(a)),rotation=ry(a)):
                        m.block((.0,.0,.0),(.033,.066,.014),STEEL,MAIL,.006)
                        m.egg((0.,.014,.008),(.005,.006,.003),STEEL,BRASS,6,3)
            for i in [-1.,1.]:
                m.pipe([(-.11,.51,i*.041),(-.094,.569,i*.121),(.04,.566,.157*i),
                        (.151,.493,.114*i)],.021,CLOTH,TRIM,8)
    # A thin return edge, gathered at the collar and tapering into rounded folds.
    with m.bind("Cloak"):
        rings=[]
        width=(21,12,7,33)[k]
        bands=(9,6,4,15)[k]
        for i in range(bands):
            t=i/(bands-1)
            row=[]
            for j in range(width*2):
                back=j<width
                v=(j if back else 2*width-1-j)/(width-1)*2.-1.
                fall=(1.-t)
                billow=.029*sin(v*7.113+t*.9)+.009*sin(v*11.3-2.*t)
                x=-.141-.455*fall+.061*v*v+billow*(.36+.776*fall)
                y=.531-.456*fall+(.037*v*v+.031*sin(5.3*v+.81))*fall
                z=v*(.177+.116*fall)+.049*sin(fall*1.83)
                row.append((x+(-.009 if back else .009),y,z))
            rings.append(row)
        dyes=[TRIM]*bands
        dyes[0]=scale_tint(TEAM,.74)
        if k<=0:
            dyes[1]="edd09a"
            dyes[-2]=scale_tint(TEAM,.86)
        m.skin(rings,CLOTH,TRIM,tones=dyes,hard=True)


def sleeve(m,k,side,standing=False):
    n=(9,7,5,15)[k]
    base=Vector((.0,.45,side*.209))
    elbow=Vector((.094,.243,side*.289))
    if standing:
        hand=Vector((.303,.264,.322)) if side>0 else Vector((.161,.211,-.343))
        elbow=Vector((.043,.21,side*.276))
    else:
        hand=(GRIP if side>0 else REINS)-SEAT
    if side>0 and k<0:
        # The couched lance passes above the horse's ears toward the opposing shield.
        hand=HIGH_HAND-SEAT
        elbow=ELBOW-SEAT
    group="Grip" if side>0 else "Rein"
    def weights(p):
        # Blend at the two folds of the raised sleeve. The metal cap stays on the shoulder.
        if p.z<.338 and p.y<SEAT.y+.565:
            return mix("Chest","UpperArm",(p.z-.254)/.084)
        return mix("UpperArm","Forearm",(p.y-ELBOW.y+.048)/.096)
    with m.bind(weights if side>0 and k<0 else "Chest"):
        points=[base+Vector((-.04,.038,-.043*side)),base,base.lerp(elbow,.4),
                elbow,elbow.lerp(hand,.24),elbow.lerp(hand,.691),hand]
        m.pipe(points,[.068,.095,.086,.079,.07,.063,.039],CLOTH,SLEEVE,n)
        m.egg((.0,.451,.217*side),(.127,.096,.103),STEEL,MAIL,n,(6,5,3,11)[k],rz(.061))
        if k<2:
            with m.local((.015,.449,.214*side),rotation=rx(-side*.356)):
                m.lathe(ORIGIN,[(-.053,.128,.114),(-.021,.13,.107)],STEEL,GOLD,n)
                if k<=0:
                    m.lathe(ORIGIN,[(-.11,.124,.098),(-.06,.136,.111)],STEEL,MAIL,n)
            m.pole(elbow.lerp(hand,.298),elbow.lerp(hand,.879),.077,HIDE,.651,n,end=.054)
            for h in [.34,.773]:
                m.pole(elbow.lerp(hand,h),elbow.lerp(hand,h+.083),.083-.021*h,
                       STEEL,BRASS,n,end=.083-.021*h)
        if k<0:
            for h in [.387,.55,.701]:
                p=base.lerp(elbow,h)
                m.egg(p,(.096,.036,.101),CLOTH,TEAM,13,7,rotation=rz(.197))
            m.pipe([elbow.lerp(hand,t)+Vector((0.,h,0.)) for t,h in [(.32,.076),(.49,.071),(.853,.06)]],
                   .02,STEEL,MAIL,7)
    with m.bind(group):
        m.egg(hand,(.057,.058,.047),HIDE,.744,n,5)
        if k<=0:
            for i in range(4):
                x,y,z=hand
                y+=.021*(i-1.5)
                m.egg((x+.039 if k>=0 or side<0 else x+.015*(i-1.5),y if k>=0 or side<0 else hand.y-.042,z+.007*side),(.029,.014,.034),HIDE,.804,7,4)
            m.egg(hand+Vector((.022,.037,-.033*side)),(.042,.021,.027),HIDE,.803,7,4,rz(.507))


def boot(m,k,ankle,side,stirrup=True):
    n=(10,8,5,16)[k]
    with m.local(ankle):
        rows=[(-.082,.12,.057,.066),(-.059,.13,.061,.073),(-.031,.127,.058,.069),
              (.016,.073,.053,.0),(.111,.066,.057,.014),(.247,.083,.069,.062),
              (.291,.082,.071,.072)]
        rows=retain(rows,k)
        m.lathe(ORIGIN,rows,HIDE,.419,n,hard=True)
        if k<2:
            m.lathe(ORIGIN,[(-.08,.124,.061,.066),(-.061,.131,.063,.07)],HIDE,.213,n)
            m.lathe(ORIGIN,[(.239,.089,.072,.056),(.281,.089,.076,.069)],HIDE,.814,n)
            if k<=0:
                m.pole((.139,-.041,0.),(.191,.004,.0),.049,HIDE,.464,8,end=.009)
                m.lathe(ORIGIN,[(.243,.091,.073,.056),(.254,.09,.074,.06)],STEEL,BRASS,n)
        if stirrup:
            m.block((.082,-.084,0.),(.064,.023,.147),STEEL,.773)
            if k<2:
                m.pipe([(.085,-.084,-.076*side),(.077,.021,-.081*side),(.06,.093,.0),
                        (.077,.021,.081*side),(.085,-.084,.076*side)],.011,STEEL,BRASS,7)


def riding_legs(m,k):
    for s in [-1.,1.]:
        weights=by_height([(SEAT.y-.413,"Trunk"),(SEAT.y-.105,"Seat")])
        with m.bind(weights):
            hip=(.004,.073,.139*s)
            knee=(.311,-.268,.342*s)
            ankle=(.079,-.637,.402*s)
            m.pipe([hip,(.154,-.078,.303*s),knee,(.204,-.42,.391*s),ankle],
                   [.103,.109,.101,.076,.048],CLOTH,SLEEVE,(10,7,5,18)[k])
            if k<=0:
                m.egg(knee,(.084,.107,.084),HIDE,.661,9,5)
        with m.bind("Trunk"):
            if k<2:
                m.pipe([(.0,-.041,.265*s),(.166,-.184,.379*s),(.15,-.331,.441*s),
                        (.144,-.541,.403*s)],.018,HIDE,.55,6)
            boot(m,k,ankle,s)


def body(m,k,mounted=True):
    coat(m,k,mounted)
    for side in [-1.,1.]: sleeve(m,k,side,not mounted)
    visage(m,k)
    helmet(m,k)
    if mounted: riding_legs(m,k)
