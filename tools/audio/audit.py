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
from scipy.signal import resample_poly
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


def run(directory,playlist=None):
    evidence=(directory/"mix.txt").read_text(encoding="utf-8-sig")
    labels=re.findall(r"^AUDIO (\w+) frames ",evidence,flags=re.MULTILINE)
    if not labels or len(labels)!=len(set(labels)) or f"0 failed, {len(labels)} clips" not in evidence:
        raise ValueError("Missing or incomplete capture log")
    out={"run":evidence.splitlines()[0],"clips":{}}
    excerpts=[]
    rates=set()
    peak=-180.
    for label in labels:
        path=directory/(label+".wav")
        digest=sha256(path.read_bytes()).hexdigest().upper()
        if digest+" "+path.name not in evidence:
            raise ValueError(label+" does not match capture")
        data,sr=sf.read(path,always_2d=True,dtype="float32")
        rates.add(sr)
        result=measured(data,sr)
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
