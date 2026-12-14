"""Decompose archived end-of-pan events. This does not replay gestures."""
from pathlib import Path
import json, hashlib

if not __debug__:
    raise RuntimeError("Requires assertions")
here=Path(__file__).resolve().parent

def only(seq):
    assert len(seq)==1,seq
    return seq[0]

def dt(a,b):
    return round((a-b)*1000,4)

def audit(file):
    ref=json.loads((here.parent/'tail'/file).read_text())
    raw=(Path(ref['run'])/'d24-2.json').read_bytes()
    assert hashlib.sha256(raw).hexdigest()==ref['sha']['d24-2.json']
    data=json.loads(raw)
    assert data['overflow']==0 and data['pid']==ref['pid']
    rows=sorted(data['rows'],key=lambda row:row['t'])
    releases=[r for r in rows if r['name']=='pan' and r['a']==3]
    assert len(releases)==2
    result={}
    for k,end in zip(('1','3'),releases):
        src,t=end['source'],end['t']
        def pick(key):
            return [r for r in rows if r['name']==key and r['source'] in (0,src) and t-1<r['t']<t+0.85]
        def at(key,gen):
            return only([r for r in pick(key) if r['a']==gen])
        last=[r for r in pick('aim') if r['t']<t][-1]
        assert last['c']==int(k)
        before=[r for r in pick('current') if last['t']<r['t']<t][-1]
        after=only([r for r in pick('current') if r['t']>=t])
        prev,g=before['a'],after['a']
        assert g==prev+1 and g==ref['gestures'][k]['generation']
        q0,q=at('queued',prev),at('queued',g)
        assert last['t']<q0['t']<before['t']<t<q['t'] and q['b']==q0['b'] and q['c']==q0['c']
        assert not [r for r in pick('aim') if last['t']<r['t']<=after['t']]
        touched={}
        for gen in [prev,g]:
            d=at('delivery',gen)
            assert d['b']==gen and at('preview',gen)['b']==gen
            node=at('attached',gen)
            assert node['b']>0 and node['c']>0
            draws=[]
            for w in pick('willNode'):
                if w['b']!=gen or w['c']!=node['c'] or w['t']<at('applied',gen)['t']:continue
                done=at('didNode',w['a'])
                if done['b']==gen and done['c']==node['c']:
                    draws.append((dt(w['t'],t),dt(done['t'],t)))
            assert draws
            touched[gen]=draws
        prior=[p for p in touched[prev] if p[1]<0]
        assert prior
        s=at('solved',g)
        delivery=at('delivery',g)['t']
        applied=at('applied',g)['t']
        moments=[t,q['t'],s['b'],s['c'],s['t'],delivery,applied]
        assert sorted(moments)==moments
        wills=[x for x in pick('will') if t<x['t']<applied]
        result[k]=dict(lastAim=dt(last['t'],t),prevGen=prev,prevApplied=dt(at('applied',prev)['t'],t),
            prevDrawsBeforeRelease=prior,prevQueue=dt(q0['t'],t),gen=g,previewEpoch=q['b'],ballCount=q['c'],
            releaseToQueue=dt(q['t'],t),queueWait=dt(s['b'],q['t']),solve=dt(s['c'],s['b']),
            mainDeliveryGap=dt(delivery,s['t']),application=dt(applied,delivery),
            delivery=dt(delivery,t),applied=dt(applied,t),firstNewDraw=touched[g][0],
            lastWillBeforeApply=dt(wills[-1]['t'],t),newDrawsBeforeIdle=sum(w[1]<ref['gestures'][k]['idle'][0] for w in touched[g]))
    return result
print(json.dumps({file:audit(file) for file in ('frames.json','trial.json')},indent=2))
