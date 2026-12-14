"""Run once on a new direct-host recording. Reuse frozen W36 statistics and W37 D1."""
import sys,hashlib,json,math,collections
from pathlib import Path
here=Path(__file__).resolve().parent
w36=here.parent/'w36'
sys.path.insert(0,str(w36))
import analyze,history
from report import equal
def read(p):return json.loads(p.read_text())
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def ms(a,b):return (b-a)*1000
def collect(root,arm):
    src=root/arm
    inputs=read(root/'before.json')
    e=read(src/'motion.json')['events']
    rows=lambda k:[r for r in e if r['k']==k]
    counts=dict(collections.Counter(r['k'] for r in e))
    print(counts)
    data={'arm':arm,'events':counts,'comparison':{},'sha':{p.name:sha(p) for p in
          [*src.glob('*.json'),*root.glob('*.swift'),*root.glob('*.py'),*root.glob('identity*.json'),root/'before.json',root/'args.json',root/'uuid.txt']}}
    intervals=history.frames(e)
    issued={r['seq']:r for r in rows('issued')}
    sub={r['seq']:r for r in rows('submit')}
    gpu={r['seq']:r for r in rows('gpu')}
    rec={r['j']:r for r in rows('on')}
    assert len(intervals)==len(issued)==len(rec)==len(sub)==len(gpu)>0
    assert all(len(rows(k))==len(intervals) for k in ('issued','submit','on','gpu','get','will'))
    assert set(issued)==set(sub)==set(gpu)==set(rec)
    assert all(not v['main'] and v['custom'] and u['custom'] and v['j'] in issued and
               issued[v['j']]['t']==sub[v['j']]['issued']<=v['t']==sub[v['j']]['t']<=v['end']<=sub[v['j']]['start']<=u['t']<=sub[v['j']]['encoded']
               for u,v,o in intervals)
    assert [v['j'] for u,v,o in intervals]==list(issued)
    hand={r['seq']:r for r in rows('handoff')}
    if arm=='E2':
        assert len(hand)==len(rows('handoff'))==len(intervals)
        assert list(hand)==list(issued)
        data['kick']=[r['t'] for r in rows('kick')]
        data['handoffBeforeGpuEnd']=[i for i in hand if hand[i]['t']<gpu[i]['end']]
        data['handoffAfterDisplay']=[i for i in hand if rec[i]['t']>0 and hand[i]['t']>rec[i]['t']]
    g=analyze.analyze(root,arm)
    data['result']=g
    for n,m in enumerate(g['modes']):
        a=m['origin'];end=next(r['t'] for r in rows('release') if r['n']==n)
        active=[(u,v,t) for u,v,t in intervals if a<=u['t']<end]
        # W36 recognizes only C-prefixed arms as using a custom renderer.
        # Keep its literal count and measure observed renderer identity here.
        m['active']['nonNativeWill']=m['active']['unexpectedWill']
        m['active']['unexpectedRenderer38']=sum(not u['custom'] for u,v,t in active)
        m['frames38']=[]
        for u,v,t in active:
            i=v['j'];p=issued[i];d=sub[i];h=gpu[i]
            timing=dict(issued=p['t'],get=v['t'],ready=v['end'],start=d['start'],will=u['t'],encoded=d['encoded'],
                        commit=d['end'],gpuStart=h['t'],gpuEnd=h['end'],on=t,callback=rec[i]['callback'])
            m['frames38'].append(dict(j=i,wakeIndex=p['wakeIndex'],**{k:ms(a,b) if b else None for k,b in timing.items()},
                queued=ms(p['t'],v['t']),fetch=ms(v['t'],v['end']),gpu=ms(h['t'],h['end']),encode=ms(d['start'],d['encoded']),
                pending=sum(prior['seq']<i and prior['end']>p['t'] for prior in sub.values())))
            if i in hand:
                m['frames38'][-1].update(present=ms(a,hand[i]['t']),handoff=ms(gpu[i]['end'],hand[i]['t']),presentCall=ms(hand[i]['t'],hand[i]['end']))
        m['timings38']={k:history.nums([d[k] for d in m['frames38']]) for k in ['queued','fetch','gpu','encode','pending']}
        m['formats38']=sorted(set(tuple(v[k] for k in ('w','h','format','samples','colorBytes','depthBytes','colorStorage','depthStorage')) for u,v,t in active))
        m['overlap38']={}
        for label in ('sight','cameraCommit','matrix','requestLiveTrajectoryPreview'):
            xs=[x for x in rows('input') if x['n']==n]
            spans=[r for r in rows('span') if r['main'] and r['name']==label and any(x['start']<=r['t']<=r['end']<=x['end'] for x in xs)]
            overlaps=[(r,v) for r in spans for u,v,o in intervals if v['t']<=r['t']<v['end']]
            m['overlap38'][label]=dict(count=len(spans),hits=len(overlaps),held=sum(r['end']>=v['end'] for r,v in overlaps))
        print('active',m['active'],'queue',m['timings38']['queued'],'overlap',m['overlap38'])
    earlier=read(w36/'summary.json')['results']
    prior=read(here.parent/'w37/D1.json')
    for k,old in [('B2',earlier['B2']),('C3',earlier['C3']),('D1',prior['result'])]:
        raw=Path(old['raw'])
        assert sha(raw/'motion.json')==old['sha256']
        assert sha(raw.parent/'before.json')==(prior['sha']['before.json'] if k=='D1' else old['identity'])
        manifest=read(raw.parent/'before.json')
        changed=sorted(f for f in manifest.keys()|inputs.keys() if f.startswith(('CuePhys/','CuePhys.xcodeproj/','Packages/')) and inputs.get(f)!=manifest.get(f))
        obs=read(raw/'motion.json')['events']
        pair=[]
        for n,mode in enumerate(old['modes']):
            x=[r for r in obs if r['k']=='input' and r['n']==n]
            b=g['modes'][n]
            c=equal(dict(mode,aims=[r['aim'] for r in x],poses=[r['pose'] for r in x]),b)
            c['preState']=[f for f in sorted(set(mode['before'])|set(b['before'])) if f not in ('t','mem','candidate','pose') and mode['before'].get(f)!=b['before'].get(f)]
            pair.append(c)
        data['comparison'][k]=dict(sha=old['sha256'],changed=changed,pair=pair)
    if arm=='E2':
        old=read(here/'E1.json')['result']
        data['comparison']['E1']=dict(sha=old['sha256'],pair=[equal(x,y) for x,y in zip(old['modes'],g['modes'])])
    data['checks']=rows('check')
    data['projection']=[]
    for r in rows('projection'):
        v=r['points'];ref=r['native'];size=r['size']
        u=next(u for u,w,t in intervals if w['j']==r['seq'])
        distance=lambda a,b:math.hypot(a[0]-b[0],a[1]-b[1])
        center=[v/2 for v in size]
        data['projection'].append(dict(seq=r['seq'],index=r['index'],willPose=r['world']==u['pose'],nativePose=r['nativePose']==r['world'],
            nativeCenter=distance(ref[5],center),center=distance(v[5],center),
            right=v[6][0]>v[5][0],up=v[7][1]<v[5][1],nativeRight=ref[6][0]>ref[5][0],nativeUp=ref[7][1]<ref[5][1],
            xy=[distance(a,b) for a,b in zip(v,ref)],z=[abs(a[2]-b[2]) for a,b in zip(v,ref)]))
    (here/(arm+'.json')).write_text(json.dumps(data,ensure_ascii=False,indent=1,allow_nan=False))
if __name__=='__main__':collect(Path(sys.argv[1]),sys.argv[2])
