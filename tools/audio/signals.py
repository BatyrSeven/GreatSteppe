"""Tactile map and command cues, original musical signatures and joust accents."""
import sys
sys.dont_write_bytecode=True
import numpy as np

from press import (Bank, RNG, clock, modes, grain, fit, cut, shape, add, envelope)
from strings import drum, pluck, room


HIT=[.165,2.415,4.71,7.005,9.07,11.22,13.42,15.59,17.62]
STICK=[.865,1.72,2.15,2.58,3.01]
BUCKLE=[.585,1.24,2.22,2.875,3.98,4.855,5.65]
PAPER=[.38,1.205,1.665,2.435,2.9]
RING=[.185,1.165,2.945,4.21,5.345]


def shell(k,high=False):
    t=clock(.207)
    pitch=(1.64 if high else .973)*(.891+.033*k)
    y=modes(t,[(259.,1.,.017),(429.,.69,.02),(1052.,.5,.013),(2581.,.362,.021)],pitch)
    add(y,cut("1970",STICK[k%5],.121,.009,rng_pitch(k,.84,1.17),175.,11810.),.001,.752)
    add(y,cut("0575",BUCKLE[k%7],.103,.016,.831,1510.,9916.),.012,.375)
    add(y,grain(t,130.,2977.,.009),.002,.764)
    return fit(y)


def tap(k):
    y=shell(k)
    add(y,cut("1588",.03,.23,.017,.846+.026*k,104.,4412.),.0,1.21)
    return shape(y,153.,6136.)


def rng_pitch(k,low,high):
    return low+(high-low)*((.22+.58853*k)%1.)


def seal(k):
    t=clock(.59)
    y=modes(t,[(132.,1.,.047),(189.,.73,.02),(503.,.343,.013),(601.,.262,.036)],.92+.054*k)
    add(y,cut("1588",.03,.286,.017,.59+.075*k,71.,5821.),.0,1.049)
    add(y,shell(k),.041,.417)
    return fit(y)


def canvas(k):
    return cut("1633",13.55+2.47*k,.851,.181,.923+.056*k,174.,6918.)


def vellum(k):
    return cut("2796",PAPER[k],.413,.077,.68+.064*k,289.,9850.)


def knot(k):
    return cut("3420",.33,.802,.273,.755+.091*k,132.,8172.)


def mallet(k):
    return cut("0536",HIT[k],.71,.014,.836+.052*k,62.,7919.)


def coin(k):
    t=clock(1.069)
    y=np.zeros_like(t)
    first=cut("0194",RING[k],.748,.028,.746+.051*k,272.,13619.)
    second=cut("0193",[.135,1.96,2.25,4.055,5.58][k],.432,.033,.728,1117.,12339.)
    add(y,first)
    add(y,second,.093+.027*k,.547)
    add(y,shell(k),.024,.558)
    add(y,modes(t,[(1964,.371,.054),(3287,.172,.125),(5253,.14,.03)],.983+.051*k),.093,.514)
    return fit(envelope(y))


def page(k):
    y=cut("0164",.205,.531,.185,.831+.058*k,154.,7316.)
    add(y,vellum(k),.014,.189)
    return fit(envelope(y))


def small(name,k):
    y=clock(.971)*0.
    if name=="foot":
        add(y,cut("0575",BUCKLE[k],.24,.04,.743,285.,7234.),.003,.713)
        add(y,shell(k),.12,.49)
        add(y,canvas(k),.0,.412)
        add(y,cut("0510",[1.21,2.165,3.075][k],.412,.045,.846,107.,4930.),.116,.653)
    elif name=="horse":
        add(y,knot(k),.018,.224)
        add(y,cut("0619",[2.11,7.44,9.515][k],.49,.068,.868,854.,13348.),.021,.444)
        add(y,shell(k,True),.016,.344)
        add(y,cut("1854",[17.235,36.2,40.26][k],.252,.028,.86,118.,9814.),.116,.718)
    else:
        add(y,page(k),.0,.365)
        add(y,cut("3236",[.345,1.3,2.295][k],.476,.091,1.183,336.,8483.),.178,.362)
        add(y,seal(k),.58,.668)
    return envelope(y,.001,.112)


def camp(name,k):
    y=np.zeros_like(clock(1.732))
    if name=="pack":
        add(y,knot(k),.001,.76)
        add(y,canvas(k),.27,.71)
        add(y,cut("3053",.59,.466,.212,.628,142.,4912.),.615,.412)
        add(y,seal(k),1.003,.76)
    elif name=="pitch":
        add(y,mallet(k),.009,.924)
        add(y,mallet(k+1),.257,.642)
        add(y,knot(k),.46,.43)
        add(y,canvas(k),.59,.61)
        add(y,pluck(62,k),1.056,.524)
    elif name=="build":
        for i,a in enumerate([.0,.261,.611]):
            add(y,mallet(i+k),a,[.82,.491,.724][i])
            if i>0: add(y,cut("3589",6.01,.461,.026,.612+.049*i,212.,7595.),a,.157)
        add(y,pluck(57,k),.731,.342)
        add(y,pluck(62,k),.764,.312)
    elif name=="muster":
        add(y,cut("0619",2.11+.146*k,.667,.07,.642,435.,11984.),.018,.414)
        add(y,canvas(k),.092,.226)
        add(y,drum(1.23,k),.082,.77)
        add(y,drum(.91,k),.203,.86)
        add(y,drum(1.84,k),.481,.741)
        add(y,cut("0575",BUCKLE[k],.417,.049,.675,143.,13052.),.451,.551)
    elif name=="trade":
        add(y,coin(k),.312,.639)
        add(y,cut("0619",4.485,.541,.051,.738,219.,11141.),.003,.348)
        add(y,pluck(57,k),.0,.517)
        add(y,pluck(64,k),.119,.526)
        add(y,pluck(69,k),.218,.443)
    elif name=="accord":
        add(y,vellum(k),.0,.271)
        add(y,seal(k),.197,.64)
        for i,note in enumerate((50,57,64,62)):
            add(y,pluck(note,(k+i)%4),[.172,.209,.362,.521][i],[.544,.628,.55,.87][i])
    return room(envelope(y,.001,.317),.189)


