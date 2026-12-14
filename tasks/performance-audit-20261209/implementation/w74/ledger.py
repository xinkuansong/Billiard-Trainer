"""Direct W74 matching. Never reorder receipts or substitute a callback for a positive display time."""
from pathlib import Path
import json,sys,statistics,hashlib,collections,math
if not __debug__:raise RuntimeError('assertions required')
h=Path(__file__).resolve().parent
read=lambda p:json.loads(p.read_bytes())
ms=lambda x:round(x*1000,6)
def metrics(values):
    a=sorted(values)
    return dict(n=len(a),median=statistics.median(a),p95=a[math.ceil(.95*len(a))-1],max=max(a))if a else dict(n=0)
def join(events):
    group=lambda key,attr:sorted((e for e in events if e['event']==key),key=lambda e:e[attr])
    gs=group('get','start');w=group('will','start');d=group('did','start')
    gpu=group('gpu74','encode');r=group('shown','cb')
    byid={u['id']:u for u in r}
    assert len(gs)==len(w)==len(d)==len(gpu)==len(r)==len(byid)>0
    assert len({e['id'] for e in gs})==len(gs)
    f=[]
    for i, (get,a,b,cmd) in enumerate(zip(gs,w,d,gpu)):
        ack=byid[get['id']]
        assert get['drawable']==cmd['drawable'] and cmd['completed']
        assert [get['width'],get['height']]==[1640,2360]
        assert cmd['issued']<=cmd['entered']<=get['start']<=get['time']<=get['end']<=cmd['encode']
        assert cmd['encode']<=a['start']<=a['end']<=b['start']<=b['end']<=cmd['beforePresent']
        assert get['end']<=a['start'] and a['thread']==b['thread']
        if i+1<len(gs):assert cmd['beforePresent']<=gs[i+1]['start']
        assert 0<cmd['gpuStart']<=cmd['gpuEnd']<=cmd['callback']
        t=ack['time']
        assert t==0 or cmd['beforePresent']<t<=ack['cb']
        f.append(dict(id=get['id'],display=t,will=a['start'],end=b['end'],accepted=a['p']==b['p'] and a['m']==b['m'],
            p=a['p'],m=a['m'],queue=ms(cmd['entered']-cmd['issued']),depth=cmd['depthAtEnter'],
            pending=ms(get['start']-cmd['entered']),get=ms(get['time']-get['start']),ready=ms(cmd['encode']-get['time']),
            encode=ms(cmd['beforePresent']-cmd['encode']),gpu=ms(cmd['gpuEnd']-cmd['gpuStart']),
            toDisplay=ms(t-cmd['gpuEnd']) if t else None))
    positive=[u['display']for u in f if u['display']>0]
    assert positive and all(x<y for x,y in zip(positive,positive[1:]))
    return f
def windows(frames,z,lift):
    a=z[0]['arrival'];cut=frames[0]['will']+.3
    def key(m):return tuple(m[12:15])
    pos={key(x['pose']):x['index']for x in z}
    assert len(pos)==len(z)==79
    seen=set();strict=set();poses={}
    for u in frames:
        t=u['display']
        if not t or t<a:continue
        assert u['accepted']
        i=pos.get(key(u['p']));j=pos.get(key(u['m']))
        assert i and j and z[j-1]['pose']==u['m']
        assert poses.setdefault(i,u['p'])==u['p']
        step=z[i-1]
        assert step['arrival']<=u['end']
        good=i==j and step['end']<=u['will']
        u.update(direction=i,model=j,new=i not in seen,strict=good,strictNew=good and i not in strict,
            fromArrival=ms(t-step['arrival']),fromPlan=ms(t-step['planned']))
        seen.add(i)
        if good:strict.add(i)
    def select(start,axis):
        pick=[u for u in frames if a<=u['display']<lift and u[axis]>=start]
        duration=lift-start
        fresh=[u for u in pick if u['new']]
        return dict(seconds=duration,frames=len(pick),directions=[u['direction'] for u in fresh],
            count=len(fresh),hz=len(fresh)/duration,strictNew=sum(u['strictNew'] for u in pick),
            arrival=metrics(u['fromArrival']for u in fresh),planned=metrics(u['fromPlan']for u in fresh),
            gaps=metrics(ms(v['display']-u['display'])for u,v in zip(pick,pick[1:])))
    return dict(will=select(cut,'will'),shown=select(cut,'display'),legacy=select(a+.3,'display'),all=select(a,'display'))
def compare(frames,z,win,ref):
    common={};before=ref['frames']
    for axis,flag in (('will','steady'),('shown','displayWindow')):
        old={u['p']:u for u in before if u[flag] and u['new']}
        ids=win[axis]['directions']
        after={u['direction']:u for u in frames if u.get('new') and u['direction'] in ids}
        rows=[]
        for i in sorted(old.keys()&after.keys()):
            a=old[i];b=after[i];x=ref['moves'][i-1]
            assert x['i']==i
            rows.append(dict(n=i,arrivalDelta=b['fromArrival']-a['cameraNewLag'],
                planDelta=b['fromPlan']-(a['display']-x['planned'])))
        common[axis]=dict(referenceCount=len(old),referenceHz=1000*len(old)/(ref['up']-ref['cut']),
            common=rows,arrivalDelta=metrics(r['arrivalDelta']for r in rows),
            planDelta=metrics(r['planDelta']for r in rows),oldOnly=sorted(old.keys()-after.keys()),newOnly=sorted(after.keys()-old.keys()))
    return common
