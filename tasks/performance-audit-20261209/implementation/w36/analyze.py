from pathlib import Path
from history import frames,nums,match
import json,sys,collections,hashlib
b=Path(__file__).resolve().parent
def union(p):
    u=[]
    for s,e in sorted(p):
        if e<=s:continue
        if u and u[-1][1]>=s:u[-1][1]=max(u[-1][1],e)
        else:u.append([s,e])
    return u
def dur(p):return 1000*sum(end-start for start,end in union(p))
def cut(a,b):return union([(max(m,x),min(n,y)) for m,n in union(a) for x,y in union(b)])
def analyze(root,f):
    src=root/f
    j=lambda path:json.loads((src/(path+'.json')).read_text())
    e=j('motion')['events']
    cfg=j('config');status=j('done')
    assert status['status']=='complete'
    pipe=frames(e)
    print(f,status['pid'],{k:cfg.get(k) for k in ['charging','level','brightness','thermal','power','width','height','aa']})
    out={'raw':str(src),'sha256':hashlib.sha256((src/'motion.json').read_bytes()).hexdigest(),'status':status,'context':cfg,'rig':j('rig'),'modes':[]}
    out['restoration']=[r for r in e if r['k']=='restored']
    for n in (0,1):
        pick=lambda k:[r for r in e if r['k']==k and r.get('n')==n]
        x=pick('input');z=pick('arrival');post=pick('post')
        assert len(x)==len(post)==72 and len(z)==73
        assert all(r['enabled'] and r['i']==i+72*n and r['delta']!=0 for i,r in enumerate(x))
        assert [r['i'] for r in z]==list(range(72*n,72*n+73))
        a=z[0]['src'];end=pick('release')[0]['t']
        pre=pick('before')[0];after=pick('after')[0]
        print('mode',n,'pre/post',[(r['balls'],r['lines'],r['pending'],r['finalMatch'],r['complete'],r['paused'],r['thermal']) for r in [pre,after]])
        assert all(z[i]['due']<=z[i]['src']+.001 and z[i]['src']<=z[i]['t']<=x[i]['wake']<=x[i]['start']<=x[i]['end']<=post[i]['t']<=z[i+1]['t'] for i in range(72))
        ms=lambda t:t*1000
        wu=[(u,v,o) for u,v,o in pipe if a<=u['t']<end]
        ons=sorted(o for u,v,o in pipe if a<=o<=end)
        group=match(x,pipe,end)
        group.update(before=pre,after=after,totalMs=ms(end-a),origin=a)
        onMap={v['j']:o for u,v,o in pipe}
        inter=[]
        for item in group['samples']:
            i=item['i']-n*72
            delay=ms(onMap[item['j']]-z[i]['src'])
            item['sourceToDisplay']=delay
            inter.append(delay)
        group['stats'].update({
            'arriveToDisplay':nums(inter),
            'sourceGap':nums([ms(s['src']-r['src']) for r,s in zip(z,z[1:])]),
            'sourceLate':nums([ms(r['src']-r['due']) for r in z]),
            'mainQueue':nums([ms(r['t']-r['src']) for r in z[:-1]]),
            'preNudge':nums([ms(r['start']-z[i]['t']) for i,r in enumerate(x)]),
            'nudge':nums([ms(r['end']-r['start']) for r in x]),
            'nudgeCPU':nums([r['cpu'] for r in x]),
            'postRead':nums([ms(r['t']-x[i]['end']) for i,r in enumerate(post)]),
            'sourceToNudgeEnd':nums([ms(r['end']-z[i]['src']) for i,r in enumerate(x)]),
            'inputGap':nums([ms(s['t']-r['t']) for r,s in zip(z,z[1:])]),
            'drawable':nums([ms(v['end']-v['t']) for u,v,o in wu]),
            'willToOn':nums([ms(o-u['t']) for u,v,o in wu if o>max(u['t'],v['end'])]),
            'presentGap':nums([ms(s-r) for r,s in zip(ons,ons[1:])]),
            'solveWorker':nums([ms(r['end']-r['start']) for r in e if r['k']=='solve' and a<=r['start']<end]),
            'solveWait':nums([ms(r['received']-r['end']) for r in e if r['k']=='solve' and a<=r['start']<end])
        })
        group['inputs']=[dict(id=i,source=ms(z[i]['src']-a),entry=ms(z[i]['t']-a),end=ms(r['end']-a),wait=ms(z[i]['t']-z[i]['src']),cpu=r['cpu'],nudge=ms(r['end']-r['start']),post=ms(post[i]['t']-r['end'])) for i,r in enumerate(x)]
        group['releaseWait']=ms(z[-1]['t']-z[-1]['src'])
        group['poses']=[r['pose'] for r in x]
        group['aims']=[r['aim'] for r in x]
        group['samplesCaptured']=len(inter)
        spans=[r for r in e if r['k']=='span' and a<=r['t']<end]
        gets=union((v['t'],v['end']) for u,v,o in pipe if v['end']>a and v['t']<end)
        # Union of wall time with any pending input. A 20 ms block may delay multiple inputs.
        wait=union((r['src'],r['t']) for r in z)
        du=collections.defaultdict(list)
        for r in spans:du[('M.' if r['main'] else 'R.')+r['name']].append(r)
        group['blocks']={}
        for k,rs in du.items():
            intervals=[(r['t'],r['end']) for r in rs]
            item=nums([ms(r['end']-r['t']) for r in rs])
            item.update(cpu=sum(r['cpu'] for r in rs),waitOverlap=dur(cut(wait,intervals)),getOverlap=dur(cut(gets,intervals)))
            group['blocks'][k]=item
        group['pendingMs']=dur(wait)
        group['pendingInProbeMs']=dur(cut(wait,[(r['t'],r['end']) for r in spans if r['main']]))
        group['pendingGetMs']=dur(cut(wait,gets))
        group['pendingPriorInputMs']=dur(cut(wait,[(r['t'],s['t']) for r,s in zip(z,post)]))
        group['active'] = {'will':len(wu),'positive':sum(o>max(u['t'],v['end']) for u,v,o in wu),
            'totalOn':len(ons),'gaps25':sum(s-r>0.025 for r,s in zip(ons,ons[1:])),
            'sourceSlow':sum(z[i]['t']-z[i]['src']>1/60 for i in range(72)),
            'nudgeSlow':sum(r['end']-r['start']>1/60 for r in x),
            'originalViewPlaying60':sum(r['playing'] and r['fps']==60 for r in x),
            'unexpectedWill':sum(r['k']=='will' and r['custom']!=(f.startswith('C')) and a<=r['t']<end for r in e),
            'actualDeltasOK':all(abs(r['delta']-(.14 if i%36<18 else -.14))<.000001 for i,r in enumerate(x))}
        group['acquireStartToDisplay']=nums([1000*(o-v['t']) for u,v,o in wu if o>max(u['t'],v['end'])])
        group['inNudge']={}
        for name in ['sight','applyP01Pose','matrix','cameraCommit','requestLiveTrajectoryPreview']:
            rows=[r for r in spans if r['name']==name and r['main'] and any(xi['start']<=r['t']<=r['end']<=xi['end'] for xi in x)]
            windows=[(r['t'],r['end']) for r in rows]
            agg=nums([ms(r['end']-r['t']) for r in rows])
            agg.update(cpu=sum(r['cpu'] for r in rows),getOverlap=dur(cut(gets,windows)),waitOverlap=dur(cut(wait,windows)))
            group['inNudge'][name]=agg
        if f.startswith('C'):
            group['direct'] = next(r for r in e if r['k']=='directSetup' and (r['n']==n or f=='C3'))
            group['gpuSpan']=nums([ms(r['end']-r['t']) for r in e if r['k']=='gpu' and a<=r['t']<end])
        group['onsMs']=[ms(t-a) for t in ons]
        group['active']['firstMatchedMs']=min((ms(onMap[r['j']]-a) for r in group['samples']),default=None)
        group['active']['firstMatchedInput']=min((r['i']%72+1 for r in group['samples']),default=None)
        group['active']['firstOnMs']=group['onsMs'][0] if ons else None
        group['active']['same1200']=sum(0<=t<1200 for t in group['onsMs'])
        group['active']['same200to1200']=sum(200<=t<1200 for t in group['onsMs'])
        group['active']['nonpositive']=sum(o<=0 for u,v,o in wu)
        group['active']['zeroReceipts']=[i for i,(_,_,o) in enumerate(wu) if o<=0]
        if f.startswith('C'):
            calls=sorted([r for r in e if r['k']=='submit' and a<=r['t']<end],key=lambda r:r['t'])
            group['callbackIdleMs']=nums([ms(y['t']-x['end']) for x,y in zip(calls,calls[1:])])
            group['drawCalls']=len(calls)
            group['startToEncodeMs']=nums([ms(r['start']-r['t']) for r in calls])
            group['encodeToCommitMs']=nums([ms(r['end']-r['start']) for r in calls])
            group['wait30']=[r['seq'] for r in calls if ms(r['start']-r['t'])>30]
            group['gpuSpanOverBudget']=sum(ms(r['end']-r['t'])>1000/60 for r in e if r['k']=='gpu' and a<=r['t']<end)
            if f in ('C2','C3'):
                group['latencyValues']=sorted(set(r['latency'] for r in calls))
                group['deadlineDiffMs']=nums([ms(r['end']-r['target']) for r in calls])
                group['miss']=sum(r['end']>r['target'] for r in calls)
                # The system provides the drawable on callback. No timing of an explicit acquisition.
                group['stats']['drawable']=nums([])
                group['stats']['get']=nums([])
                for item in group['samples']: item['get']=None
                group['pendingGetMs']=None
                for cat in ('blocks','inNudge'):
                    for item in group[cat].values():item['getOverlap']=None
        original=[r for r in e if r['k']=='get' and not r['custom'] and a<=r['t']<end]
        originalIDs={r['j'] for r in original}
        group['originalLayer']={'requests':len(original),'positive':sum(r['k']=='on' and r['j'] in originalIDs and r['t']>0 for r in e)}
        group['originalViewFPS60']=sum(r['fps']==60 for r in x)
        group['wakeTrace']=[{'timeMs':ms(r['t']-a),'active':r['value']} for r in e if r['k']=='active36' and pre['t']-.6<=r['t']<after['t']]
        group['wakeTrace'].sort(key=lambda r:r['timeMs'])
        group['preIdleDrawCount']=sum(pre['t']-.18<=u['t']<a for u,v,o in pipe)
        group['postIdleDrawCount']=sum(after['t']-.25<=u['t']<after['t'] for u,v,o in pipe)
        group['firstGPUMs']=next((ms(r['end']-r['t']) for r in e if r['k']=='gpu' and a<=r['t']<end),None)
        seen=[(u,v,o) for u,v,o in pipe if x[-1]['end']<=u['t'] and max(u['t'],v['end'])<o<after['t']]
        finalEye=after['pose'][12:15]
        group['final']={'frames':len(seen),'lastEyeMatch':bool(seen) and seen[-1][0]['pose'][12:15]==finalEye,
            'matchedEyeAfterLast':sum(u['pose'][12:15]==finalEye for u,v,o in seen),
            'firstFinalEyeMs':next((ms(o-z[-1]['src']) for u,v,o in seen if u['pose'][12:15]==finalEye and o>=z[-1]['src']),None),
            'firstEyeAfterReleaseMs':next((ms(o-end) for u,v,o in seen if u['pose'][12:15]==finalEye and u['t']>=end),None),
            'lastModelMatchesAfter':x[-1]['pose']==after['pose'],'lastAimMatchesAfter':x[-1]['aim'][::2]==after['direction']}
        group['runIntervalMs']=nums([ms(v['t']-u['t']) for (u,_,_),(v,_,_) in zip(wu,wu[1:])])
        group['strictEyeIds']=[s['i']%72 for s in group['samples']]
        print('elapsed',round(group['totalMs']),'captured',len(inter),'pending/covered/get/previous',*[round(group[k]) if group[k] is not None else '-' for k in ['pendingMs','pendingInProbeMs','pendingGetMs','pendingPriorInputMs']])
        print('p50/p95',[(k,round(s['p50'] or 0,2),round(s['p95'] or 0,2)) for k,s in group['stats'].items() if k in ['arriveToDisplay','sourceToNudgeEnd','nudge','mainQueue','postRead','solveWait','sourceLate','inputGap']])
        print('total/wait overlap',[(k,round(v['total']),round(v['waitOverlap'])) for k,v in sorted(group['blocks'].items(),key=lambda x:-x[1]['total'])[:14]])
        out['modes'].append(group)
    return out
if __name__=='__main__':
    root=Path(sys.argv[1])
    out={k:analyze(root,k) for k in sys.argv[2:] or ['B1','A1']}
    (b/'result.json').write_text(json.dumps(out,indent=1))
