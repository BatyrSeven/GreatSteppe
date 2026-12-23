"""Original plucked-string, skin and room models for the campaign.
All notes are excited in code. The soundboard is a bank of parallel resonances.
"""
from functools import lru_cache
import numpy as np
from scipy import signal

from press import (RATE, clock, add, fit, shape, envelope, grain, sweep, rms_peak)


def hz(note):
    return 440.*2.**((note-69.)/12.)


def resonator(w,table,direct=.27):
    out=direct*w
    for center,q,level in table:
        b,a=signal.iirpeak(center,q,fs=RATE)
        out+=signal.lfilter(b,a,w)*level
    return out


BOWL=[(159.,5.,.54),(231.,8.,1.42),(318.,11.,1.38),(441.,14.,1.46),(539.,17.,.73),
      (727.,11.,1.39),(894.,14.,.72),(1133.,8.,1.22),(1371.,13.,1.61),(1752.,8.,1.72),
      (1924.,12.,1.26),(2584.,9.,.86),(3123.,14.,1.74),(4026.,17.,.53),(4592.,9.,.48)]
SKIN=[(63.,1.,.232),(94.,.69,.174),(127.,.57,.146),(171.,.446,.136),
      (201.,.315,.093),(255.,.253,.101),(318.,.358,.064),(494.,.116,.068),
      (584.,.224,.048),(867.,.178,.041),(1003.,.141,.032),(1570.,.191,.027)]


@lru_cache(maxsize=256)
def pluck(note,colour=0,brightness=.83):
    # Displacement at a fraction of the string length. A lightly struck
    # string begins sharp, then bends back to the static tuning.
    f=hz(note)
    rng=np.random.default_rng(4823+int(round(48.*note))+colour*107)
    t=clock(1.539)
    place=.151+.053*(colour%3)+rng.uniform(-.022,.022)
    drift=rng.uniform(-.0019,.0019)
    elastic=.000019+f*.000000029
    phase=t*(1.+drift)+(.000147+.000119*brightness)*(1.-np.exp(-t/.024))
    phase+=.000021*np.sin(2*np.pi*4.92*t)*sweep(t,.057,.217)
    y=np.zeros_like(t)
    for n in range(1,min(51,round(14200./f))):
        freq=f*n*np.sqrt(1.+elastic*(n*n-1))
        # Bridge force loses one power of n compared to the triangle itself.
        strength=np.sin(np.pi*place*n)/(n**(1.54-.52*brightness))
        strength*=np.sinc(n*.027)*rng.uniform(.89,1.11)
        loss=(3.94+freq*.0013+.00000053*freq**2)*(1.07+.083*colour)
        count=min(len(t),round(RATE*8.7/loss))
        z=t[:count]
        # Two polarizations couple weakly through a yielding bridge.
        tone=(2.*np.pi*freq)*phase[:count]+rng.uniform(-.139,.139)
        body=np.sin(tone)*.77+.26*np.sin(tone*(1.+.00189-.00039*colour))
        y[:count]+=body*np.exp(-z*loss)*strength
    pick=fit(shape(rng.standard_normal(len(t)),571.,8200.))
    edge=fit(shape(rng.standard_normal(len(t)),121.,1017.))
    attack=pick*.838*np.exp(-t/.0093)+edge*1.124*np.exp(-t/.0046)
    buzz=pick*.072*brightness*np.exp(-t/.103)*np.maximum(0.,y*1.12)
    sound=resonator(envelope(y,.0014,.054)+attack*brightness+buzz,BOWL)
    sound+=np.tanh(2.*sound)*.084
    sound=shape(envelope(sound,.00053,.08),88.,9411.)
    return fit(sound,min(.89,.174*np.max(abs(sound))/rms_peak(sound)))


@lru_cache(maxsize=42)
def drum(pitch=1.,colour=0):
    rng=np.random.default_rng(1473+colour)
    t=clock(1.223)
    y=np.zeros_like(t)
    bend=rng.uniform(.106,.237)
    phi=t+.039*bend*(1.-np.exp(-t/.039))
    for f,amp,tau in SKIN:
        decay=tau*rng.uniform(.84,1.173)
        mode=2.*np.pi*phi*f*pitch*rng.uniform(.986,1.013)
        y+=np.sin(mode+rng.uniform(-.631,.79))*amp*np.exp(-t/decay)
    palm=fit(shape(rng.standard_normal(len(t)),186.,872.))
    thumb=fit(shape(rng.standard_normal(len(t)),117.,3187.*min(pitch,2.)))
    y+=np.exp(-t/.049)*palm*1.628+np.exp(-t/.019)*thumb*1.23
    return fit(shape(envelope(y,.0022,.125),42.,6800.),.89)


@lru_cache(maxsize=12)
def reflections(length,seed):
    t=clock(length)
    rng=np.random.default_rng(seed)
    tail=shape(rng.standard_normal(len(t)),196.,6782.)
    tail*=sweep(t,.039,.081)*np.exp(-t*7.93/length)
    for delay,sign in ((.021,1.),(.045,-.76),(.056,.68),(.083,.54)):
        tail[round(delay*rng.uniform(.914,1.203)*RATE)]+=sign*7.9
    return tail/np.sqrt(np.sum(tail**2))


def room(y,amount=.21,length=.69,seed=953):
    tail=signal.oaconvolve(y,reflections(length,seed))
    add_out=tail*amount
    add(add_out,y)
    return add_out
