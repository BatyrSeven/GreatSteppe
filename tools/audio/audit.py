"""Measure stereo game captures in the order in which the game recorded them."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import re
import sys
sys.dont_write_bytecode=True

import numpy as np
import pyloudnorm as pyln
from scipy.signal import resample_poly, correlate
import soundfile as sf

from sources import ROOT


def db(value):
    return round(20.*np.log10(float(value)),3) if value else None


def measured(data,rate):
    if data.shape[1]!=2 or len(data)<.4*rate or not np.isfinite(data).all():
        raise ValueError("Need at least 400 ms of stereo PCM")
    peak=np.max(np.abs(data))
    loudness=pyln.Meter(rate).integrated_loudness(data) if peak else -np.inf
    # Estimate peaks between samples. This is a practical guard, not a
    # substitute for calibration on the listening system.
    maximum=0.
    for i in range(0,len(data),rate*5):
        chunk=data[max(0,i-100):i+rate*5+100]
        maximum=max(maximum,np.max(np.abs(resample_poly(chunk,4,1,axis=0,window=("kaiser",8.6)))))
    return {"frames":len(data),"seconds":round(len(data)/rate,4),
            "lufs":round(float(loudness),2) if np.isfinite(loudness) else None,
            "peak_dbfs":db(peak),"oversampled_db":db(maximum),
            "rms_dbfs":[db(q) for q in np.sqrt(np.mean(data*data,axis=0))]}


def match_attack(audio,rate):
    # Search the actual exported source reel across the permitted pitch band.
    # Compare waveform, not only peak time or energy. Stop before late echoes.
    folder=ROOT/"valley"/"audio"
    index=json.loads((folder/"signals.json").read_text(encoding="utf8"))
    offset=0
    for key,lengths in index["groups"].items():
        if key=="clash":
            break
        offset+=sum(lengths)
    n=round(rate*.041)
    x=audio[:round(rate*.12)].mean(1)
    energy=np.cumsum(np.r_[0.,x.astype(float)**2])
    weight=np.sqrt(np.maximum(energy[n:]-energy[:-n],1.e-12))
    best=(0.,)
    with sf.SoundFile(folder/"signals.wav") as reel:
        if reel.samplerate!=rate:
            raise ValueError("Need capture at native mixing rate")
        for i,frames in enumerate(index["groups"]["clash"]):
            reel.seek(offset)
            wave=reel.read(2*n)
            offset+=frames
            for speed in np.arange(.967,1.033,.0005):
                cue=np.interp(np.arange(n)*speed,np.arange(n*2),wave)
                score=correlate(x,cue,"valid")/np.linalg.norm(cue)/weight
                at=int(np.argmax(score))
                best=max(best,(float(score[at]),at,i,round(float(speed),4)))
    if best[0]<.73 or best[1]>rate*.056:
        raise ValueError(f"Impact not aligned with source audio {best}")
    return {"cosine":round(best[0],4),"shift_ms":round(best[1]*1000./rate,3),"shift_frames":best[1],
            "take":best[2],"pitch":best[3]}


def impact_at(event,data,rate):
    # On the recorded master, find the first sharp attack after the reported
    # play() frame. Compare the 100 ms neighbourhood with its preceding bed.
    # This does not include the output hardware, display or room response.
    when,cursor=event
    frame=int(cursor)
    a=np.max(np.abs(data),axis=1)
    pre=a[frame-round(rate*.047):frame]
    part=a[frame:frame+round(rate*.1)]
    if not len(pre) or not len(part):
        raise ValueError("Contact outside recorded passage")
    peak=float(part.max())
    background=float(np.sqrt(np.mean(pre*pre)))
    matched=match_attack(data[frame:],rate)
    start=matched["shift_frames"]
    candidates=start+np.flatnonzero(part[start:]>max(.034,peak*.31,background*2.37))
    if not len(candidates):
        raise ValueError("No distinct transient after contact")
    delay=round(float(candidates[0])*1000./rate,2)
    if delay>56.:
        raise ValueError(f"Slow response from audio engine {delay} ms")
    return {"event_seconds":float(when),"event_master_frame":frame,
            "waveform":matched,
            "transient_frame":frame+int(candidates[0]),"mix_delay_ms":delay,
            "peak_100ms_dbfs":db(peak),"previous_47ms_rms_dbfs":db(background)}


def run(directory,playlist=None):
    evidence=(directory/"mix.txt").read_text(encoding="utf-8-sig")
    labels=re.findall(r"^AUDIO (\w+) frames ",evidence,flags=re.MULTILINE)
    if not labels or len(labels)!=len(set(labels)) or f"0 failed, {len(labels)} clips" not in evidence:
        raise ValueError("Missing or incomplete capture log")
    out={"run":evidence.splitlines()[0],"clips":{}}
    excerpts=[]
    rates=set()
    peak=-180.
    contacts={}
    last=None
    for line in evidence.splitlines():
        sound=re.match(r"AUDIO Joust clash ([.0-9]+) Master frame (\d+)",line)
        if sound:
            last=sound.groups()
        clip=re.match(r"AUDIO (\w+) frames ",line)
        if clip and last:
            contacts[clip[1]]=last
            last=None
    for label in labels:
        path=directory/(label+".wav")
        digest=sha256(path.read_bytes()).hexdigest().upper()
        if digest+" "+path.name not in evidence:
            raise ValueError(label+" does not match capture")
        data,sr=sf.read(path,always_2d=True,dtype="float32")
        rates.add(sr)
        result=measured(data,sr)
        if label in contacts:
            result["clash"]=impact_at(contacts[label],data,sr)
            print("Clash",result["clash"])
        print(label,result["seconds"],"s",result["lufs"],"LUFS",result["oversampled_db"],"dB peak (4x)")
        if result["oversampled_db"] is not None:
            peak=max(peak,result["oversampled_db"])
        out["clips"][label]=result
        if playlist is not None and (not playlist or label in playlist):
            excerpts.append(data)
    if len(rates)!=1:
        raise ValueError("Sample rate changed")
    out["sample_rate"]=rates.pop()
    if excerpts:
        # Retain the capture levels and original order. Lossless at the game mix rate.
        dst=directory/"listen.flac"
        sf.write(dst,np.vstack(excerpts),out["sample_rate"],subtype="PCM_16")
        out["listening_copy"]={"file":dst.name,"order":[l for l in labels if not playlist or l in playlist],
                               "sha256":sha256(dst.read_bytes()).hexdigest()}
    (directory/"levels.json").write_text(json.dumps(out,indent=2)+"\n",encoding="utf8",newline="\n")
    if peak>-1.:
        raise ValueError(f"Mix needs more headroom, peak {peak}")


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("label",help="folder under builds")
    parser.add_argument("--listen",nargs="*",help="also join selected clips into a listening copy")
    args=parser.parse_args()
    if not re.fullmatch("[A-Za-z][A-Za-z0-9_]*",args.label): parser.error("unexpected label")
    run(ROOT/"builds"/args.label,args.listen)
