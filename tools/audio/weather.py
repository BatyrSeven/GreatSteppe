"""Valley air, surface wind, insects, hearth and water. One clock per material."""
import sys
sys.dont_write_bytecode=True

import numpy as np
from scipy.interpolate import CubicSpline

from press import clock, RATE, RNG, rms, shape, source, add, grain
from stems import bed, report


def level(y):
    return y/max(rms(y),1.e-9)


def gust(n,distance=1.,intensity=.6):
    count=int(n/RATE/distance)+2
    knots=np.linspace(0.,n-1,count)
    vals=RNG.uniform(.15,1.,count)
    vals=(1.-intensity)+intensity*vals
    return np.clip(CubicSpline(knots,vals)(np.arange(n)),0.,1.1)


def stereo(x,width):
    middle=x.mean(axis=1,keepdims=True)
    return middle+width*(x-middle)


def breeze(n,low,high,width=.92,pulse=.5):
    raw=RNG.normal(size=(n,2))
    return stereo(level(shape(raw,low,high,3)),width)*gust(n,2.1,pulse)[:,None]


def whorl(t,base,spread):
    # A breath along a ridge. Narrow resonances drift in and out slowly,
    # each carried by a different gust. No fixed-pitch whistle.
    stereo_noise=np.zeros((len(t),2))
    for side in (0,1):
        speed=gust(len(t),3.1,.87)
        amount=gust(len(t),1.6,.96)
        phase=2.*np.pi/RATE*np.cumsum(base+spread*speed)
        pulse=level(shape(RNG.normal(size=len(t)),1.8,17.,2))
        sound=np.sin(phase)*pulse*amount
        stereo_noise[:,side]+=sound
        stereo_noise[:,1-side]+=.44*sound
    return stereo_noise


def horizon():
    t=clock(48.72)
    wind=breeze(len(t),73,311,.49,.66)
    wind+=.823*breeze(len(t),188,786,.87)
    wind+=.241*breeze(len(t),531,2934,1.,.73)
    wind+=.103*breeze(len(t),1107,7289,1.,.39)
    wind+=.264*whorl(t,173.,59.)
    return wind


def grass():
    # The original grass is very close to the microphone. Keep its natural
    # movement but pull back the brittle top and the widest gusts.
    src=source("0908",12.,38.91,low=122,high=7532,stereo=True)
    src+=1.43*shape(src,188.,1140.)
    src=stereo(level(src),.837)
    return np.tanh(.36*src)+.124*breeze(len(src),467.,2934.,.88)


def gale():
    src=source("0146",36.8,35.4,low=119.,high=1092.)
    body=level(src)
    t=clock(len(src)/RATE)
    field=breeze(len(t),98.,585.,.54,.37)
    field+=.548*breeze(len(t),363.,1481.,1.,.94)
    field+=.229*breeze(len(t),961.,4688.,1.,.92)
    field+=.264*whorl(t,338.,131.)+.147*whorl(t,672.,187.)
    field+=.72*stereo(np.stack((body,np.roll(body,round(8.27*RATE))),axis=1),.62)
    return np.tanh(.315*field)


def water(close):
    code,start,duration=("1354",23.,22.637) if close else ("3218",7.,43.281)
    raw=source(code,start,duration,low=98.,high=13319. if close else 4612.,stereo=True)
    src=stereo(level(raw),.741 if close else .854)
    rise=gust(len(src),1.27,.308)
    sub=breeze(len(raw),108.,539.,.697,.364)
    if close:
        src=src*.96+shape(src,2187.,12000.)*.54+sub*.314
    else:
        src=src*.84+shape(src,198.,551.)*.74+sub*.735
    return np.tanh(.195*src*rise[:,None])


def embers():
    raw=source("0987",.83,33.95,low=153.,high=8583.)
    n=round(RATE*24.96)
    fire=level(stereo(np.stack((raw[:n],raw[-n:]),axis=1),.75))
    field=breeze(n,95.,273.,.46,.83)
    field+=.29*breeze(n,413.,1143.,1.,.91)
    t=clock(.25)
    for _ in range(86):
        at=RNG.uniform(.36,24.42)
        tick=grain(t,206.,RNG.uniform(895.,1741.),RNG.uniform(.013,.046),.001)
        pan=RNG.uniform(.4,.6)
        add(field,tick[:,None]*np.array([pan,1.-pan]),at,RNG.uniform(1.,4.7))
    return np.tanh(.218*fire)+field*.201


def insects():
    # Independent pulses in the sward. Keep a silent interval per voice so
    # the whole meadow does not buzz at one frequency.
    t=clock(28.323)
    mix=np.zeros((len(t),2))
    for j in range(8):
        pitch=RNG.uniform(2814.,5964.)
        at=RNG.uniform(.024,2.724)
        pan=RNG.uniform(-.86,.86)
        gap=RNG.uniform(.076,.183)
        while at<t[-1]-1.:
            count=RNG.integers(2,7)
            speed=gap*RNG.uniform(.956,1.035)
            strength=RNG.uniform(.16,.81)*(1. if j%2==1 else .71)
            x=clock(speed*.741)
            for k in range(count):
                f=pitch*RNG.uniform(.985,1.014)
                life=np.sin(np.pi*x/x[-1])**2
                tone=np.sin(2.*np.pi*(f*x+422.*x*x))
                buzz=level(shape(RNG.normal(size=len(x)),.9*f,1.14*f))
                burst=life*(.86*buzz+.31*tone)*(.81+.19*np.sin(2.*np.pi*221.*x))
                add(mix,burst[:,None]*np.sqrt([.5-.5*pan,.5+.5*pan]),at,strength)
                at+=speed
            at+=RNG.uniform(1.32,5.17)
    return mix+.045*breeze(len(t),1400.,6280.)


if __name__=="__main__":
    result={}
    for name,make,overlap in [
        ("horizon",horizon,4.431),("grass",grass,3.238),("gale",gale,2.06),
        ("river",lambda:water(False),4.792),("shallows",lambda:water(True),3.731),
        ("hearth",embers,2.193),("summer",insects,2.647)]:
        result[name+".ogg"]=bed(name,make(),overlap)
    report("ambience","weather",result)
