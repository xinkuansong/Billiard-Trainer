"""Validate W39 only, using frozen B2 and E1 statistics. Keep per-frame receipts, including zero times."""
import hashlib,json,math,sys
from collections import Counter
from pathlib import Path
here=Path(__file__).resolve().parent
w36=here.parent/'w36'
sys.path.insert(0,str(w36))
from analyze import analyze
from report import equal
from history import frames,nums
def read(path):return json.loads(path.read_text())
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def collect(root,arm):
    folder=root/arm
    raw=read(folder/'motion.json')['events']
    def rows(k):return [v for v in raw if v['k']==k]
    def by(k,field='seq'):
        group=rows(k);index={v[field]:v for v in group}
        assert len(group)==len(index),(k,len(group),len(index))
        return index
    out=dict(arm=arm,events=dict(Counter(r['k'] for r in raw)),sha={p.name:digest(p) for p in
        [*folder.glob('*.json'),*root.glob('*.swift'),*root.glob('*.py'),*root.glob('identity*.json'),root/'before.json',root/'args.json',root/'uuid.txt']})
    print(out['events'])
    pipe=frames(raw)
    issued,sub,gpu,scheduled,completed=[by(k) for k in ('issued','submit','gpu','scheduled39','completed39')]
    on=by('on','j'); gets=by('get','j')
    assert set(issued)==set(sub)==set(gpu)==set(gets)==set(on)
    assert len(pipe)==len(issued)==len(rows('will'))>0
    assert [v['j'] for u,v,o in pipe]==list(issued)==list(sub)
    assert all(not v['main'] and v['custom'] and u['custom'] and issued[v['j']]['t']==sub[v['j']]['issued']<=v['t']==sub[v['j']]['t']<=v['end']<=sub[v['j']]['start']<=u['t']<=sub[v['j']]['encoded'] for u,v,o in pipe)
    assert set(scheduled)==set(completed)==set(p['seq'] for p in issued.values() if p['wakeIndex']<=4)
    assert all(p['status']==4 and not p['error'] for p in gpu.values())
    assert len(rows('input'))==len(rows('post'))==144
    assert not rows('handoff')
    out['gestures']=rows('gestures39')
    if arm=='F2':
        minimum=by('minimum39')
        out['minimum39']=rows('minimum39')
        assert len(minimum)==2 and set(minimum)=={i for i,p in issued.items() if p['wakeIndex']==2}
        assert all(p['interval']>0 and sub[i]['encoded']<=p['t']<=sub[i]['end'] for i,p in minimum.items())
    result=analyze(root,arm)
    out['result']=result
    for n,m in enumerate(result['modes']):
        a=m['origin']; end=rows('release')[n]['t']
        relative=lambda t:1000*(t-a)
        local=[(u,v,t) for u,v,t in pipe if a<=issued[v['j']]['t']<m['after']['t']]
        before=[(u,v,t) for u,v,t in local if issued[v['j']]['t']<end]
        xs=[r for r in rows('input') if r['n']==n]
        first=xs[0]
        spans=[r for r in rows('span') if r['main'] and first['start']<=r['t']<=r['end']<=first['end']]
        kicks=[r for r in rows('wakeAim39') if a<=r['t']<end]
        trigger=next((p for p in rows('active36') if a<=p['t']<end and p['value']),None)
        commits=[s for s in spans if s['name']=='cameraCommit']
        m['wake39']=dict(kicks=[dict(j=r['seq'],t=relative(r['t']),returned=relative(r['returned']),sent=r['sent']) for r in kicks],
             start=relative(first['start']),returned=relative(first['end']),commits=[relative(p['end']) for p in commits],
             activeStart=relative(trigger['t']) if trigger else None,after=relative(m['after']['t']),release=relative(end))
        m['frames39']=[]
        for u,v,t in local:
            i=v['j'];r=issued[i];s=sub[i];b=gpu[i]
            timings=dict(issued=r['t'],get=v['t'],ready=v['end'],start=s['start'],will=u['t'],encoded=s['encoded'],commit=s['end'],
                         gpuStart=b['t'],gpuEnd=b['end'],callback=on[i]['callback'])
            if i in scheduled:timings.update(scheduled=scheduled[i]['t'],completed=completed[i]['t'])
            frame=dict(j=i,wakeIndex=r['wakeIndex'],byAim=r['target']==0,**{k:relative(t0) for k,t0 in timings.items()},
                       on=relative(t) if t>0 else None,issuedBeforeRelease=r['t']<end,
                       fullFirstPose=first['pose']==u['pose'],firstEye=first['pose'][12:15]==u['pose'][12:15],
                       queued=1000*(v['t']-r['t']),gpu=1000*(b['end']-b['t']),fetch=1000*(v['end']-v['t']),
                       pending=sum(c['seq']<i and c['end']>r['t'] for c in sub.values()))
            m['frames39'].append(frame)
        today=[p for p in m['frames39'] if p['issuedBeforeRelease']]
        m['queue39']={k:nums([p[k] for p in today]) for k in ['pending','queued','gpu','fetch']}
        m['state39']=dict(zeroReceipts=len([p for p in today if p['on'] is None]),initial=m['frames39'][0]['j'],activeIssued=len(today),
             finalIdleMs=relative(m['after']['t'])-m['frames39'][-1]['commit'],
             issuedInFinalIdle=sum(p['issued']>=relative(m['after']['t'])-250 for p in m['frames39']),
             unexpectedRenderer=sum(not u['custom'] for u,v,t in local),zeroIds=[p['j'] for p in m['frames39'] if p['on'] is None],
             formats=sorted(set((v['w'],v['h'],v['format'],v['samples'],v['colorBytes'],v['depthBytes']) for u,v,t in local)))
        m['overlap39']={}
        for label in ('sight','cameraCommit','requestLiveTrajectoryPreview'):
            calls=[r for r in rows('span') if r['main'] and r['name']==label and any(x['start']<=r['t']<=r['end']<=x['end'] for x in xs)]
            hits=[(r,v) for r in calls for u,v,t in pipe if v['t']<=r['t']<v['end']]
            m['overlap39'][label]=dict(count=len(calls),hits=len(hits),held=sum(r['end']>=v['end'] for r,v in hits))
        assert m['overlap39']['requestLiveTrajectoryPreview']['count']==72
        print(n,m['wake39'],m['state39'])
    assert sum(len(m['frames39']) for m in result['modes'])==len(issued)
    e1=read(here.parent/'w38/E1.json')
    out['comparison']={}
    after=read(root/'before.json')
    for key,prior in [('B2',read(w36/'summary.json')['results']['B2']),('E1',e1['result'])]:
        source=Path(prior['raw'])
        assert digest(source/'motion.json')==prior['sha256']
        assert digest(source.parent/'before.json')==(e1['sha']['before.json'] if key=='E1' else prior['identity'])
        old=read(source.parent/'before.json')
        changes=sorted(k for k in old.keys()|after.keys() if k.startswith(('CuePhys/','Packages/','CuePhys.xcodeproj/')) and old.get(k)!=after.get(k))
        obs=read(source/'motion.json')['events']
        pairs=[]
        for n,m in enumerate(prior['modes']):
            x=[r for r in obs if r['k']=='input' and r['n']==n]
            b=result['modes'][n]
            p=equal(dict(m,poses=[r['pose'] for r in x],aims=[r['aim'] for r in x]),b)
            p['preState']=[f for f in sorted(set(m['before'])|set(b['before'])) if f not in ('t','mem','candidate','pose') and m['before'].get(f)!=b['before'].get(f)]
            pairs.append(p)
        out['comparison'][key]=dict(sha=prior['sha256'],changes=changes,argsIdentical=digest(source.parent/'args.json')==out['sha']['args.json'],pair=pairs)
    out['landmarks']=[]
    for p in rows('projection'):
        v=p['points'];ref=p['native']
        u=next(u for u,g,t in pipe if g['j']==p['seq'])
        out['landmarks'].append(dict(j=p['seq'],index=p['index'],will=p['world']==u['pose'],referencePose=p['nativePose']==p['world'],
            right=v[6][0]>v[5][0],up=v[7][1]<v[5][1],distance=max(math.dist(x[:2],y[:2]) for x,y in zip(v,ref))))
    (here/(arm+'.json')).write_text(json.dumps(out,ensure_ascii=False,indent=1,allow_nan=False))
if __name__=='__main__':collect(Path(sys.argv[1]),sys.argv[2])
