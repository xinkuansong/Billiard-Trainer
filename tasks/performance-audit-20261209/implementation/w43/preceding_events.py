"""New question for saved W42: do UI queue sleeps require a preceding solve delivery?
Partition by observed events only. A preceding event does not establish causality.
"""
from pathlib import Path
import collections, hashlib, json, sys
home=Path(__file__).resolve().parent
ev=Path(sys.argv[1])
previous=home.parent/'w42'
def load(p): return json.loads(p.read_bytes())
def digest(p): return hashlib.sha256(p.read_bytes()).hexdigest()
trace=load(previous/'blocked.json')
alignment=load(previous/'alignment.json')
raw=ev/'T1/motion.json'
assert trace['run']==alignment['run']==ev.parent.name=='e31b14c725de4528b5cbc0610c88a097'
assert digest(raw)==alignment['motionSha']==load(ev.parent/'run.json')['evidence_sha256']['T1/motion.json']
events=load(raw)['events']
start=next(r['t'] for r in events if r['k']=='pan41')
def ms(t):return round((t-start)*1000,6)
def times(k):return [ms(r['t']) for r in events if r['k']==k]
def spans(name):return [ms(r['end']) for r in events if r['k']=='span' and r['main'] and r['name']==name]
markers=dict(input=times('input'),delivery=spans('delivery'),updateUIView=spans('updateUIView'),tick=times('tick41'))
roots=trace['roots']
def counts(a,b):
    return {k:sum(a<=t<b for t in ts) for k,ts in markers.items()}
last=0
rows=[]
for r in roots:
    assert last<=r['a']<r['b']<=alignment['release']
    assert not any(counts(r['a'],r['b']).values())
    before=counts(last,r['a'])
    rows.append(dict(previousEnd=last,currentStart=r['a'],currentEnd=r['b'],cmd=r['cmd'],
                     preceding=before,queueMs=r['queueMs']))
    last=r['b']
assert abs(sum(r['queueMs'] for r in rows)-trace['all']['queueMs'])<.00001
def summarize(rs):
    return dict(roots=len(rs),sleeping=sum(r['queueMs']>0 for r in rs),
                queueMs=round(sum(r['queueMs'] for r in rs),6),
                totals={k:sum(r['preceding'][k] for r in rs)for k in markers})
def category(i,d):return [r for r in rows if bool(r['preceding']['input'])==i and bool(r['preceding']['delivery'])==d]
groups={k:summarize(category(*v)) for k,v in dict(inputOnly=(True,False),both=(True,True),deliveryOnly=(False,True),neither=(False,False)).items()}
result=dict(run=trace['run'],motion=digest(raw),blocked=digest(previous/'blocked.json'),alignment=digest(previous/'alignment.json'),
            interval='previous UI root end (or first pan) inclusive to current root start exclusive, ms',
            all=summarize(rows),byInputAndDelivery=groups,noDelivery=summarize([x for x in rows if not x['preceding']['delivery']]),
            afterLastRoot=counts(last,alignment['release']),rows=rows)
(home/'preceding_events.json').write_text(json.dumps(result,indent=2)+'\n')
print({k:v for k,v in result.items()if k not in ['rows','blocked','alignment','motion']})
