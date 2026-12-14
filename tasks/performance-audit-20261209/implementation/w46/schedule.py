"""Partition all blocked main-thread residency. Resolve each wait from its own stack only."""
from pathlib import Path
from collections import Counter
import json
h=Path(__file__).resolve().parent
out={}
for role in ('control','isolated'):
    load=lambda f:json.loads((h/role/(f+'.json')).read_bytes())
    b=load('blocked')
    m=load('metrics')
    window=load('window')
    assert m['pid']==b['pid']==window['pid']
    def parts(end):
        kinds=Counter()
        n=Counter()
        for r in b['blocked']:
            z=min(end,r['end'])-max(0,r['start'])
            if z<=0:continue
            trace=b['stacks'][r['stack']]
            if not trace:k='unknown'
            elif r['imageQueue']:k='wait_image_queue'
            elif '__CFRunLoopServiceMachPort' in trace and '__CFRunLoopRun' in trace:k='runLoopPort'
            elif 'C3DSceneLock' in trace:k='sceneLock'
            elif 'C3DTransactionFlush' in trace:k='sceneFlush'
            else:k='other'
            kinds[k]+=z
            n[k]+=1
        expected=(b['all']if end==m['release']else load('early90'))['states']['Blocked']
        assert abs(sum(kinds.values())-expected)<1e-5
        return dict(ms={k:round(v,6)for k,v in kinds.items()},n=n,total=expected)
    def status():
        rates=Counter()
        for p in window['pages']:
            calls=p['calls']
            if calls.get('ready') and calls.get('valid'):rates['readyAndValid']+=1
            elif calls.get('forward')==2 and calls.get('busy') and calls.get('invalid'):rates['busyAndInvalidTwoForwards']+=1
            else:rates['other']+=1
        sol=load('intervals')['solves']
        return dict(groups=rates,receivedBeforeRelease=sum(r['received']<m['release'] for r in sol),
                     generationMatches=sum(r['gen']==r['current']for r in sol))
    out[role]=dict(pid=m['pid'],motion=m['motion'],full=parts(m['release']),early=parts(90),status=status())
    print(role,out[role]['full'],out[role]['status'])
(h/'schedule.json').write_text(json.dumps(out,indent=1)+'\n')
