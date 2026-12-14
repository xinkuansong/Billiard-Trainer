"""Compare the recorded camera state at the transition, independently of compiler timing."""
from callbacks import read,sha,ms,h,prior
from pathlib import Path
import json,sys
t=Path(sys.argv[1])
q=read(h/'transition.json')
out={}
for name,d in [('59 native',prior/'baseline'),('59 cached',prior/'cached'),('59 fixed',prior/'matched'),('60 fixed',t/'matched'),('60 combined',t/'cached'),('60 wake',t/'baseline')]:
    r=read(d/'state.json')
    assert q[name]['pid']==r['pid']
    x=[v for v in r['prep'] if v['event']=='will']
    did={v['id']-1:v for v in r['prep'] if v['event']=='did'}
    lib=q[name]['largeEvents'][0]
    if 'request' in r:
        k=next(j+1 for j,v in enumerate(x[:-1]) if v['time']>=r['request'] and x[j+1]['m']!=v['m'])
    else:
        k=next(j for j,v in enumerate(x) if v['id']==lib['prepId'])
    f=x[k]
    out[name]=dict(source=sha(d/'state.json'),pid=r['pid'],prepID=f['id'],samePreviousThree=x[k-3]['m']==x[k-2]['m']==x[k-1]['m'],
                   model=f['m'],position=f['p'][12:15],present=f['p'][12:15]==f['m'][12:15],
                   elapsed=ms(did[f['id']]['time'],f['time']),library=lib['prepId']==f['id'])
ref=out['59 native']['model']
for n,x in out.items():
    x['equalMatrix']=x['model']==ref
    print(n,x['equalMatrix'],x['present'],x['elapsed'],x['library'])
(h/'motion.json').write_text(json.dumps(out,indent=1)+'\n')
