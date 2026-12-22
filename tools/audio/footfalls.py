"""Boots, horseshoes and camel pads. Six performances per surface and gait."""
import sys
sys.dont_write_bytecode=True
import numpy as np

from press import (Bank, RNG, clock, shape, modes, grain, add, cut, envelope)


HOOVES=[17.235,18.745,36.200,36.845,40.260,43.740]
TIMBER=[.350,.995,1.605,2.235,2.815,3.390]
GRAVEL=[1.210,2.165,3.075,4.035,5.005,5.84]
RIVER=[22.245,23.250,24.245,24.975,25.930,26.975]
LEAVES=[7.955,8.280,8.720,9.635,11.560,12.405]
SNOW=[2.28,3.195,4.27,4.975,5.855,6.815]
LONG=[22.180,22.565,23.145,23.445,23.920,24.360]
ROUND=[(119,1.,.042),(209,.73,.019),(311,.48,.014),(531,.32,.012),(1714,.087,.006)]
CLOP=[(279,.89,.031),(527,.62,.017),(1219,.451,.019),(2527,.27,.013),(3988,.21,.006)]
PLANK=[(102,1.,.081),(223,.85,.045),(426,.5,.032),(714,.41,.024),(927,.29,.02),(1612,.21,.01)]


def strike(foot,ground,k):
    wet=ground=="water"
    wood=ground=="timber"
    hard=ground in ("road","rock")
    hoof=foot=="rider"
    boot=foot=="guard"
    t=clock(.44 if wet or wood else .331)
    speed=RNG.uniform(.92,1.056)
    y=np.zeros_like(t)
    # Low impact and a softer release. A padded foot spreads its weight over
    # longer than the edge of a horseshoe. Leather rolls from heel to toe.
    pitch=(.89 if hoof else 1.27 if boot else .791)*speed
    add(y,modes(t,ROUND,pitch,attack=.001 if hoof else .0038),.004,.26 if boot else .44)
    add(y,grain(t,80.,490.,.021),.001,.39 if boot else .72)
    add(y,grain(t,340.,1750.,.013,attack=.003),.001,.218 if hard else .14)
    if boot:
        add(y,modes(t,ROUND,pitch*1.24),.064+.018*speed,.14)
        add(y,grain(t,240.,4687.,.03,attack=.027),.046,.23)
    elif hoof:
        add(y,cut("1854",HOOVES[k],.2,pre=.024,speed=speed,low=78,high=12200),.0,.89 if hard else .584)
        add(y,modes(t,CLOP,speed),.001,.492 if wood or hard else .203)
        add(y,modes(t,CLOP,speed*.86),.024+.006*(k%2),.154 if hard else .065)
    else:
        # Soft, broad pad. Keep the rustle behind the hiss of sand.
        add(y,grain(t,91.,1354.,.062,attack=.014),.026,.49)
        add(y,grain(t,461.,2644.,.051,attack=.031),.018,.26)
    if wood:
        add(y,cut("1845",TIMBER[k],.371,pre=.014,speed=.837*speed,low=55),.0,1.12)
        add(y,modes(t,PLANK,.94+.026*k),.002,.41)
    elif wet:
        add(y,cut("0690",RIVER[k],.45,pre=.052,speed=speed*(1.057 if boot else .863),low=194,tail=.177),.0,1.38)
        # A few drops hit after the main splash.
        for j in range(7):
            add(y,grain(t,2100.,8000.,RNG.uniform(.002,.007),attack=.00044),
                .073+.039*j+RNG.uniform(0.,.014),RNG.uniform(.029,.143))
    elif hard:
        salience=.92 if ground=="rock" else .34 if boot else .239
        add(y,cut("0510",GRAVEL[k],.269,pre=.031,speed=speed*(.93 if boot else .84),low=156),.0,salience)
        if ground=="rock":
            for i in range(3):
                add(y,modes(t,CLOP,RNG.uniform(1.375,2.3)),.024+.045*i,.113/(1.+i))
        else:
            add(y,grain(t,300.,4802.,.042,attack=.009),.052,.178)
    elif ground=="grass":
        code,index=("0854",LEAVES) if boot else ("1852",LONG)
        add(y,cut(code,index[k],.272,pre=.058,speed=.9*speed,low=274,high=9734),.003,.38 if hoof else .702)
        add(y,grain(t,730.,7030.,.057,attack=.026),.072,.107)
    else:
        # Tiny, clustered collapses under the load. Low-pass the impact before
        # adding the higher frequency crunch to keep the impression of depth.
        y=shape(y,54.,1231.)
        add(y,cut("3363",SNOW[k],.373,pre=.114,speed=1.036*speed,low=78.,high=12200.),.0,1.18)
        for j in range(32):
            p=RNG.beta(1.7,5.)*.29
            add(y,grain(t[:905],RNG.uniform(480.,1730.),RNG.uniform(2491.,9600.),.0027,attack=.00072),
                p,RNG.uniform(.018,.136))
        add(y,grain(t,247.,2049.,.065,attack=.028),.035,.235)
    return envelope(y,.00028,.04)


def make():
    bank=Bank("footfalls")
    for foot in ("rider","guard","camel"):
        for ground in ("grass","road","rock","water","timber","snow"):
            for k in range(6):
                y=strike(foot,ground,k)
                bank.take(foot+"_"+ground,y,-18.5 if ground=="snow" else -17.1)
    bank.finish(["tools/audio/footfalls.py","tools/audio/press.py"])


if __name__=="__main__":
    make()
