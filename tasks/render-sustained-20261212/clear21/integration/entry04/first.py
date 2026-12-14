"""W71 first-image attribution. All full images retained, no pass/fail crop."""
from pathlib import Path
import json, hashlib
from PIL import Image
import numpy as np

here=Path(__file__).resolve().parent
base=Path('output/performance-daily-wave71-20261214/device')
source=json.loads(Path('tasks/performance-audit-20261209/implementation/w71/result.json').read_bytes())
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def count(x):return int(np.count_nonzero(x))
def load(arm):
    folder=base/arm
    for f,h in source['runs'][arm]['sources'].items(): assert digest(folder/f)==h
    state=json.loads((folder/'state.json').read_bytes())
    im=Image.open(folder/'start.png')
    assert im.mode=='RGBA' and im.size==(1640,2360)
    return np.array(im,dtype='i2'),[state[k] for k in ['eye','forward','cameraFOV']],im.info
tags=['A1','B1','B2','A2']
frames,pose,profiles=zip(*(load(k) for k in tags))
assert all(p==pose[0] for p in pose) and all(p==profiles[0] for p in profiles)
outside=np.ones((2360,1640),bool)
outside[1558:1737,726:914]=False
pairs={}
for i in range(4):
    for j in range(i+1,4):
        name=tags[i]+tags[j]
        dx=np.abs(frames[i]-frames[j]).max(2)
        pairs[name]=dict(full=count(dx),peak=int(dx.max()),outside=count(dx[outside]),outsidePeak=int(dx[outside].max()))
a,b,c,d=frames
isolated=(b==c).all(2)&(c==d).all(2)&(a!=d).any(2)&outside
assert count(isolated)==pairs['A1A2']['outside']
delta=(a-d)[isolated]
y,x=np.where(isolated)
output=dict(cueBoxInclusive=[726,913,1558,1736],posesEqual=True,metadataEqual=True,pairs=pairs,
    onlyA1Outside=count(isolated),bounds=[int(x.min()),int(x.max()),int(y.min()),int(y.max())],
    byPeak=np.bincount(np.abs(delta).max(1)).tolist(),positiveRGBA=(delta>0).sum(0).tolist(),
    negativeRGBA=(delta<0).sum(0).tolist(),singleChannel=count(np.count_nonzero(delta,axis=1)==1),
    verticalQuarters=[count(s) for s in np.array_split(isolated,4,axis=0)])
(here/'first.json').write_text(json.dumps(output,indent=2)+'\n')
print(output)
