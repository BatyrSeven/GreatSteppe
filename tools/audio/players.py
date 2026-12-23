"""Restore the specific individual notes used to score Great Steppe."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import re
import sys
from urllib.parse import quote
from urllib.request import urlopen

import numpy as np
import soundfile as sf

sys.dont_write_bytecode=True
from sources import ROOT


INFO=json.loads((ROOT/"docs"/"instruments.json").read_text("utf-8"))
ITEMS=INFO["items"]
DESK=ROOT/"builds"/"samples"


def check_licenses():
    for key,bank in INFO["collections"].items():
        if key not in ("VSCO-2-CE","VCSL") or bank["license"]!="CC0-1.0":
            raise ValueError("Unreviewed collection")
        if bank["repo"]!="sgossner/"+key or not re.fullmatch("[0-9a-f]{40}",bank["commit"]):
            raise ValueError("Unexpected repository")
        license_path=ROOT/"docs"/"licenses"/(key+"-CC0.txt")
        if sha256(license_path.read_bytes()).hexdigest()!=bank["sha256_license"]:
            raise ValueError(f"Recheck licensing of {key}")


def check_audio(key,data):
    meta=ITEMS[key]
    if len(data)!=meta["size"] or sha256(data).hexdigest()!=meta["sha256"]:
        raise ValueError(f"Recording differs from reviewed source {key}")


def original(key,fetch=False):
    if not re.fullmatch("[a-zA-Z0-9_]+",key):
        raise ValueError(key)
    meta=ITEMS[key]
    bank=INFO["collections"][meta["bank"]]
    link="https://raw.githubusercontent.com/"+bank["repo"]+"/"+bank["commit"]+"/"+quote(meta["source"],safe="/")
    if link!=meta["media"] or not link.endswith(".wav") or ".." in link.split("/"):
        raise ValueError(f"Check media source {key}")
    target=DESK/(key+".wav")
    if fetch and not target.is_file():
        with urlopen(link,timeout=45) as request:
            data=request.read(meta["size"]+1)
        check_audio(key,data)
        DESK.mkdir(parents=True,exist_ok=True)
        with target.open("xb") as out:
            out.write(data)
    if not target.is_file():
        raise FileNotFoundError(f"Missing {key}. Run tools/audio/players.py --fetch")
    check_audio(key,target.read_bytes())
    return target


def review_note(w,rate,midi):
    # Verify alignment with the pitch specified per note. The apparent octave
    # of a sample dominated by a second harmonic can otherwise be misleading.
    wave=w[int(rate*.081):int(rate*2.167)].mean(1)
    pitch=440*2**((midi-69)/12)
    spectrum=np.abs(np.fft.rfft(wave*np.hanning(len(wave)),n=4*rate))
    harmonics=[]
    for i in range(1,10):
        center=4*pitch*i
        width=max(6,center*.024)
        harmonics.append(spectrum[round(center-width):round(center+width)+1].max()/spectrum.max())
    if max(harmonics)<.33:
        raise ValueError(f"Review pitch at {midi}")
    return round(float(max(harmonics)),4)


def verify(fetch):
    check_licenses()
    stats={}
    for name,meta in ITEMS.items():
        file=original(name,fetch)
        w,sr=sf.read(file,always_2d=True)
        if (sr,w.shape)!=(meta["rate"],(meta["frames"],meta["channels"])):
            raise ValueError(f"Incomplete decode {name}")
        if not np.isfinite(w).all() or np.max(np.abs(w))<.0001:
            raise ValueError(f"Bad waveform {name}")
        midi=meta["expected_midi"]
        if midi is not None:
            review_note(w,sr,midi)
        stats[meta["bank"]]=stats.get(meta["bank"],0)+1
        print(name,meta["bank"],meta["sha256"],sr,len(w),w.shape[1],midi or "unpitched")
    print(stats)
    print("Checked",len(ITEMS),"notes",sum(t["size"] for t in ITEMS.values()),"bytes")


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--fetch",action="store_true")
    verify(cli.parse_args().fetch)
