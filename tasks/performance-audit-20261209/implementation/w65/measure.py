"""Reduce one frozen matched W65 A/B pair. No attribution of power or touch latency."""
import bisect,collections,hashlib,json,math,statistics,struct,sys
from pathlib import Path
p=Path(sys.argv[1])
read=lambda f: json.loads(f.read_bytes())
diff=lambda a,b: sorted(k for k in set(a)|set(b) if a.get(k)!=b.get(k))
decode=lambda n:struct.unpack('>f',struct.pack('>I',n))[0]
def distance(a,b):
    return math.dist([decode(v) for v in a],[decode(v) for v in b])
def stats(arm):
    s=read(p/arm/'state.json')
    block=read(p/arm/'block.json')
    assert s['pid']==read(p/arm/'launch.json')['result']['process']['processIdentifier']
    assert s['arm']==(1 if arm=='A' else 2) and s['status']=='done'
    assert all(x['attached'] and x['active'] for x in s['samples'])
    assert [e['action'] for e in block['inputs']]==['strike','contact','stop','toThird']
    a,c,t,r=[e['t'] for e in block['inputs']]
    events=sorted(block['events'],key=lambda e:e['id'])
    assert all(e['n']==s['arm'] for e in events)
    get,shown,will,did,gpu=[[e for e in events if e['event']==tag] for tag in ('get','shown','will','did','gpu53')]
    g={e['drawable']:e for e in gpu}
    y={e['id']:e['time'] for e in shown}
    assert len(get)==len(shown)==len(y)==len(g)==len(gpu)==len(will)==len(did)
    commands=[g[e['drawable']] for e in get]
    assert len(set(x['drawable'] for x in commands))==len(get)
    frames=[]
    for i,(req,w,d,cmd) in enumerate(zip(get,will,did,commands)):
        assert cmd['issued']<=cmd['entered']<=req['start']<=req['time']<=cmd['encode']<=w['start']<=d['start']<=cmd['submit']
        assert cmd['ok'] and not w['native'] and not d['native']
        assert len(w['poses65'])==len(s['keys65'])+1==17
        stamp=y[req['id']]
        if stamp:
            assert stamp>=cmd['gpuEnd'] and (not frames or stamp>frames[-1][0])
            frames.append((stamp,w,cmd,i))
    calls=s['calls']
    times=[row[0] for row in calls]
    match=[bisect.bisect_right(times,m['issued'])-1 for m in commands]
    assert match==sorted(set(match)) and min(match)==0 and max(match)==len(calls)-1
    assert all(i in match for i,(_,ordinary) in enumerate(calls) if not ordinary)
    assert all(calls[i][1] and calls[i+1][1] for i in range(len(calls)) if i not in match)
    folded=s['samples'][-1]['pending']['folded']-s['samples'][0]['pending']['folded']
    assert folded==len(times)-len(commands)
    assert s['samples'][-1]['pending']['scheduled']==0
    first=[0]+[i+1 for i in match[:-1]]
    assert all(times[i]<=m['issued']<=m['entered'] for i,m in zip(first,commands))
    def waiting(now):
        return sum(times[i]<=now<m['entered'] for i,m in zip(first,commands))
    def span(start,end):
        rows=[f for f in frames if start<=f[0]<end]
        pairs=list(zip(rows,rows[1:]))
        def changes(i):
            return sum(x[1]['poses65'][i]!=b[1]['poses65'][i] for x,b in pairs)
        gaps=sorted(1000*(b[0]-x[0]) for x,b in pairs)
        return dict(seconds=end-start,shown=len(rows),fps=len(rows)/(end-start),
            gapsOver25=sum(v>25 for v in gaps),p95=gaps[math.ceil(.95*len(gaps))-1] if gaps else None,
            maxMs=max(gaps,default=None),zeroBetween=sum(b[3]-x[3]-1 for x,b in pairs),
            changedBallOrCueOrCamera=sum((x[1]['poses65'],x[1]['p'])!=(b[1]['poses65'],b[1]['p']) for x,b in pairs),
            cameraChanges=sum(x[1]['p']!=b[1]['p'] for x,b in pairs),
            ballChanges=sum(x[1]['poses65'][:-1]!=b[1]['poses65'][:-1] for x,b in pairs),
            cueChanges=changes(-1),perNodeChanges=dict(zip(s['keys65']+['stick'],[changes(i) for i in range(17)])),
            medianReadToShownMs=1000*statistics.median(f[0]-f[1]['time'] for f in rows) if rows else None)
    final=s['samples'][-1]
    return dict(pid=s['pid'],conditions={k:sorted(set(x[k] for x in s['samples'])) for k in ('charging','brightness','level','lowPower','thermal')},
        calls=len(calls),barriers=sum(not x[1] for x in calls),folded=folded,commands=len(commands),
        positive=len(frames),zero=len(y)-len(frames),peak=max(waiting(z) for z in times),
        pendingAtStop=waiting(t),maxQueueMs=1000*max(m['entered']-times[i] for i,m in zip(first,commands)),
        maxClaimedWaitMs=1000*max(m['entered']-m['issued'] for m in commands),
        shot=span(a,t),stroke=span(a,c),roll=span(c,t),firstSevenAfterStop=span(t,t+7),
        lastIssuedAfterStop=times[-1]-t,lastShownAfterStop=frames[-1][0]-t,
        shownAfterLastCall=sum(f[0]>times[-1] for f in frames),encodedAfterLastCall=sum(m['encode']>times[-1] for m in commands),
        shownOneToSeven=span(t+1,t+7)['shown'],lastCommandShown=frames[-1][3]==len(commands)-1,
        lastPose=frames[-1][1]['p'],lastNodes=frames[-1][1]['poses65'],
        lastShownNodeModelMismatch=[name for i,name in enumerate(s['keys65']) if frames[-1][1]['poses65'][i]!=final['nodes'][name]],
        stateToFinalChanges=diff(s['samples'][-2],final))
