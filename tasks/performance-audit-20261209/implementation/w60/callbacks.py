"""Compare callback data before waiting for the Metal export. Retain unmatched or misordered inputs."""
from pathlib import Path
import json,sys,hashlib
h=Path(__file__).resolve().parent
old=h.parent/'w59'
prior=Path('output/performance-daily-wave59-20261214')
sys.path.insert(0,str(old))
from gesture import read,sha,ms,stats
modes=['wake','original','both']
if __name__=='__main__':
    d=Path(sys.argv[1])
    r=read(d/'state.json')
    assert r['status']=='matched' and r['native'] and not r['direct']
    assert sha(prior/'matched/state.json')==read(old/'controlled.json')['source']
    assert sha(prior/'baseline/state.json')==read(old/'gesture.json')['baseline']['sha']
    base=read(prior/'matched/state.json')
    source=[v for v in read(prior/'baseline/state.json')['events'] if v['type']=='aim']
    assert r['offsets']==base['offsets'] and r['deltas']==base['deltas'] and len(r['samples'])==len(modes)
    ref=r['samples'][1]
    def diff(a,b):return sorted(k for k in set(a)|set(b) if a.get(k)!=b.get(k))
    out=dict(pid=r['pid'],source=sha(d/'state.json'),before=r['environment'],end=r['end'],rate=r['rate'],msaa=r['msaa'])
    for key,s in zip(modes,r['samples'],strict=True):
        x=s['inputs']
        assert len(x)==len(source)==51
        z=x[0]['planned']
        w=[e for e in r['frames'] if e['n']==s['n'] and e['event']=='will']
        times=[dict(stage=v['stage'],after=v['delayed'],at=ms(v['t'],z))for v in s['wake']]
        wake=s['wake'][-1]['t'] if times else None
        a=out[key]=dict(hosts=s['hosts'],cached=s['cached'],rest=s['rest'],thermal=s['env']['thermal'],events=times,
            firstEnd=ms(x[0]['end'],z),wakeToWill=ms(w[0]['time'],wake)if wake else None,
            firstReads=[dict(will=ms(v['time'],z),old=v['m']==s['before']['camera'],new=[t['index']for t in x if t['pose']==v['m']],present=v['m'][12:15]==v['p'][12:15])for v in w[:4]],
            count=len(s['accepted']),deltaEqual=s['accepted']==base['deltas'],
            differingInputs=[i for i,(v,t) in enumerate(zip(x,source,strict=True),1)if (t['aim'],t['pose'])!=(v['aim'],v['pose'])],
            controlFields={k:diff(s[k],ref[k])for k in ('before','pressed','after')},
            vs59={k:diff(s[k],base['samples'][1][k])for k in ('before','pressed','after')},
            activeAll=all(v['drag'] and v['first'] and v['free'] for v in x),
            current=s['after'].get('current'),complete=s['after'].get('complete'),released=not s['after']['table'],
            queue=stats(ms(v['arrival'],v['sent'])for v in x),elapsed=stats(ms(v['end'],v['arrival'])for v in x),
            sent=stats(ms(v['sent'],v['planned'])for v in x))
        print(key,a['hosts'],a['events'],a['firstReads'][:2],a['differingInputs'],a['controlFields'],a['vs59'])
    (h/'observed.json').write_text(json.dumps(out,indent=1)+'\n')
