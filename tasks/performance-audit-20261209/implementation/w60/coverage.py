"""Explain the strict direction count without changing the W59 match criteria."""
from callbacks import h,modes,ms,read,sha
import sys,json
from pathlib import Path
d=Path(sys.argv[1])
raw=read(d/'state.json')
a=read(d/'display.json')
summary=read(h/'results.json')
assert sha(d/'display.json')==summary['display']
out={}
for name,s in zip(modes,raw['samples'],strict=True):
    frames={x['idx']:x for x in a['frames'] if x['n']==s['n']}
    swaps=[x for x in read(d/(name+'.json')) if x['swap']<=summary[name]['heldBeforeEnd']]
    groups={k:[]for k in ['confirmed','presentationOrModelUnstable','earlierThanCompletion','noWillMatch']}
    for i,t in enumerate(s['inputs'],1):
        before=[v for v in swaps if frames[v['frame']]['m']==t['pose']]
        direct=[v for v in before if v['input']==i]
        key='confirmed' if direct else 'noWillMatch' if not before else 'presentationOrModelUnstable' if not any(v['stable']for v in before) else 'earlierThanCompletion'
        groups[key].append(i)
    assert groups['confirmed']==sorted(summary[name]['ids'])
    out[name]=groups
    print(name,{k:len(z)for k,z in groups.items()})
(h/'coverage.json').write_text(json.dumps(out,indent=1)+'\n')
