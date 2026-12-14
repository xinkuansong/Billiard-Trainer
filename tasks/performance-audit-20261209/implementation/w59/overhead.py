"""Account for native main-display composition including page entry. Count unmatched encoders explicitly."""
from pathlib import Path
import json,sys
from collections import Counter
h=Path(__file__).resolve().parent
sys.path.insert(0,str(h.parent/'w52'))
from trace52 import read,sha,group,xml,val,fmt
ref=(h.parent/'w58/cost.py').read_text()
defs=ref[ref.index('def begin('):ref.index('out=[]')]
score=ref[ref.index('    def ms(t)'):ref.index('    y=dict(')]
exec(defs)
out={}
for name in ('baseline','cached'):
    d=Path(sys.argv[1])/name
    t=d/'timing'
    if not (t/'joined.json').exists():continue
    raw=read(d/'state.json')
    j=read(t/'joined.json')
    assert j['raw']==sha(t/'state.json') and raw['pid']==j['pid']
    files={}
    def load(k):
        f=t/('metal-'+k+'.xml')
        files[f.name]=sha(f)
        return list(xml(f))
    drv=load('driver-intervals')
    deps=group(load('object-dependency-chain-driver'),'block-id')
    gpu=group(load('gpu-intervals'),'cmdbuffer-id')
    unmatched={}
    s=dict(mode=name)
    start=next(a['t']for a in raw['events'] if a['type']=='pan')
    entry=raw['start3D']if raw['toggle'] else raw['entry']
    stamp=lambda t:round((t+j['offset'])*1e9)
    zero=stamp(start)
    exec('if True:\n'+score)
    y=out[name]=dict(pid=j['pid'],state=sha(d/'state.json'),source=files,unmatched=unmatched)
    for label,lo,hi in [('entry',entry,entry+.50),('before',start-1.2,start),('press',raw['touch'],start),
        ('first120',start,start+.120),('first300',start,start+.300),('steady',start+.3,start+1.3),
        ('gesture',start,raw['release']),('end',raw['release'],raw['release']+.3)]:
        assert hi<=raw['release'] or label in ['end','entry']
        w=y[label]=window(ms(stamp(lo)),ms(stamp(hi)))
        w['mismatch']=[a['id']for a in w['jobs'] if not a['matched']]
        w['offscreen']=w['stages'].get('coreanimation.offscreen-encoder',0)
        print(name,label,w['count'],w['fragmentCount'],w['offscreen'],w['fragmentMS'],w['driverMS'],w['mismatch'])
    print('unmatched',unmatched)
    (t/'cost.json').write_text(json.dumps(y,indent=1)+'\n')
if len(out)==2:
    for a in out.values():
        for w in a.values():
            if type(w)==dict and 'jobs'in w:del w['jobs']
    (h/'cost.json').write_text(json.dumps(out,indent=1)+'\n')
