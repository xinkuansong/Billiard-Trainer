"""Join native drawable IDs by actual Metal presentation time. Keep missed, overlapping, partial and idle windows explicit."""
import json,sys,math,statistics
from collections import Counter
from pathlib import Path
def read(p):return json.loads(p.read_bytes())
def reduce(path):
    head=read(path/'latest.json')
    log=path/'chunks'
    files=list(log.rglob('000000.json'))
    assert len(files)==1
    log=files[0].parent
    blocks=[read(log/('%06d.json'%i))for i in range(head['seq']+1)]
    assert all((b['mode'],b['pid'],b['seq'])==(head['mode'],head['pid'],i)for i,b in enumerate(blocks))
    events=[e for b in blocks for e in b['events']]
    samples=sorted((e for b in blocks for e in b['samples']),key=lambda e:e['t'])
    gets={e['id']:e for e in events if e['kind']=='get'}
    outs={e['id']:e for e in events if e['kind']=='shown'}
    assert outs.keys()<=gets.keys() and sum(e['kind']in ('get','shown')for e in events)==len(gets)+len(outs)
    times=sorted(set(e['t'] for e in outs.values() if e['t']>0))
    actions=sorted((e for e in events if 'id' not in e),key=lambda e:e['t'])
    def gauge(ss):
        if not ss:return None
        levels=[round(e['level']*100,2) for e in ss if e['level']>=0]
        return dict(n=len(ss),level=[levels[0],levels[-1]] if levels else None,thermal=sorted(set(e['thermal'] for e in ss)),
                    power=sorted(set(e['power']for e in ss)),active3D=all(e['active'] and e['attached'] and e['mode3D'] for e in ss),
                    brightness=[min(e['brightness']for e in ss),max(e['brightness']for e in ss)],lowPower=any(e['lowPower']for e in ss))
    windows=[]
    def add(kind,a,b,shot=None):
        if b<=a:return
        ts=[t for t in times if a<=t<b]
        gaps=[1000*(y-x)for x,y in zip(ts,ts[1:])]
        ss=[s for s in samples if a<=s['t']<b]
        windows.append(dict(phase=kind,shot=shot,start=a,end=b,seconds=b-a,frames=len(ts),
            windowFPS=len(ts)/(b-a) if kind not in ('tail','postStopWithCamera') else None,
            cadenceFPS=(len(ts)-1)/(ts[-1]-ts[0]) if len(ts)>1 and kind not in ('tail','postStopWithCamera') else None,
            firstMs=1000*(ts[0]-a)if ts else None,lastMs=1000*(ts[-1]-a)if ts else None,
            p95ms=sorted(gaps)[math.ceil(.95*len(gaps))-1]if gaps else None,maxMs=max(gaps,default=None),
            slow20=sum(t>20 for t in gaps),intervals=len(gaps),aimChanges=sum(e['kind']=='aim'and a<=e['t']<b for e in actions),
            sampled=gauge(ss)))
    n=0; starts={};invalid=[]
    for i,e in enumerate(actions):
        k=e['kind'];t=e['t']
        if k=='strike':
            if starts.keys()&{'strike','contact'}:invalid.append('interrupted shot')
            starts.pop('contact',None)
            n+=1;starts[k]=t
        elif k=='contact':
            if 'strike'in starts:add('stroke',starts.pop('strike'),t,n);starts[k]=t
            else:invalid.append('unmatched contact')
        elif k=='stop':
            if 'contact'in starts:add('rolling',starts.pop('contact'),t,n)
            else:invalid.append('unmatched stop')
            nextInput=next((x['t']for x in actions[i+1:]if x['kind']in ('strike','aim','power+','wheel+','table+','observe+','toFirst','toThird')),head['stamp'])
            add('tail',t,min(head['stamp'],nextInput,t+1),n)
            # Automatic camera settlement also sends toThird. Keep narrow tail, plus a distinct overview that includes camera movement.
            nextHand=next((x['t']for x in actions[i+1:]if x['kind']in ('strike','aim','power+','wheel+','table+','observe+')),head['stamp'])
            add('postStopWithCamera',t,min(head['stamp'],nextHand,t+1),n)
        elif k.endswith('+'):starts.setdefault(k[:-1],t)
        elif k.endswith('-')and k[:-1]in starts:add(k[:-1],starts.pop(k[:-1]),t)
    stats=dict(head=head,count=dict(Counter(e['kind']for e in actions)),events=len(events),uniqueShown=len(times),
        unpresented=sum(e['t']<=0 for e in outs.values()),withoutCallback=len(gets)-len(outs),duplicate=sum(e['t']>0 for e in outs.values())-len(times),
        energyReadings=gauge(samples),wallSeconds=samples[-1]['wall']-samples[0]['wall'],unclosed=starts,issues=invalid,
        windows=sorted(windows,key=lambda w:w['start']))
    (path/'summary.json').write_text(json.dumps(stats,indent=1)+'\n')
    (path/'readings.json').write_text(json.dumps(samples,indent=1)+'\n')
    (path/'actions.json').write_text(json.dumps(actions,indent=1)+'\n')
    print(head['mode'],head['pid'],stats['count'],stats['uniqueShown'],stats['energyReadings'],flush=True)
    return stats
if __name__=='__main__':reduce(Path(sys.argv[1]))
