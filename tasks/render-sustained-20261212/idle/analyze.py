"""Read-only check for the isolated SCNView runs. Run from the checkout root."""
import json, sys, hashlib
from pathlib import Path

if not __debug__:
    raise RuntimeError("Requires assertions")

def only(items):
    assert len(items)==1,items
    return items[0]

def read(root,write):
    path=Path(root)
    case='testSeparateNodeWrites' if write else 'testSeparateTouchAndSceneChanges'
    s=json.loads((path/'summary.json').read_text())
    assert s['totalTestCount']==s['passedTests']==1 and s['skippedTests']==s['failedTests']==0
    assert case in (path/'tests.json').read_text()
    device=only(s['devicesAndConfigurations'])['device']
    raw=(path/'events.json').read_bytes()
    rows=sorted(json.loads(raw),key=lambda r:r['t'])
    assert not any(r['key']=='cancel' for r in rows)
    n=10 if write else 8
    for event in ('begin','release','end'):
        assert [x['value'] for x in rows if x['key']==event]==list(range(n))
    if not write:
        assert [x['key'] for x in rows if x['key'] in ('direct','sibling')]==['direct','sibling']+['direct']*4
    out=[]
    for i in range(n):
        def tag(key):
            return only([r for r in rows if r['key']==key and r['value']==i])
        start=tag('begin')['t']
        t=tag('release')['t']
        end=tag('end')
        assert start<t and end['t']>t+.85 and end['stamp']==0
        def take(key,lo=t,hi=t+.85):
            return [r for r in rows if r['key']==key and lo<=r['t']<hi]
        def ms(r):
            return round((r['t']-t)*1000,4)
        settings=only(take('settings',start,t))
        idle=only(take('idle'))
        assert (settings['value'],settings['stamp'])==((30,0) if not write and i==4 else (60,1))
        assert idle['stamp']==0 and idle['value']==(60 if not write and i==3 else 30)
        will=take('will')
        draws=[]
        for w in will:
            did=only([d for d in take('did',t,end['t']) if d['stamp']==w['stamp']])
            assert w['t']<=did['t'] and w['value']==did['value']
            draws.append([ms(w),ms(did),w['value']])
        edits=take('editEnd' if write else 'write')
        requests=take('request')
        assert len(edits)==(1 if write else (0 if i<5 else 1 if i==5 else 2))
        assert len(requests)==int(i in ((0,8) if write else (6,7)))
        if write:
            assert only(take('editBegin'))['value']==i
            if i in (2,3,9):
                assert any(f[0]>=ms(edits[0]) and f[2]==edits[0]['value'] for f in draws)
        else:
            for edit in edits:
                assert any(f[0]>=ms(edit) and f[2]==edit['value'] for f in draws)
        post=[d for d in draws if d[0]>ms(idle)]
        out.append(dict(index=i,idle=ms(idle),fps=idle['value'],postCount=len(post),
            lastDid=draws[-1][1] if draws else None,edits=list(map(ms,edits)),
            requests=list(map(ms,requests)),viewInvalidations=sorted(map(ms,take('display')+take('rect'))),
            tx=[[x['value'],x['stamp']] for x in take('transaction')],draws=draws))
    return dict(path=root,device=device,digest=hashlib.sha256(raw).hexdigest(),case=case,events=len(rows),cases=out)

a=read(sys.argv[1],False)
b=read(sys.argv[2],True)
assert a['device']==b['device']
print(json.dumps(dict(touch=a,mutation=b),indent=2))
