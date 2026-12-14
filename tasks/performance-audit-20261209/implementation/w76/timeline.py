"""Locate view changes and last matching first-shot rest nodes before any additional input."""
from pathlib import Path
import json,sys,math,hashlib,struct
assert __debug__
p=Path(sys.argv[1])
read=lambda f:json.loads(f.read_bytes())
src=read(p/'incident.json')
assert not src['accept']
out={}
for tag,v in src['runs'].items():
    d=p/'device'/tag
    for k,sha in v['sha'].items():assert hashlib.sha256((d/k).read_bytes()).hexdigest()==sha
    b,s=read(d/'block.json'),read(d/'state.json')
    a,c,t=[i['t']for i in b['inputs'][:3]]
    second=next((z['t']for z in b['inputs']if z['action']=='strike'and z['t']>t),None)
    bound=second or s['tick']
    ledger=read(p/('incident-'+tag+'.json'))
    w=sorted((q for q in b['events']if q['event']=='will'),key=lambda e:e['start'])
    assert all(x['start']==z['will'] for x,z in zip(w,ledger,strict=True))
    assert s['samples'][2]['nodes']==s['samples'][3]['nodes']
    assert s['samples'][3]['t']<bound
    firstEnd=[s['samples'][2]['nodes'][k]for k in s['keys65']]
    pos=[z for z in ledger if z.get('matched') and t<=z['shown']<bound]
    matches=[z for z in pos if w[z['index']]['poses'][:16]==firstEnd]
    lr=[i for i in range(1,len(w))if w[i]['p']!=w[i-1]['p']]
    def timing(i):
        r=w[i]; z=ledger[i]
        def f(k):return struct.unpack('f',struct.pack('I',r['p'][k]))[0]
        return dict(index=i,afterStrike=r['start']-a,afterContact=r['start']-c,afterStop=r['start']-t,
            displayAfterStopMs=z['afterStopMs'],height=f(13),pitchSin=f(9),yawDeg=math.degrees(math.atan2(f(10),f(8))))
    groups=[]
    for i in lr:
        if not groups or w[i]['start']-w[groups[-1][-1]]['start']>.15:groups.append([])
        groups[-1].append(i)
    out[tag]=dict(earliestChange=timing(lr[0]),changes=[timing(i)for i in lr],
        groups=[[timing(g[0]),timing(g[-1])]for g in groups],
        initial=timing(0),positiveAfter1sBeforeAdditionalInput=sum(z['shown']>=t+1 for z in pos),
        preExtraShotStableBallTimeMs=matches[0]['afterStopMs']if matches else None,
        lastPositiveBeforeAdditionalMs=pos[-1]['afterStopMs'],lastMatchesFirstRest=pos[-1]in matches,
        missing=[z['index']for z in ledger if not z.get('shown')and z.get('shown')!=0],
        zero=[z['index']for z in ledger if z.get('shown')==0],
        modelAtEndDifferent=[key for i,key in enumerate(s['keys65'])if firstEnd[i]!=s['final'][i]])
    print(tag,{k:v for k,v in out[tag].items()if k not in ['changes','groups']})
    print([(round(x['afterStop'],3),round(y['afterStop'],3),round(x['yawDeg'],3),round(y['yawDeg'],3))for x,y in out[tag]['groups']])
(p/'timeline.json').write_text(json.dumps(out,indent=1)+'\n')
