"""For each condition, identify the exact pose chosen at the first two native render starts."""
from pathlib import Path
import sys
from gesture import read,ms,sha
import json
h=Path(__file__).resolve().parent
d=Path(sys.argv[1])/'matched'
r=read(d/'state.json')
p=read(d/'pipeline.json')
assert p['source']==sha(d/'state.json')
f=read(d/'display.json')['frames']
rows={a['k']:a for a in p['rows']}
first=f[0]['will']
out={}
for n,s in enumerate(r['samples'],1):
    t=s['inputs'][0]['planned']
    z=ms(first,t)
    arm='cached' if s['cached'] else 'baseline'
    chosen=[]
    for k,a in enumerate(f,1):
        if a['n']!=n or a['idx']>5:continue
        b=rows[k]
        assert b['table']==a['cmd'] and b['candidates']==1
        candidates=[i+1 for i,x in enumerate(s['inputs'])if a['m']==x['pose']]
        chosen.append(dict(idx=a['idx'],oldPose=a['m']==s['before']['camera'],pose=candidates,
             stable=a['m']==a['didM'] and a['p']==a['didP'] and a['m'][12:15]==a['p'][12:15],
             will=ms(a['will'],t),passes=b['passes'],swap=round(b['swap']+z,4),appMatch=b['appMatch']))
    out[arm]=dict(frames=chosen,inputs=[{k:ms(x[k],t)for k in ('planned','sent','arrival','begin','end')}for x in s['inputs'][:2]])
(h/'onset.json').write_text(json.dumps(out,indent=1)+'\n')
