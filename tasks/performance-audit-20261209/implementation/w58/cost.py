"""Include lead-in work. This is whole-primary-display composition, not private app CPU or energy."""
from pathlib import Path
import json,sys
from collections import Counter
h=Path(__file__).resolve().parent
sys.path.insert(0,str(h.parent/'w52'))
from trace52 import read,sha,group,xml,val,fmt
t=Path(sys.argv[1])/'timing'
r=read(h/'timing.json')
raw=read(t/'state.json')
a=read(h/'layers.json')
assert sha(t/'state.json')==r['source'] and a['timing']==sha(h/'timing.json')
def get(name):
    f=t/('metal-'+name+'.xml')
    assert sha(f)==a['source'][f.name]
    return list(xml(f))
drv=get('driver-intervals')
deps=group(get('object-dependency-chain-driver'),'block-id')
gpu=group(get('gpu-intervals'),'cmdbuffer-id')
def begin(x):return val(x,'start')
def finish(x):return begin(x)+val(x,'duration')
def union(spans):
    tail=-1
    total=0
    for start,end in sorted(spans):
        total+=max(0,end-max(start,tail))
        tail=max(tail,end)
    return round(total/1e6,5)
def sub(b):
    return Counter(fmt(x,'event-label').split()[0] for x in drv if fmt(x,'thread')==fmt(b,'thread') and fmt(x,'event-type')=='Command Encoder' and begin(b)<=begin(x) and finish(x)<=finish(b))
out=[]
unmatched={}
for i,(run,s) in enumerate(zip(r['runs'],raw['samples'],strict=True)):
    assert run['mode']==s['mode'] and (s['release']-s['inputs'][0]['arrival'])>.3
    zero=run['origin']
    if i:assert zero-r['runs'][i-1]['origin']>1500000000
    def ms(t):return round((t-zero)/1e6,5)
    def window(lo,hi):
        jobs=[];spans=[];total=Counter();drivers=[]
        for b in drv:
            if not lo<=ms(begin(b))<hi or fmt(b,'event-type')!='Command Buffer' or not fmt(b,'event-label').startswith('Compositor (com.apple.coreanimation.display.primary '):continue
            edge,=[z for z in deps[val(b,'connection-UUID')] if val(z,'in-time')==begin(b) and val(z,'out-time')==finish(b)]
            k=val(edge,'root-id')
            stage=sub(b)
            frag=[(begin(x),finish(x))for x in gpu[k] if fmt(x,'channel-name')=='Fragment']
            encoders=sum(v for label,v in stage.items() if label.startswith('coreanimation.'))
            if len(frag)!=encoders:
                unmatched[k]=dict(mode=s['mode'],start=ms(begin(b)),fragmentCount=len(frag),encoders=encoders)
            spans+=frag;total.update(stage);drivers.append((begin(b),finish(b)))
            jobs.append(dict(id=k,matched=k not in unmatched,start=ms(begin(b)),stages=stage,fragmentMS=union(frag)))
        return dict(rangeMS=[lo,hi],count=len(jobs),stages=total,fragmentCount=len(spans),fragmentMS=union(spans),driverMS=union(drivers),jobs=jobs)
    y=dict(mode=s['mode'])
    for key,lo,hi in [('lead',-1200,0),('input',0,120),('settle',120,300),('all',-1200,300)]:
        w=window(lo,hi);y[key]=w
        print(s['mode'],key,w['count'],w['fragmentCount'],w['fragmentMS'],w['driverMS'],w['stages'])
    print('first heavy',next((j for j in y['lead']['jobs']if j['stages']['coreanimation.offscreen-encoder']>=15),None))
    out.append(y)
(h/'cost.json').write_text(json.dumps(dict(timing=a['timing'],layers=sha(h/'layers.json'),runs=out,unmatched=unmatched),indent=1)+'\n')
assert not unmatched,unmatched
