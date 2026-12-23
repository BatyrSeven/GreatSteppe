"""Offline mixing utilities for short, surface-specific sounds. All offsets are seconds."""
import hashlib
import json
import math
from functools import lru_cache
from pathlib import Path
import wave

import numpy as np
from scipy import signal
import soundfile as sf

from sources import master, ROOT


RATE=48000
OUT=ROOT/"valley"/"audio"
WORK=ROOT/"builds"/"audio"
QA=ROOT/"docs"/"qa"
USE=set()
RNG=np.random.default_rng(1465)


def linear(db):
    return 10.**(db/20.)


def rms(w):
    return np.sqrt(np.mean(w*w))


def fit(w,amplitude=1.):
    peak=np.max(np.abs(w))
    if not np.isfinite(peak) or peak<1.e-9:
        raise ValueError("Silence or invalid sound")
    return w*(amplitude/peak)


def sweep(t,a,b):
    u=np.clip((t-a)/(b-a),0.,1.)
    return u*u*(3.-2.*u)


def clock(seconds):
    return np.arange(round(seconds*RATE))/RATE


def envelope(w,attack=.002,tail=.03):
    t=np.arange(len(w))/RATE
    env=sweep(t,0,attack)*sweep(t,t[-1],t[-1]-tail)
    return w*(env if w.ndim==1 else env[:,None])


def shape(w,low=44.,high=17000.,order=2):
    sos=signal.butter(order,[low,high],btype="band",fs=RATE,output="sos")
    return signal.sosfilt(sos,w,axis=0)


def stretch(w,ratio):
    # Change pitch and speed together. Keep enough guard band for the resampler.
    if abs(1.-ratio)<.00001:
        return w
    return signal.resample_poly(w,1000,round(ratio*1000),axis=0,window=("kaiser",9.1))


@lru_cache(maxsize=10)
def recording(code):
    return master(code)


def source(code,start=0.,duration=None,speed=1.,low=44.,high=17500.,stereo=False):
    path=recording(code)
    USE.add(code)
    with sf.SoundFile(path) as f:
        f.seek(round(start*f.samplerate))
        a=f.read(-1 if duration is None else round(duration*f.samplerate),always_2d=True)
        if not stereo:
            a=a.mean(axis=1)
        if f.samplerate!=RATE:
            step=math.gcd(f.samplerate,RATE)
            a=signal.resample_poly(a,RATE//step,f.samplerate//step,axis=0)
    return stretch(shape(a,low,high),speed)


def cut(code,peak,duration,pre=.019,speed=1.,low=65.,high=16000.,tail=None,gain=1.):
    # Use a short ramp just ahead of the measured transient.
    a=source(code,peak-pre,duration,speed,low,high)
    return fit(envelope(a,min(.004,pre*.43),tail or duration*.45),gain)


def add(target,src,at=.0,gain=1.):
    start=round(at*RATE)
    n=min(len(target)-start,len(src))
    if n<1 or start<0:
        raise ValueError(f"Sound outside mix, start={start}")
    target[start:start+n]+=src[:n]*gain


def grain(time,low,high,decay,attack=.001,gain=1.):
    return fit(envelope(shape(RNG.standard_normal(len(time)),low,high)*np.exp(-time/decay),attack,.018),gain)


def modes(time,partials,pitch=1.,attack=.00042):
    body=np.zeros_like(time)
    for frequency,level,decay in partials:
        phase=2.*np.pi*frequency*pitch*time
        body+=np.cos(phase)*level*np.exp(-time/decay)
    return envelope(body,attack,.022)


def rms_peak(a,window=.06):
    # Loudest rolling window, including all transients up to the edges.
    frames=min(len(a),round(window*RATE))
    integral=np.cumsum(np.hstack(([0.],a*a)))
    return np.sqrt((integral[frames:]-integral[:-frames]).max()/frames)


def wav(path,a,rate=RATE):
    y=np.round(a*32767.).clip(-32767,32767).astype("<i2")
    with wave.open(str(path),"wb") as file:
        file.setnchannels(1 if y.ndim==1 else y.shape[1])
        file.setsampwidth(2)
        file.setframerate(rate)
        file.writeframes(y.tobytes())
    return hashlib.sha256(y.tobytes()).hexdigest()


def write_json(path,doc):
    path.write_text(json.dumps(doc,ensure_ascii=False,indent=2)+"\n",encoding="utf-8",newline="\n")


class Bank:
    """One mono PCM stream, indexed by take lengths. No lossy edit or seek at playback."""
    def __init__(self,name):
        self.name=name
        self.clips=[]
        self.lengths={}
        self.recordings={}
        self.directory=WORK/name
        self.directory.mkdir(exist_ok=True,parents=True)
        OUT.mkdir(exist_ok=True,parents=True)
        USE.clear()

    def take(self,key,w,rms_db=-17.,peak_db=-3.2,tail=.013):
        # Match energy without crushing a sharp sound to hit its target.
        w=envelope(w,.00036,tail)
        x=w*min(linear(rms_db)/rms_peak(w),linear(peak_db)/np.max(np.abs(w)))
        assert np.isfinite(x).all() and .01<rms_peak(x) and np.max(np.abs(x))<.97
        assert x[0]==x[-1]==0. and x.ndim==1 and len(x)<RATE*10
        if key in self.lengths:
            assert next(reversed(self.lengths))==key,"Takes must be contiguous"
        self.recordings[key]=sorted(set(self.recordings.get(key,()))|USE)
        USE.clear()
        group=self.lengths.setdefault(key,[])
        self.clips.append(x)
        wav(self.directory/f"{key}-{len(group)}.wav",x)
        group.append(len(x))

    def finish(self,authoring):
        packed=OUT/(self.name+".wav")
        table=OUT/(self.name+".json")
        frames=np.concatenate(self.clips)
        digest=wav(packed,frames)
        index={"version":1,"rate":RATE,"channels":1,"frames":len(frames),"groups":self.lengths}
        write_json(table,index)
        proof={"file":packed.relative_to(ROOT).as_posix(),"source":authoring,"takes":len(self.clips),
               "sha256":hashlib.sha256(packed.read_bytes()).hexdigest(),"pcm_sha256":digest,
               "index_sha256":hashlib.sha256(table.read_bytes()).hexdigest(),
               "identifiers":"docs/recordings.json","recordings_per_cue":self.recordings,
               "generated":"2026-12-23","project":"Great Steppe with OpenAI Codex",
               "max_peak_db":round(20.*np.log10(np.max(np.abs(frames))),3),
               "seconds":round(len(frames)/RATE,5)}
        write_json(QA/("v700-"+self.name+"-bank.json"),proof)
        print(self.name,proof["takes"],"takes",len(self.lengths),"groups",len(frames),
              "frames",proof["seconds"],"seconds",proof["max_peak_db"],"dBFS",proof["sha256"])