x,y=[read(p/m/'state.json') for m in 'AB']
assert read(p/'A/args.json')+['-bounded65']==read(p/'B/args.json')
pair={m:stats(m) for m in 'AB'}
compare=dict(stateDiff=diff(x,y),sampleDiff=[diff(l,r) for l,r in zip(x['samples'],y['samples'])])
for key in ('solved','next'):
    u,v=x[key],y[key]
    compare[key]=dict(difference=diff(u,v),eventDifferences=[(a,b)for a,b in zip(u['events'],v['events']) if a!=b],
        eventCounts=[len(u['events']),len(v['events'])],durationDeltaS=decode(v['time'])-decode(u['time']),
        finalDelta=max(distance(u['final'][k],v['final'][k]) for k in u['final']),
        extraDelta=max((distance(a,b) for k in u['extra'] for a,b in zip(u['extra'][k],v['extra'][k])),default=0))
for field in ('lastPose','lastNodes'):
    a,b=[pair[m].pop(field) for m in 'AB']
    compare[field+'Equal']=a==b
    if field=='lastNodes':
        compare['lastDifferentComponents']={k:[i for i,(l,r) in enumerate(zip(u,v)) if l!=r] for k,u,v in zip(x['keys65']+['stick'],a,b) if u!=v}
        compare['lastPositionsEqual']=all(l[12:15]==r[12:15] for l,r in zip(a,b))
pair.update(compare=compare,sha256={m+'/'+k:hashlib.sha256((p/m/k).read_bytes()).hexdigest() for m in 'AB' for k in ('args.json','state.json','block.json','launch.json')})
Path(__file__).with_name('result.json').write_text(json.dumps(pair,indent=2,allow_nan=False)+'\n')
for m in 'AB':
    print(m,{k:v for k,v in pair[m].items() if not isinstance(v,dict) or k=='conditions'})
    for k in ['shot','stroke','roll','firstSevenAfterStop']:
        print(k,{j:round(z,3) if isinstance(z,float)else z for j,z in pair[m][k].items() if j!='perNodeChanges'})
print(compare)
