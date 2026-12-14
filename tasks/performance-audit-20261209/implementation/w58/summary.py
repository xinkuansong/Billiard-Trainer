"""Report only the matched onset. The diagnostic pre-roll check has its own pass/fail result."""
from pathlib import Path
import hashlib,json,sys
p=Path(__file__).resolve().parent
def read(f):return json.loads(f.read_bytes())
def sha(f):return hashlib.sha256(f.read_bytes()).hexdigest()
def evidence(t):return Path((Path(t)/'run.txt').read_text().strip())/'evidence'
e,prev=map(evidence,sys.argv[1:3])
t=read(p/'timing.json');l=read(p/'layers.json');v=read(p/'visible.json');q=read(p/'quality.json')
g=read(p.parent/'w57/gate/quality.json')
assert sha(e/'state.json')==t['source']==q['sha']==v['source']
assert l['timing']==sha(p/'timing.json')==v['timing']
assert sha(prev/'state.json')==g['sha']
images={}
for phase in ['idle','down']:
    a=phase+'-1';b=phase+'-0'
    assert sha(prev/'result'/(a+'.png'))==g['png'][a] and sha(e/'result'/(b+'.png'))==q['png'][b]
    images[phase]={'W57':g['png'][a],'reference':q['png'][b],'candidate':q['png'][a]}
out={}
for r,w in zip(t['runs'],l['runs'],strict=True):
    m=r['mode'];first=r['rows'][:4]
    assert m==w['mode'] and all(x.get('appMatch') and x['candidates']==1 for x in first)
    poses=[x['input'] for x in first]
    counts=[x['passes']for x in first]
    for a,b in zip(first,w['rows'],strict=True):
        assert a['k']==b['frame'] and a['passes']==b['passes']
        assert a['passes']==sum(b['encoders'][k]for k in ['coreanimation.offscreen-encoder','coreanimation.assembly-encoder'])
    out[m]=dict(poses=poses,counts=counts,fragmentIntervals=sum(counts),sumPerFrameUnion=round(sum(x['fragMS']for x in first),5),
      intervals=[round(y['swap']-x['swap'],5) for x,y in zip(first,first[1:])],
      coverage=v['modes'][str(m)]['unique'],firstFrameMiss=first[0]['miss'],thirdFrameMargin=first[2]['margin'])
    print(m,out[m])
print('same PNG identity with W57', {k:len(set(row.values()))==1 for k,row in images.items()})
print('frame span ratio',out[1]['sumPerFrameUnion']/out[0]['sumPerFrameUnion'])
(p/'summary.json').write_text(json.dumps(dict(images=images,inputs={n:sha(p/n)for n in ('layers.json','timing.json','visible.json','quality.json')},modes=out),indent=1)+'\n')
