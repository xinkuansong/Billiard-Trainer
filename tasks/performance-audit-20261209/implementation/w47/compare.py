"""No timing tolerances. Compare every Float bit recorded for the same inputs on the same iPad."""
import json,sys,hashlib
from pathlib import Path
base=Path(__file__).resolve().parent
home=Path(sys.argv[1]).resolve()
ev=Path((home/'run.txt').read_text().strip())/'evidence'
read=lambda f: json.loads(f.read_bytes())
sha=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
arms=sys.argv[2:] or ['A','B']
deltas=read(ev/'input.json')
assert len(deltas)==78
out={'run':ev.parent.name,'pagePatch':sha(home/'native/candidate.patch'),'models':{},'fixed':sha(ev/'input.json'),'checks':{}}
assert sha(base/'candidate.patch')==out['pagePatch']
def check(key,value):
    out['checks'][key]=bool(value)
def cmp(key,x,y):
    check(key,x==y)
    if x!=y:
        out.setdefault('differences',{})[key]=[k for k in sorted(set(x)|set(y)) if k not in x or k not in y or x[k]!=y[k]]
ref=None
for arm in arms:
    folder=home/arm
    f=folder/'result/state.json'
    src=read(f)
    pid=read(folder/'launch.json')['result']['process']['processIdentifier']
    assert src['status']=='done' and src['pid']==pid and src['control']==(arm=='A')
    p=src['steps']
    c=src['counts']
    final=src['final']
    assert len(p)==159 and set(final)=={'before','release','wheel','cancel','restart'}
    check(arm+'.inputs',[e['delta'] for e in p[:78]]==deltas)
    check(arm+'.requestPerStep',all(e['requests']==1 for e in p[:78]))
    check(arm+'.held',all(e['table'] and not e['wheel'] and not e['closeupEnabled'] and e['free'] and e['first'] for e in p[:78]))
    check(arm+'.wheelInput',all(e['wheel'] and not e['table'] for e in p[78:80]))
    check(arm+'.wheelHandoff',src['gainOnHandoff']==p[77]['gain']==final['release']['wheelGain'] and len(set(e['gain'] for e in p[:78]))>=2)
    check(arm+'.on',all(e['table'] and e['closeupEnabled'] for e in p[80:-1]) and c['loupe']['visible']>0 and src['hasSnapshot'])
    check(arm+'.off',not p[-1]['closeupEnabled'] and not final['restart']['closeupEnabled'] and c['pan']['visible']==0)
    check(arm+'.scope',all(v['published']==v['forwarded']+v['filtered'] for v in c.values()) and c['wheel']['filtered']==c['loupe']['filtered']==0 and (c['pan']['filtered']==0 if arm=='A' else c['pan']['filtered']>0))
    check(arm+'.idle',src['idle'] and src['foreground'])
    check(arm+'.release',c['release']['intents']==79)
    check(arm+'.cancel',c['cancel']['intents']==79 and not final['cancel']['table'] and c['restart']['intents']==2)
    check(arm+'.complete',all(all(e.get(k) for k in ('feasible','current','complete','cue','final')) and not any(e[k] for k in ('table','wheel','computing','busy')) and e['gain']==e['wheelGain'] for e in final.values()))
    check(arm+'.immediateCamera',p[77]['camera']==final['release']['camera'])
    check(arm+'.immediateDirection',p[77]['direction']==final['release']['direction'])
    out['models'][arm]={'pid':pid,'stateSHA256':sha(f),'elapsed':src['elapsed'],'counts':c,'gains':sorted({e['gain'] for e in p[:78]}),'snap':src['hasSnapshot'],'paths':{k:[len(e.get('cue',[])),len(e.get('object',[])),sum(map(len,e.get('extra',{}).values())),len(e.get('final',{})),len(e.get('events',[])),len(e['hudCue'])] for k,e in final.items()},'images':{k:sha(folder/'result'/(k+'.png')) for k in src['captures']}}
    if ref is None:ref=src;continue
    for k in ['visibleBalls','dimensions','mode']:
        check('paired.'+k,ref[k]==src[k])
    for i,j,name in [(0,78,'pan'),(78,80,'wheel'),(80,158,'loupe'),(158,159,'restart')]:
        diff={n:[k for k in set(a)|set(b) if a.get(k)!=b.get(k)] for n,(a,b) in enumerate(zip(ref['steps'][i:j],p[i:j]),i) if a!=b}
        check('paired.'+name,not diff)
        if diff:out.setdefault('steps',{})[name]=diff
    for key in final:cmp('settled.'+key,ref['final'][key],final[key])
    check('benefit.page',c['pan']['pages']<ref['counts']['pan']['pages'] and c['pan']['draws']<ref['counts']['pan']['draws'])
out['failed']=[k for k,v in out['checks'].items() if not v]
(base/('checks-'+''.join(arms)+'.json')).write_text(json.dumps(out,indent=1)+'\n')
print(out['failed'],out.get('differences'),list(out.get('steps',{})))
for k,m in out['models'].items():print(k,m['counts']['pan'],m['paths']['release'],m['gains'])
assert not out['failed']
