"""Reconcile W70 command times. No GPU or device use. From this directory run python3 -B startup.py."""
from pathlib import Path
import json, statistics as stats, hashlib
if not __debug__:
    raise RuntimeError("Assertions required")
root=Path(__file__).resolve().parents[3]
run=root/'output/local-test-runs/34e5d576c81344f6bca19c33c77286c2'
sealed=json.loads((run/'run.json').read_bytes())['evidence_sha256']
def load(name):
    data=(run/'evidence'/name).read_bytes()
    assert hashlib.sha256(data).hexdigest()==sealed[name]
    return json.loads(data)
base=load('Lamps/setup.json')
r=load('Lamps/result.json')
q=load('Lamps/qualification.json')
assert r['pid']==base['pid']==q['pid']==1286
assert r['frames']==q['frames'] and len(r['frames'])==134
assert all(v['ref']==v['sha'] and v['ok'] for v in r['frames'])
assert [(v['index'],v['stage']) for v in r['frames'][:129]]==[(i,stage) for i in range(43) for stage in 'NCA']
assert [v['stage'] for v in r['frames'][129:]]==['contact','ball','camera','onlyBalls','onlyCamera']
def ms(x,y):
    return 1000*(y-x)
def timings(t):
    a,b,*tail=t
    if len(t)==6:
        begin,enc,submitted,end=tail
        assert begin<=enc<=submitted<=a
    else:
        draw,finish,begin,path,end=tail
        assert begin<=draw<=a and b<=finish<=end
    assert begin<=a<b<=end
    return dict(total=ms(begin,end),beforeGPU=ms(begin,a),gpu=ms(a,b),afterGPU=ms(b,end))
assert r['cold']==base['cold']
cold,hot=timings(r['cold']),[timings(v) for v in r['hot']]
orig,read=timings(base['firstA']),timings(base['firstC'])
assert base['firstA'][5]==0 and base['firstC'][5]==1
def bucketed(tag):
    byarm={key:[[] for i in range(43)] for key in ('A',tag)}
    for v in r['samples']:
        if v['tag']!=tag:continue
        assert len(v['times'])==v['hi']-v['lo']
        for j,t in enumerate(v['times'],v['lo']):
            assert t[5]==int(v['arm']!='A')
            byarm[v['arm']][j].append(timings(t)['gpu'])
    assert all(len(g)==2 for rows in byarm.values() for g in rows)
    return [[stats.mean(g) for g in byarm[k]] for k in ('A',tag)]
a,c=bucketed('C')
warm=stats.median(o['gpu'] for o in hot)
def model(skip,charge,firstRead):
    costs=a[:skip]+[firstRead if firstRead else c[skip]]+c[skip+1:]
    return charge+sum(costs)
loaded=load('summary22.json')
assert abs(model(0,cold['gpu'],read['gpu'])-loaded['cost']['coldSeedPlusFirstReadMS'])<.00001
assert abs(model(1,warm,None)-loaded['cost']['cost43']['hotOriginalFirst']['gpuMS'])<.00001
# A warm-up that runs late loses all savings before the first available pose.
results=dict(unit='ms',coldProducer=cold,firstOriginal=orig,firstConsumer=read,
    hotProducerMedians={k:stats.median(v[k] for v in hot) for k in cold},
    isolatedWallSum=cold['total']+read['total'],gpuOfFirstTwo=cold['gpu']+read['gpu'],
    observedSpanWithChecks=ms(r['cold'][2],base['firstC'][6]),
    firstUseModel43=model(0,cold['gpu'],read['gpu']),reference43=sum(a),
    hotModel43={i:model(i,warm,None) for i in [0,1,10,20,30,40,41,42]})
if __name__=='__main__':
    print(json.dumps(results,indent=2))
