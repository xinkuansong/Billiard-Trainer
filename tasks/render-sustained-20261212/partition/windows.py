"""Durations in historic teaching exports. Not an estimate of live reuse."""
from pathlib import Path
import itertools,json,hashlib
out={}
for k in ['mesh-ab-r1','r1']:
    folder=Path('output/motion-experiment-20261010')/k
    hashes={}
    def read(f):
        data=(folder/(f+'.json')).read_bytes()
        hashes[f]=hashlib.sha256(data).hexdigest()
        return json.loads(data)
    frames=read('camera-frames')['frames']
    t=read('timeline')
    assert len(frames)==t['frames']
    total=pairs=0
    runs=[]
    for i in range(1,4):
        phase={p['phase']:p['frame'] for p in t['phases'] if p['shot']==i}
        f=frames[phase['motion-aim']:phase['settled']]
        groups=[len(list(g))for _,g in itertools.groupby(f)]
        total+=len(f)-1
        pairs+=len(f)-len(groups)
        runs.append(dict(length=len(f),unchanged=[v for v in groups if v>1]))
    out[k]=dict(hashes=hashes,fps=t['fps'],runs=runs,pairs=pairs,total=total)
    print(k,runs,pairs,total)
Path(__file__).with_name('windows.json').write_text(json.dumps(out,indent=1)+'\n')
