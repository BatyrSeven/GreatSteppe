"""A small offline ensemble. Performance instructions are expressed in beats.
Arrange individual gestures, with varying note lengths, intonation and weight.
"""
from functools import lru_cache
from math import pi, sqrt

import numpy as np
from scipy import signal, ndimage
import soundfile as sf

from players import ITEMS, original, check_licenses
from press import RATE, USE, OUT, QA, WORK, clock, shape, envelope, fit, linear, sweep, wav, write_json
from strings import pluck, drum
from stems import loudness, encode


TUNED={g:sorted([(i['expected_midi'],name) for name,i in ITEMS.items() if i['group']==g])
       for g in set(q['group'] for q in ITEMS.values() if q['expected_midi'] is not None)}
BOWS=("bass","cello","alto","bow","fiddle","zither")
PIPES=("air","reed")
DECAYS=("harp","wire","lute","stroke","skin","mute","rim","tomb","deep","low","sand")
PAN=dict(bass=.03,cello=.26,alto=-.26,bow=.31,fiddle=-.15,zither=.42,
         air=.19,reed=-.17,harp=-.38,wire=.16,lute=-.156,stroke=.24,
         skin=.25,mute=.15,rim=-.26,tomb=-.24,deep=.04,low=-.04,sand=.37)
# Internal relative gains. Long notes use average levels. Short attacks are
# weighted over their strongest portion before they enter the room.
LEVELS=dict(bass=.72,cello=.797,alto=.674,bow=.51,fiddle=.61,zither=.36,
            air=.86,reed=.817,harp=.773,wire=.593,lute=.741,stroke=.741,
            skin=.91,mute=.97,rim=.629,tomb=.822,deep=1.18,low=1.13,sand=.49)
BALANCE=dict(bass=(34.,3463.),cello=(65.,7928.),alto=(119.,7781.),bow=(155.,8196.),
             fiddle=(154.,8125.),zither=(334.,5604.),air=(283.,9325.),reed=(159.,7592.),
             harp=(79.,11360.),wire=(94.,8698.),stroke=(63.,9745.))
LABELS="C C# D Eb E F F# G Ab A Bb B".split()


def midi(label):
    if isinstance(label,str): return 12*(1+int(label[-1]))+LABELS.index(label[:-1])
    return float(label)


