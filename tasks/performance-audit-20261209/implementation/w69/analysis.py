"""Compare adjacent opposite-order ABBA pairs. Never infer system swaps from zero app receipts."""
from pathlib import Path
import json,sys,itertools,hashlib,statistics,math
h=Path(__file__).resolve().parent
box=Path(sys.argv[1]).resolve()
ev=box/'device'
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def save(k,x):(h/(k+'.json')).write_text(json.dumps(x,indent=1,ensure_ascii=False,allow_nan=False)+'\n')
ref=read(box.parent/'performance-daily-wave66-20261214/device/shot/state.json')
fr=read(h/'frozen.json')
src=(h.parent/'w66/measure.py').read_text()
part=src[:src.index('q=prev/')].replace("box=Path(sys.argv[1]);prev=Path(sys.argv[2])","").replace("p=box/'device/shot'","")
def compare(x,y):
    def changed(a,b):return sorted(k for k in a.keys()|b.keys() if a.get(k)!=b.get(k))
    def both(a,b):
        return {k:[a.get(k),b.get(k)]for k in changed(a,b)}
    return dict(setup=changed({k:x.get(k)for k in ['cameraFOV','choice','keys65','lights','lightState','native','msaa','size','closeup','maxRate']},
                              {k:y.get(k)for k in ['cameraFOV','choice','keys65','lights','lightState','native','msaa','size','closeup','maxRate']}),
        initial=[i for i,(a,b) in enumerate(itertools.zip_longest(x['initial'],y['initial']))if a!=b],
        final=[i for i,(a,b) in enumerate(itertools.zip_longest(x['final'],y['final']))if a!=b],
        controls=[changed(x['samples'][i],y['samples'][i]) for i in [0,1,-1]],
        lastBoard=both(x['samples'][-1]['board'],y['samples'][-1]['board']),
        solved=changed(x['solved'],y['solved']),next=changed(x['next'],y['next']),
        eventDiff={k:[[a,b] for a,b in itertools.zip_longest(x[k].get('events',[]),y[k].get('events',[])) if a!=b]for k in ['solved','next']},
        timeBits={k:[m[k].get('time') for m in [x,y]]for k in ['solved','next']})
runs={}
states={}
for tag in fr['order']:
    p=ev/tag
    if not (p/'state.json').exists():break
    s=read(p/'state.json')
    if s['status']!='done' or not (p/'block.json').exists():break
    assert s['arm']==s['pid'] and s['ready69']['arm']==tag[0]
    assert s['ready69']['shas']==s['final69']['shas']==[fr['B' if tag[0]=='B' else 'N']]
    env={'p':p,'__file__':str(h/'analysis.py')}
    exec(part,env)
    result=env['results']
    a,c,t=map(env.get,['a','c','t'])
    ledger=env['ledger'];w=env['will']
    def moved(r,i):
        return w[r['index']]['poses'][i][12:15]!=s['initial'][i][12:15]
    first=lambda test:next((r['shown']for r in ledger if r['shown'] and test(r)),None)
    child=first(lambda r:not r['hidden'] and moved(r,17))
    ball=first(lambda r:r['shown']>1000*(c-a) and any(moved(r,i)for i in range(16)))
    result['extra']=dict(strokeMs=1000*(c-a),rollMs=1000*(t-c),firstStickTranslation=child,
       firstBallTranslation=ball-1000*(c-a) if ball else None,
       firstAfterStop=next(((v-t)*1000 for v in env['allpos'] if v>=t),None),
       finalBallsRelativeStop=result['edge']['firstFinalBallsAfterContactMs']-1000*(t-c) if result['edge']['firstFinalBallsAfterContactMs']!=None else None,
       inputs=env['inputs'],ready69=s['ready69'],final69=s['final69'],comparedW66=compare(ref,s))
    result['sha256']={k:sha(p/k)for k in ['launch.json','state.json','block.json','args.json']}
    states[tag]=s
    runs[tag]=result
    (p/'ledger69.json').write_text(json.dumps(ledger,indent=1)+'\n')
    print(tag,result['windows']['shot']['fps'],result['windows']['shot']['within20Pct'],result['edge']['firstShownMs'])
def pair(a,b):
    def a2b(v):return [v(runs[i])for i in [a,b]]
    return dict(runs=[a,b],difference=compare(states[a],states[b]),
        change={key:{k:a2b(lambda r:r['windows'][key][k])for k in ('fps','within20Pct','over20','maxSlowRun')}for key in ['shot','stroke','steadyStroke','roll','steadyRoll','tail']},
        edge={k:a2b(lambda r:r['edge'][k])for k in runs[a]['edge']})
pairs=[pair(a,b) for a,b in [('A1','B1'),('A2','B2')] if a in runs and b in runs]
o=dict(complete=len(pairs)==2,runs=runs,pairs=pairs)
if len(pairs)==2:
    o['control']=compare(states['A1'],states['A2'])
    o['repeat']=compare(states['B1'],states['B2'])
    o['bothBetter']=all(all(g[k][1]>g[k][0]for k in ['fps','within20Pct'])for p in pairs for g in [p['change']['shot']])
save('result',o)
