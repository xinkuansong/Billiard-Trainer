"""Align existing and current native compiler runs to first aim. Include preparation, not just the visible hitch."""
from callbacks import prior,h,ms,sha,read
import sys,json
from pathlib import Path
sys.path.insert(0,str(h.parent/'w52'))
from trace52 import fmt,val,xml
t=Path(sys.argv[1])
out={}
for name,d in [('59 native',prior/'baseline/timing'),('59 cached',prior/'cached/timing'),('59 fixed',prior/'matched'),('60 fixed',t/'matched'),('60 combined',t/'cached/timing'),('60 wake',t/'baseline/timing')]:
    r=read(d/'state.json');p=read(d/'display.json')
    assert p['raw']==sha(d/'state.json') and p['pid']==r['pid']
    path=d/'graphics-compiler-activity-intervals.xml'
    intervals=[v for v in xml(path) if fmt(v,'process').endswith('('+str(r['pid'])+')')]
    matched='events' not in r
    samples=[]
    for s in r['samples']:
        z=s['inputs'][0]['planned'] if matched else r['events'][0]['t']
        frames=sorted([v for v in r['frames'] if v['n']==s['n']and v['event']=='will'],key=lambda f:f['id'])
        did=sorted([v for v in r['frames'] if v['n']==s['n']and v['event']=='did'],key=lambda f:f['id'])
        rows=[dict(at=ms(val(v,'start')/1e9-p['offset'],z),duration=round(val(v,'duration')/1e6,5),activity=fmt(v,'program-type').split(' (')[0])for v in intervals]
        during=[v for v in rows if -400<v['at']<ms(s['release'],z)+300]
        libs=[v for v in rows if v['activity']=='Create MTLibrary' and v['duration']>10]
        sample=dict(n=s['n'],firstWill=ms(frames[0]['time'],z),firstDid=ms(did[0]['time'],z),during=during,longLibraries=libs)
        samples.append(sample)
        print(name,s['n'],round(sample['firstDid']-sample['firstWill'],2),len(during),[(round(x['at'],2),round(x['duration'],2))for x in during if x['duration']>=1][:12],len(libs))
    out[name]=dict(pid=r['pid'],source=sha(path),state=p['raw'],samples=samples)
(h/'compiler.json').write_text(json.dumps(out,indent=1)+'\n')
