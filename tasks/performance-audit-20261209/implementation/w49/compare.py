"""Per-transition paired results. A zero driver timestamp is never a presentation time."""
from pathlib import Path
import sys,json,statistics,hashlib
root=Path(sys.argv[1]).resolve()
base=Path(__file__).resolve().parent
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def stat(values):
    nums=[x for x in values if x is not None]
    if not nums:return dict(n=0)
    return dict(n=len(nums),median=round(statistics.median(nums),6),max=round(max(nums),6),sum=round(sum(nums),6))
checks={}
def check(k,flag):checks[k]=bool(flag)
def one(tag):
    folder=root/'early' if tag=='D' else root/'short' if tag=='C' else root
    f=folder/tag/'state.json'
    d=read(f)
    assert d['pid']==read(folder/tag/'launch.json')['result']['process']['processIdentifier']
    assert d['status']=='done' and d['legacy']==(tag=='A') and not d['control']
    rows=d['steps']
    assert len(rows)==6
    args=read(Path((root/'run.txt').read_text().strip())/'evidence/args.json')
    # Driver snapshots the configured idle rate before begin47, while the display link is paused.
    check(tag+'Settings',d['foreground'] and d['samples']==4 and d['fps']==30 and args[args.index('-renderFrameRate')+1]=='60')
    frames={int(r[0]):r for r in d['frames']}
    presents={int(r[0]):r[1] for r in d['presented']}
    results=[]
    for i,r in enumerate(rows):
        key=tag+str(i)
        before,active,end=[r[k] for k in ['initial','active','rest']]
        t=d['timings'][before['transitions']:end['transitions']]
        up=[m[2] for m in t if m[0]==1]
        down=[m[2] for m in t if m[0]==0]
        check(key+'Transitions',len(up)==len(down)==1)
        check(key+'Awake',before['tokens']>0 and r['asleep'] and end['tokens']>0 and r['rendered']>1)
        check(key+'NoExtra',r['idleDuring']==0 and r['idleTotal']==0 and r['restFrames']==0)
        check(key+'Forward',r['counts']['intents']==9 and r['counts']['filtered']>0 and r['counts']['visible']==0)
        check(key+'Inputs',len(r['inputs'])==len(r['moveMS'])==8 and all(v['first'] and v['free'] and v['table'] and not v['wheel'] and not v['closeupEnabled'] for v in r['inputs']))
        check(key+'Settled',r['result'].get('current') and r['result'].get('complete') and not any(r['result'][k] for k in ['table','wheel','computing','busy']))
        if tag=='B':
            check(key+'Reuse',before['tokens']==active['tokens'] and before['add']==active['add'] and before['remove']==active['remove'])
        else:check(key+'TearDown',active['tokens']==0)
        first=before['serial']+1
        if tag in ('C','D'):
            retired=[e for e in d['releases'] if e[0]==first]
            check(key+('AfterFirst' if tag=='C' else 'BeforeAim'),len(retired)==1 and retired[0][1]==before['tokens'] and active['remove']-before['remove']==before['tokens'])
        fr=frames.get(first)
        nxt=frames.get(first+1)
        check(key+'F1',fr and nxt and fr[1:3]==[1,0] and nxt[1]==2 and nxt[2]>0)
        if tag=='D':
            check(key+'Early',len(retired)==1 and retired[0][3]==1 and fr[4]==i*8+1)
        def elapsed(s):return (s-r['start'])*1000 if s and s>=r['start'] else None
        results.append(dict(n=i,tokens=before['tokens'],added=end['add']-before['add'],removed=end['remove']-before['remove'],
            wakeMs=sum(up),sleepMs=sum(down),beginMs=r['beginMS'],firstMoveMs=r['moveMS'][0],
            f1Ms=elapsed(fr[3]) if fr else None,secondMs=elapsed(nxt[3]) if nxt else None,
            f1PresentMs=elapsed(presents.get(first)),secondPresentMs=elapsed(presents.get(first+1)),
            laterTotalMs=sum(r['moveMS'][1:]),idleDuring=r['idleDuring'],idleTotal=r['idleTotal'],restFrames=r['restFrames'],renders=r['rendered']))
        if tag in ('C','D'):
            row=results[-1]
            row['retireMs']=sum(item[2] for item in retired)
            row['totalGateMs']=row['retireMs']+row['wakeMs']
            if tag=='D':
                row['firstInputIndex']=fr[4]-8*i
                row['secondInputIndex']=nxt[4]-8*i
    summary={k:stat([r[k] for r in results]) for k in results[0] if k.endswith('Ms')}
    summary['laterMs']=stat([m for r in rows for m in r['moveMS'][1:]])
    info={k:v for k,v in d.items() if k not in ['timings','frames','presented','steps','visibleBalls','final','counts','rotation']}
    return d,dict(sha=sha(f),info=info,rows=results,summary=summary)
target=sys.argv[2] if len(sys.argv)>2 else 'B'
assert target in ('B','C','D')
if target in ('C','D'):
    old=read(base/'results.json')['A']
    assert old['sha']==sha(root/'A/state.json')
    a=read(root/'A/state.json')
else:
    a,old=one('A')
b,new=one(target)
for k in ['dimensions','mode','visibleBalls','rotation','view','samples','fps']:
    check(k,a[k]==b[k])
for i,(r,s) in enumerate(zip(a['steps'],b['steps'])):
    for k in ['before','inputs','result']:check('pair'+str(i)+k,r[k]==s[k])
if target=='D':
    prior=read(base/'short.json')
    check('reusedOwnership',not prior['failed'] and prior['C']['sha']==sha(root/'short/C/state.json'))
else:
    x=b['ownership']
    p,q,r=b['reattach']
    check('insert',b['inserted'] and x[1]['tokens']==x[0]['tokens']+5 and x[1]['idle']==x[0]['idle']+1)
    check('takeover',x[2]['idle']==x[1]['idle'] and x[2]['serial']>x[1]['serial'])
    check('newEdit',x[3]['idle']==x[2]['idle']+1)
    check('remove',b['removed'] and x[4]['tokens']==x[0]['tokens'] and x[4]['idle']==x[3]['idle']+1)
    check('retiredSilent',x[4]==x[5])
    check('lastChange',x[6]['idle']==x[5]['idle']+1)
    check('release',b['released'] and p['tokens']==0 and p['idle']==q['idle']==x[6]['idle'])
    check('reattach',b['cameraBound'] and q['tokens']==x[0]['tokens'] and r['idle']==q['idle']+1 and b['finalQuiet'])
wins={k:sum(1 for u,v in zip(old['rows'],new['rows']) if u[k] is not None and v[k] is not None and v[k]<u[k]) for k in old['rows'][0] if k.endswith('Ms')}
for k in old['summary']:print(k,old['summary'][k],new['summary'][k],wins.get(k))
failed=[k for k,v in checks.items() if not v]
print('failed',failed)
out='early.json' if target=='D' else 'short.json' if target=='C' else 'results.json'
(base/out).write_text(json.dumps({'A':old,target:new,'betterPairs':wins,'checks':checks,'failed':failed},indent=1)+'\n')
assert not failed