@lru_cache(maxsize=115)
def master(key):
    meta=ITEMS[key]
    g=meta['group']
    w,sr=sf.read(original(key),always_2d=True,dtype="float32")
    if w.shape[1]==1: w=np.repeat(w,2,axis=1)
    kind=g if meta['expected_midi'] is not None else g[:-1]
    lo,hi=BALANCE.get(kind,(36.,12738.))
    filt=signal.butter(2,[lo,hi],fs=sr,output="sos",btype="bandpass")
    w=signal.sosfilt(filt,w,axis=0).astype("float32")
    # Retain room width, collapse bass toward the middle.
    mid=w.mean(1)
    side=(w[:,0]-w[:,1])*(.068 if kind in ("bass","deep","low") else .284)
    w=np.column_stack([mid+side,mid-side])
    b=round(sr*.008)
    energy=np.sqrt(np.mean(w[:len(w)//b*b].reshape((-1,b*2))**2,axis=1))
    body=float(np.quantile(energy,.89))
    if kind in DECAYS:
        w=w[max(0,b*int(np.flatnonzero(energy>energy.max()*.042)[0])-round(sr*.006)):]
        gain=.225/max(body,energy.max()*.69)
    else:
        w=w[max(0,b*int(np.flatnonzero(energy>body*.096)[0])-round(sr*.031)):]
        gain=.142/body
    w*=min(gain,1.29/np.max(abs(w)))
    controls=np.stack([ndimage.spline_filter1d(c,order=3,output=np.float32) for c in w.T])
    return sr,controls


def spline(wave,pos):
    return np.stack([ndimage.map_coordinates(c,[pos],order=3,prefilter=False)
                     for c in wave],axis=1)


def sample(kind,note,length,rng,amount,open_bow=True,slide=.0):
    pitched=kind in TUNED
    if pitched:
        center,key=min(TUNED[kind],key=lambda pair:abs(pair[0]-note))
        # Down-tuned solo bowed strings, reed and flute can play below their
        # usual concert register as part of this particular ensemble.
        if abs(center-note)>8.01: raise ValueError(f"Range of {kind}: {note}")
        speed=2.**((note-center+rng.normal(0.,.021))/12.)
    else:
        key=kind+str(1+int(rng.integers(2)))
        speed=rng.uniform(.924,1.037)*note
    USE.add(key)
    sr,controls=master(key)
    skip=0.
    is_tail=kind in DECAYS
    if not open_bow and not is_tail: skip=rng.uniform(.422,.899)
    if kind in BOWS and length<.513: skip=.53
    if kind in PIPES and length<.282: skip=.237
    duration=min(length,(controls.shape[1]/sr-skip-.001)/speed)
    t=clock(duration)
    if not len(t): raise ValueError((kind,length))
    if is_tail:
        head=.0124 if kind=="stroke" else .00061
        tail=min(length*.29,.292 if pitched else .134)
        x=spline(controls,t*speed*sr)
        return envelope(x,head,tail)
    bow=kind in BOWS
    attack=min(length*.36,(.157 if bow else .046) if open_bow else (.112 if bow else .025))
    attack+=.044*max(0.,1.-amount) if length>.32 else .0
    release=min(length*.41,.632 if bow else .17)
    if not open_bow: release=min(length*.349,.374 if bow else .123)
    vibrato=0. if bow else rng.uniform(.00191,.0057)
    rate=1.+vibrato*np.sin(2.*pi*rng.uniform(4.1,5.5)*t+rng.uniform(.0,pi))*sweep(t,.15,.409)
    rate+=rng.uniform(-.0028,.0021)*np.sin(t*1.427)
    if slide:
        rate+=slide*.0586*(1.-sweep(t,.027,min(.34,duration*.57)))
    x=spline(controls,(np.cumsum(rate)*speed/RATE+skip)*sr)
    if duration>1.1:
        intensity=.84+.132*np.sin(pi*t/duration)+rng.uniform(.048,.12)*np.sin(t*2.78+rng.uniform(0.,pi))
        x*=intensity[:,None]
    return envelope(x,attack,release)


def lute(note,duration,rng,force):
    # Pick attack, two polarizations of a short string, and the decay
    # of an acoustic string. Mute it with the next finger if the note is short.
    colour=int(rng.integers(4))
    dry=pluck(note,colour,.86 if force>.56 else .68)
    hull=sample("wire",note,min(1.72,duration+.056),rng,force)
    n=min(len(dry),len(hull))
    extra=np.pad(dry[:n],(0,len(hull)-n))[:,None]
    damp=np.exp(-np.arange(len(hull))*(2.02-.621*force)/RATE)
    body=shape(hull,118.,6893.)*(.415*damp[:,None])
    belly=sample("harp",note,min(1.7,duration+.007),rng,force)
    stride=min(len(body),len(belly))
    body[:stride]+=belly[:stride]*(.287*damp[:stride,None])
    return envelope(body+extra*1.18,.00044,min(.161,.32*duration))


def environment(duration,seed):
    # Early returns and a dense band-limited tail. Keep the direct sound
    # intact, roll off the highest bins as time passes.
    t=clock(duration)
    rng=np.random.default_rng(seed)
    white=rng.standard_normal(len(t))
    result=shape(white,162.,5830.)*np.exp(-t*9.23/duration)
    result+=shape(white,267.,2185.)*np.exp(-t*6.9/duration)*1.27
    result*=sweep(t,.037,.092)
    for delay,level in ((.029,.87),(.041,-.83),(.057,.69),(.081,-.611),(.099,.39),(.115,.53),(.153,-.417)):
        result[round((delay+rng.uniform(-.004,.004))*RATE)]+=level*14.
    result/=np.linalg.norm(result)
    return result.astype("float32")


class Piece:
    def __init__(self,title,seed,bpm,beats=4,room=2.79,space=.341,dryness=.0):
        check_licenses()
        USE.clear()
        self.title=title
        self.metre=beats
        self.seed=seed
        self.rng=np.random.default_rng(seed)
        self.duration=room
        self.space=space
        self.dryness=dryness
        self.bpm=np.asarray(bpm,float)
        self.measure=np.cumsum(np.r_[0.,60*self.metre/self.bpm])
        self.zero=.17
        self.length=self.measure[-1]+.47+room
        self.master=np.zeros((round(RATE*self.length),2),dtype="float32")
        self.send=np.zeros_like(self.master)
        self.n=0
        self.counts={}
        self.busy={}
        self.rendered=False

    def at(self,b):
        bar=min(len(self.bpm)-1,max(0,int(b//self.metre)))
        return self.zero+self.measure[bar]+(b-self.metre*bar)*60./self.bpm[bar]

    def add(self,kind,b,note,beats,force=.6,pan=None,move=.0,open_bow=True,slide=.0):
        # Negative offsets are pickups. Positive offsets are late attacks.
        if force<=.001: return
        start=self.at(b)
        period=max(.048,self.at(b+beats)-start)
        v=force*self.rng.uniform(.948,1.053)
        x=PAN[kind] if pan is None else pan
        x+=self.rng.uniform(-.026,.026)
        if kind in BOWS:
            move-=.112 if open_bow else .044
            period+=.361 if open_bow else .226
        elif kind in PIPES:
            move-=.027
            period+=.064
        elif kind=="stroke": move-=.023
        move+=self.rng.normal(.0,.011 if kind in ("lute","wire","harp","skin","sand") else .019)
        pos=round((start+move)*RATE)
        value=midi(note)
        if kind=="lute": data=lute(value,period,self.rng,v)
        else: data=sample(kind,value,period,self.rng,v,open_bow,slide)
        # Avoid a click on a short cut. Centre energy stays comparable.
        if pos<0:
            data=envelope(data[-pos:],.067,.011)
            pos=0
        n=min(len(data),len(self.master)-pos)
        if n<16: raise ValueError((kind,note,pos,"Outside piece"))
        gain=v*LEVELS[kind]*np.array([sqrt(1.-x),sqrt(1.+x)])
        out=data[:n]*gain[None,:]
        if kind in ("deep","low"):
            accent=drum(.83 if kind=="low" else 1.046,int(self.rng.integers(3)))
            head=min(n,len(accent))
            out[:head]+=accent[:head,None]*v*.413
        self.master[pos:pos+n]+=out
        amount=1.
        if kind=="bass": amount=.392
        elif kind in DECAYS: amount=.701-self.dryness
        elif kind in BOWS: amount=1.219
        self.send[pos:pos+n]+=out*amount
        self.n+=1
        self.counts[kind]=self.counts.get(kind,0)+1

    def tune(self,kind,bar,pattern,amp=.7,pan=None,shift=0,lead=0.,open_bow=False,release=.97):
        # Pairs of (pitch, duration). None is an explicit rest. The optional
        # third value is an accent. Fourth values are expressive pitch glides.
        b=bar*self.metre+lead
        first=True
        for event in pattern:
            note,d=event[:2]
            if note is not None:
                v=amp*(event[2] if len(event)>2 else 1.)
                slide=event[3] if len(event)>3 else .0
                self.add(kind,b,midi(note)+shift,d*release,v,pan,
                         open_bow=first or open_bow or d>2.63,slide=slide)
                first=False
            else:
                if d>=.217: first=True
            b+=d
        return b

    def chords(self,kind,bar,intervals,amp=.5):
        for i,step in enumerate(intervals):
            if step is None: continue
            notes=[step] if isinstance(step,(int,str)) else step
            for j,note in enumerate(notes):
                level=amp*(.754 if j else 1.)/max(1.,len(notes)*.639)
                self.add(kind,(bar+i)*self.metre,note,self.metre+.13,level,move=j*.043)

    def bake(self):
        if self.rendered: raise RuntimeError("Duplicate bounce")
        self.rendered=True
        for i in range(2):
            mono=self.send[:,i]+.39*self.send[:,1-i]
            impulse=environment(self.duration,2461+i)
            tail=signal.oaconvolve(mono,impulse)[:len(mono)]
            self.master[:,i]+=tail*self.space*.678
        del self.send
        x=self.master
        for i in range(2):
            x[:,i]=shape(x[:,i],31.,15871.)
        # Mild overload softening and a slow common gain curve, not per-note normalization.
        x[:]=np.tanh(x*.833)
        x[:round(.085*RATE)]*=sweep(clock(.085),.0,.085)[:,None]
        x[-round(2.19*RATE):]*=sweep(clock(2.19),2.18,.0)[:,None]
        return loudness(x,-19.8,-3.2)

    def publish(self,key,demo=False,folder=OUT):
        print(key,self.n,"notes",round(self.length,3),"s",self.counts,flush=True)
        mix=self.bake()
        if demo:
            WORK.mkdir(exist_ok=True,parents=True)
            print(key,wav(WORK/(key+"-demo.wav"),mix),flush=True)
            return
        folder.mkdir(parents=True,exist_ok=True)
        _,audit=encode(folder/(key+".ogg"),mix,6)
        audit.update({"title":self.title,"notes":self.n,"articulations":self.counts,"bars":len(self.bpm),
                      "peak_bpm":max(self.bpm),"min_bpm":min(self.bpm),"metre":self.metre,
                      "seed":self.seed})
        print(key,audit["seconds"],"seconds",audit["lufs"],"LUFS",audit["oversampled_db"],
              "peak",audit["sha256"],flush=True)
        return audit
