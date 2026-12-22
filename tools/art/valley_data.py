"""Read the same SHU5 grid and GSF1 placements used in the valley campaign."""
from pathlib import Path
import json
import struct
import zlib
import numpy as np

VALLEY=Path(__file__).resolve().parents[2]/"valley"
TERRAIN=VALLEY/"shu.bin"
TARGET=VALLEY/"groves.bin"
WORLD=json.loads((VALLEY/"regions.json").read_text(encoding="utf-8"))
SITES=json.loads((VALLEY/"sites.json").read_text(encoding="utf-8"))[:-1]
BANDS=("Pine","Poplar","Willow","Apple","Shrub","Rush","Flowers","Grass","Crag","Pebble")
PINE,POPLAR,WILLOW,APPLE,SHRUB,RUSH,FLOWERS,GRASS,CRAG,PEBBLE=range(len(BANDS))


def packet(f):
    size,count=struct.unpack("<II",f.read(8))
    data=zlib.decompress(f.read(count))
    assert len(data)==size
    return data


def terrain(source=TERRAIN):
    with source.open("rb") as f:
        assert struct.unpack("<4sIf",f.read(12))==(b"SHU5",3072,592.)
        height=np.frombuffer(packet(f),"<f4").reshape((3073,3073))
        bio=np.frombuffer(packet(f),"u1").reshape((3073,3073,4))
        paths=np.frombuffer(packet(f),"u1").reshape((3073,3073,4))
    return height,bio,paths


def lattice(coord):
    linear=np.clip(coord,-80.,80.)
    return 1536.+linear*6.4+(coord-linear)*2.


def indices(x,z):
    return np.floor(lattice(z)+.5).astype(int),np.floor(lattice(x)+.5).astype(int)


def altitude(h,x,z):
    u,v=lattice(x),lattice(z)
    i,j=u.astype(int),v.astype(int)
    a,b=u-i,v-j
    return ((1.-b)*((1.-a)*h[j,i]+a*h[j,i+1])+b*((1.-a)*h[j+1,i]+a*h[j+1,i+1]))