def diff(a,b):return sorted(k for k in a.keys()|b.keys()if k not in a or k not in b or a[k]!=b[k])
def candidate(p):
    f=read(h/'frozen.json')
    s=read(p/'state.json');z=s['steps']
    assert read(p/'args.json')==f['args'] and s['status']=='done' and s['pid']==read(p/'launch.json')['result']['process']['processIdentifier']
    assert s['direct74']=='DirectTableView' and s['hdr74'] and s['msaa'] and s['format74']==81
    assert s['size']==[1640,2360] and s['maxRate']==60 and s['choice']=='_1' and s['normal'] and s['fullPreview'] and not s['closeup']
    assert all(s[k]['arm']=='B' and s[k]['shas']==[f['B']]and s[k]['capacity']==16 and s[k]['lights']==2 for k in ['start69','ready69','final69'])
    assert all(x['board']==f['board'] and x['thermal']==0 and x['active'] and x['attached'] and x['first'] and x['charging']==1 and not x['lowPower'] and x['velocity']==2 for x in s['samples'])
    assert [u['index']for u in z]==list(range(1,80))and [u['delta']for u in z]==f['fixture']
    assert all(u['sent']<=u['arrival']<=u['begin']<=u['end'] and u['first'] and u['free'] and u['drag'] for u in z)
    frames=join(read(p/'block.json')['events'])
    win=windows(frames,z,s['lift'])
    def events(tag):return [u for u in s['events71']if u['stage']==tag]
    requests=events('request')
    assert len(requests)==80 and requests[-1]['up']
    assert all(r['n']==u['index'] and r['aim']==u['aim'] and not r['up'] and u['begin']<=r['t']<=u['end'] for u,r in zip(z,requests[:-1]))
    g={u['g']:u for u in requests}
    assert len(g)==80
    assert all(g[e['g']]['aim']==e['aim'] for e in events('queue'))
    assert [u['g']for u in events('queue')]==[u['g']for u in events('return')]==[u['g']for u in s['results71']]
    assert not any(u['cancel'] for u in events('return'))
    for k in ('apply','route'):
        assert [x['g']for x in events(k)]==[x['g']for x in events(k+'End')]
    adopted=events('applyEnd')[-1]
    assert adopted['g']==requests[-1]['g'] and adopted['up'] and adopted['aim']==z[-1]['aim']==s['next']['direction']
    last=[e for e in frames if e.get('direction')==79 and e['strict']]
    assert not s['invalid'] and all(x['end']>=x['start']for x in s['intervals74'])
    assert all(e['display']>0 for e in last)
    change={};cohort={}
    src=h.parents[3]/'output/performance-daily-wave71-20261214/device'
    meta=read(h.parent/'w71/result.json')['runs'];base=read(h.parent/'w72/phase.json')['runs']
    for tag in ('B1','B2'):
        source=src/tag/'state.json'
        assert hashlib.sha256(source.read_bytes()).hexdigest()==meta[tag]['sources']['state.json']
        other=read(source)
        assert all(s[k]==other[k]for k in ['eye','cue','cameraFOV','forward','surfY','lightState','lights','ready69'])
        assert [x['aim']for x in z]==[x['aim']for x in other['steps']]
        def gen(table):return {u['g']:u for u in table['results71']}
        first=gen(other);second=gen(s)
        change[tag]=dict(solution=diff(other['next'],s['next']),initial=diff(other['solved'],s['solved']),
            mismatch=[j+1 for j,(x,y)in enumerate(zip(other['steps'],z))if x['pose']!=y['pose']],
            afterCamera=[k for k in ('lastPose','readyPose')if s[k]!=other[k]],
            referenceSolvesOnly=sorted(first.keys()-second.keys()),candidateSolvesOnly=sorted(second.keys()-first.keys()),
            pairedSolves={j:diff(first[j],second[j])for j in sorted(first.keys()&second.keys())})
        cohort[tag]=compare(frames,z,win,base[tag])
    assert [cohort[x]['will']['referenceCount']for x in cohort]==[34,32]
    assert [cohort[x]['shown']['referenceCount']for x in cohort]==[36,34]
    beats=all(win['will']['count']>v['will']['referenceCount'] and win['will']['hz']>v['will']['referenceHz']for v in cohort.values())
    stages={k:metrics(ms(t['end']-t['start'])for t in s['intervals74']if t['name']==k)for k in sorted({t['name']for t in s['intervals74']})}
    return dict(window=win,frames=frames,cohort=cohort,change=change,exceedsDirectionCountsAndRateOnly=beats,
         spans=stages,callbacks=metrics(ms(u['end']-u['begin'])for u in z),zero=sum(not u['display']for u in frames),
         solve=collections.Counter(e['stage']for e in s['events71']),rest=s['rest'],button=[s['buttonStart'],s['buttonEnd']],
         lastStrictShownAfterLift=ms(last[0]['display']-s['lift'])if last else None,
         finalApplyAfterLift=ms(adopted['t']-s['lift']),trajectoryOnScreen='unmeasured')
if __name__=='__main__':
    print(json.dumps(candidate(Path(sys.argv[1])),indent=1,allow_nan=False))