def clash(name,k):
    y=np.zeros_like(clock(dict(rush=1.716,swing=.541,clash=1.753,drop=.893)[name]))
    if name=="rush":
        charge=cut("1849",[.685,1.54,2.2][k],1.453,.366,1.012+.048*k,115.,7263.)
        add(y,charge,.038,.72)
        add(y,cut("0575",BUCKLE[k],.651,.046,.78,413.,11731.),.161,.243)
        add(y,canvas(k),.0,.266)
        add(y,cut("1543",.192,.5,.154,.923,142.,6147.),.05,.501)
        return envelope(y,.049,.389)
    if name=="swing":
        add(y,cut("1797",.25,.397,.198,.713+.049*k,80.,10353.),.0,.757)
        add(y,cut("0129",.29,.328,.157,.776,609.,9517.),.053,.167)
        return envelope(y,.003,.232)
    if name=="drop":
        add(y,shell(k),.0,.521)
        add(y,mallet(k),.016,.69)
        add(y,cut("0510",2.165,.492,.05,.731,165.,9148.),.011,.543)
        add(y,shell(k+1),.224,.327)
        add(y,shell(k+3),.358,.093)
        return room(envelope(y,.001,.239),.153)
    t=clock(1.22)
    wood=mallet(k)
    steel=cut("3589",6.01,.59,.014,.382+.035*k,156.,7821.)
    spark=cut("0129",.29,.671,.061,.65+.049*k,315.,11700.)
    rim=modes(t,[(424.,.9,.271),(603.,.671,.181),(917.,.541,.268),(1117.,.43,.319),
                 (1481.,.26,.271),(1786.,.358,.476),(3458.,.157,.195)],.898+.081*k)
    add(y,drum(.88,k),.0,1.37)
    add(y,wood,.0,1.49)
    add(y,steel,.0,.581)
    add(y,spark,.009,.66)
    add(y,rim,.012,.231)
    add(y,cut("0619",2.11,.615,.045,.551,159.,7349.),.054,.455)
    return room(envelope(np.tanh(y),.00054,.421),.36,1.12)


THEMES={
    "season": [(0.,50),(.031,57),(.246,62)],
    "low": [(0.,48),(.039,51),(.151,45)],
    "danger": [(0.,45),(.021,50),(.195,48),(.476,43)],
    "victory": [(0.,50),(.026,57),(.149,62),(.296,64),(.493,66),(.524,57),(.819,69),(.85,62)],
    "defeat": [(0.,50),(.031,55),(.282,53),(.497,50),(.683,45),(.751,43)],
}


def emblem(name,k):
    t=THEMES[name]
    y=np.zeros_like(clock(t[-1][0]+1.08))
    for j,(at,note) in enumerate(t):
        level=RNG.uniform(.52,.86)
        if j==len(t)-1: level=.97
        if name in ("low","danger","defeat"):
            add(y,pluck(note,(j+k)%4,.63),at,level*.69)
        else:
            add(y,pluck(note,(j+k)%4),at,level)
    if name!="season":
        add(y,drum(.896,k),.006,.93)
        if name=="victory":
            add(y,drum(1.25,k),.137,.486)
            add(y,drum(1.,k),.491,.772)
        if name in ("defeat","danger"):
            add(y,drum(.869,k+2),t[-1][0],.883)
            add(y,cut("0129",.29,.852,.152,.54,171.,7168.),.031,.283)
    else:
        add(y,page(k),.018,.45)
    return room(envelope(y,.001,.311),.31 if name in ("defeat","victory") else .183,.86)


def make():
    bank=Bank("signals")
    for key,count,model in [("tap",6,tap),("page",4,page),("coin",5,coin)]:
        for k in range(count): bank.take(key,model(k))
    for key in ["horse","foot","save"]:
        for k in range(3): bank.take(key,small(key,k))
    for key in ("pack","pitch","muster","build","accord","trade"):
        for k in range(3): bank.take(key,camp(key,k))
    for key in ("rush","swing","clash","drop"):
        for k in range(3): bank.take(key,clash(key,k),-16. if key=="clash" else -17.)
    for key in THEMES:
        for k in range(3): bank.take(key,emblem(key,k))
    bank.finish(["tools/audio/signals.py","tools/audio/strings.py","tools/audio/press.py"])


if __name__=="__main__":
    make()
