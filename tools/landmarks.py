"""Optional acceleration for the exact route search. Python, NumPy and SciPy.
Run after shu.py. Only immutable terrain is considered here. In-game camps
and temporary closures can increase distance but cannot bypass obstacles.
"""
from pathlib import Path
import json
import hashlib
import struct
import sys
import zlib
import numpy as np

BASE = Path(__file__).resolve().parents[1]
sys.path.append(str(BASE / "builds" / "bake_tools"))
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import dijkstra

def terrain():
    path = Path(sys.argv[2]) if len(sys.argv)>2 else BASE / 'valley' / 'shu.bin'
    with path.open('rb') as f:
        assert f.read(4) == b'SHU5'
        f.seek(12)
        for _ in range(4):
            raw, size = struct.unpack('<II',f.read(8))
            f.seek(size,1)
        raw, size = struct.unpack('<II',f.read(8))
        return np.frombuffer(zlib.decompress(f.read(size)),dtype=np.uint8).copy()

nav = terrain()
width = int(np.sqrt(nav.size))
half = width//2
data = json.loads((BASE / 'valley' / 'regions.json').read_text(encoding='utf8'))
links = [[-5,0,5,0,False],[-12,26,4,26,True]]+[span[1:] for span in data['crossings']]
pivots = [(-11,10),(-12,26),(-7,-115),(-18,137),(24,-3),(41,-48),
          (-294,155),(-188,186),(-318,-187),(302,-175),(315,168),
          (-111,-207), (76,180), (270,-15), (-180,-90), (74,-180)]
pivots += [(s['x'],s['z']+6) for s in data['districts']+data['clans']]

def cell(x,z):
    return x+half+(z+half)*width

def tables(open_access):
    w = (nav & 15).reshape(width,width)
    if not open_access:
        w[nav.reshape(w.shape)&16!=0] = 0
    w[[0,-1],:] = 0
    w[:,[0,-1]] = 0
    w = w.ravel()
    valid = w>=3
    start = np.flatnonzero(valid)
    origins,ends,costs = [],[],[]
    for offset in (1,width,width+1,width-1):
        ok = valid[start+offset]
        diagonal = offset not in (1,width)
        if diagonal:
            ok &= valid[start+width] & valid[start+offset-width]
        a = start[ok]
        b = a+offset
        origins.append(a)
        ends.append(b)
        costs.append((w[a]+w[b])*(np.sqrt(2) if diagonal else 1)/8.)
    for x,z,u,v,ford in links:
        a,b = cell(x,z),cell(u,v)
        if not valid[a] or not valid[b]: continue
        origins.append([a])
        ends.append([b])
        costs.append([np.hypot(u-x,v-z)*(1 if ford else .75)+(8 if ford else 0)])
    g = csr_matrix((np.concatenate(costs),(np.concatenate(origins),np.concatenate(ends))),shape=(nav.size,nav.size))
    ids = [cell(x,z) for x,z in pivots if valid[cell(x,z)]]
    g = (g + g.T).tocsr()
    print('Policy', open_access, len(ids), 'landmarks',g.nnz,'directed edges',flush=True)
    for idx in ids:
        dist = dijkstra(g,directed=True,indices=idx)
        # Fixed point keeps two bytes per cell. The game subtracts one tick
        # from each bound to compensate for rounding at the two endpoints.
        yield np.minimum(dist*64.,65535.).astype('<u2').tobytes()

path = Path(sys.argv[1]) if len(sys.argv)>1 else BASE / 'valley' / 'landmarks.bin'
with path.open('wb') as f:
    f.write(struct.pack('<4sI',b'ALT2',width)+hashlib.sha256(nav.tobytes()).digest())
    for policy in (False,True):
        result = list(tables(policy))
        f.write(struct.pack('<I',len(result)))
        for page in result:
            blob = zlib.compress(page,6)
            f.write(struct.pack('<I',len(blob)))
            f.write(blob)
print(path,path.stat().st_size,flush=True)
