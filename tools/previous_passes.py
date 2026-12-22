"""Reproduce the compatibility table. Requires the local Git history and NumPy."""
from collections import deque
from io import BytesIO
from pathlib import Path
import hashlib
import struct
import subprocess
import zlib
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
WIDTH=673
HALF=WIDTH//2


def navigation(revision,digest):
    payload=subprocess.check_output(["git","show",revision+":valley/shu.bin"],cwd=ROOT)
    assert hashlib.sha256(payload).hexdigest()==digest
    f=BytesIO(payload)
    assert f.read(4)==b"SHU5"
    f.seek(12)
    for _ in range(4):
        _,size=struct.unpack("<II",f.read(8))
        f.seek(size,1)
    size,n=struct.unpack("<II",f.read(8))
    assert size==WIDTH**2
    return np.frombuffer(zlib.decompress(f.read(n)),np.uint8).reshape((WIDTH,WIDTH))


old=navigation("386fcf7","d4cb269c3f9550f4e4e36e42f75aa5eb2b8bc35c640da3e8e61042d21c141fbd")
new=navigation("a87a89c","422d037cad915a371273c4618886c77cb50f821de47a0caec16a7374e245fbc4")
original=(old&15)>=3
current=(new&15)>=3
entries=[]
for i,j in zip(*np.nonzero(original&~current)):
    queue=deque([(i,j,0)])
    reached={(i,j)}
    # A formerly passable trail without diagonals, river links or a border
    # crossing. Keep the full path within the previous access policy.
    while queue:
        y,x,dist=queue.popleft()
        if current[y,x] and abs(x-HALF)<=335 and abs(y-HALF)<=220:
            assert dist<=2
            entries.append(f"{i*WIDTH+j}:{y*WIDTH+x}")
            break
        for u,v in [(y,x-1),(y,x+1),(y-1,x),(y+1,x)]:
            if (u,v) in reached or u<0 or u>=WIDTH or v<1 or v>=WIDTH-1 or not original[u,v]:
                continue
            if (old[u,v]&16)!=(old[i,j]&16) or (new[u,v]&16)!=(old[i,j]&16): continue
            reached.add((u,v))
            queue.append((u,v,dist+1))
    else:
        raise ValueError((i,j))
assert len(entries)==111
p=ROOT/"valley/previous_passes.gd"
rows=[", ".join(entries[i:i+6]) for i in range(0,len(entries),6)]
source=p.read_text(encoding="utf-8").split("const NEAREST")[0]
p.write_text(source+"const NEAREST:={\n\t"+",\n\t".join(rows)+"\n}\n",encoding="utf-8",newline="\n")
print("Former trail cells",len(entries))
