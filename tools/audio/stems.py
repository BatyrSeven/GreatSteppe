"""Prepare stereo beds or musical stems and verify the delivered Vorbis signal."""
import hashlib
import json
from pathlib import Path
import subprocess

import imageio_ffmpeg
import numpy as np
import pyloudnorm as pyln
import soundfile as sf

from audit import measured
from press import OUT, WORK, QA, RATE, USE, wav, linear, write_json


def loop(data,overlap):
    # Cross the tail over the head. The last sample and the first are adjacent
    # in the original recording. Each channel has exactly the same fade.
    n=round(overlap*RATE)
    assert len(data)>3*n and data.shape[1]==2
    u=np.linspace(0.,np.pi*.5,n,endpoint=True)[:,None]
    blend=data[-n:]*np.cos(u)+data[:n]*np.sin(u)
    return np.vstack((blend,data[n:-n]))


def loudness(data,target=-22.,ceiling=-3.8):
    level=pyln.Meter(RATE).integrated_loudness(data)
    gain=min(linear(target-level),linear(ceiling)/np.max(abs(data)))
    return data*gain


def encode(file,mix,quality=5):
    OUT.mkdir(exist_ok=True,parents=True)
    WORK.mkdir(exist_ok=True,parents=True)
    original=WORK/(file.stem+".wav")
    assert mix.shape[1]==2 and np.max(abs(mix))<.97
    pcm=wav(original,mix)
    cmd=[imageio_ffmpeg.get_ffmpeg_exe(),"-v","error","-nostdin","-y","-i",str(original),
         "-map_metadata","-1","-bitexact","-fflags","+bitexact","-c:a","libvorbis","-q:a",str(quality),
         "-serial_offset","1465",str(file)]
    subprocess.run(cmd,check=True,creationflags=getattr(subprocess,"CREATE_NO_WINDOW",0))
    data,rate=sf.read(file,dtype="float32",always_2d=True)
    assert rate==RATE and data.shape==mix.shape,(rate,data.shape,mix.shape)
    audit=measured(data,rate)
    assert audit["oversampled_db"]<-1.4
    audit.update({"rate":RATE,"channels":2,"codec":"Vorbis","quality":quality,
                  "input_pcm":pcm,"sha256":hashlib.sha256(file.read_bytes()).hexdigest(),
                  "bytes":file.stat().st_size,"recordings":sorted(USE)})
    USE.clear()
    return data,audit


def bed(name,data,overlap,target=-22.):
    mix=loudness(loop(data,overlap),target)
    file=OUT/(name+".ogg")
    sound,audit=encode(file,mix)
    wide=np.diff(sound,axis=0)
    error=float(np.max(np.abs(sound[-1]-sound[0])))
    norm=float(np.quantile(np.abs(wide),.9999))
    audit.update({"seam":round(error,7),"diff_q9999":round(norm,7)})
    assert error<=norm and abs(float(sound.mean()))<.001,(name,audit)
    print(name,audit["seconds"],"seconds",audit["lufs"],"LUFS",audit["oversampled_db"],
          "dB peak, join",audit["seam"],"p99.99",audit["diff_q9999"],audit["sha256"][:12],flush=True)
    return audit


def report(name,script,result):
    file=QA/("v700-"+name+".json")
    write_json(file,{"created":"2026-12-23","project":"Great Steppe with OpenAI Codex",
        "tools":["tools/audio/"+script+".py","tools/audio/press.py","tools/audio/stems.py"],
        "source_ledger":"docs/recordings.json","root":"valley/audio","assets":result})
