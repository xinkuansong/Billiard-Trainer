"""W69 paired reducer and terminal checks; add W76 windows and visible translation proxies."""
from pathlib import Path
import sys,json,hashlib,itertools
if not __debug__:raise RuntimeError('assertions required')
obs=Path(__file__).resolve().parent
h=obs.parent
box=Path(sys.argv[1]).resolve()
assert box.name=='performance-daily-wave76-observed-20261214'
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
f=read(h/'frozen.json')
assert all(sha(Path(k))==v for k,v in (f['inputs']|read(h/'tools.json')).items())
def save(k,x):(box/k).write_text(json.dumps(x,indent=1,ensure_ascii=False,allow_nan=False)+'\n')
def motion(env,result,state,folder):
    assert read(folder/'qualified.json')['pid']==state['pid']
    assert read(folder/'args.json')==f['args']+['-w76Origin','-w69Arm='+folder.name[0]]
    assert read(folder/'origin.json')['originOnlyClean']
    assert all(state[k]['eligible23'] for k in ('ready69','final69'))
    a,c,t=map(env.get,['a','c','t'])
    assert a<c<c+2.2<t
    times=env['allpos']
    by=env['bytime']
    spans=env['spans']|dict(earlyRoll=(c,c+2),lateRoll=(c+2,t),earlySteady=(c+.2,c+2.2),lateSteady=(c+2.2,t))
    for name,(l,r) in spans.items():
        if name not in result['windows']:result['windows'][name]=env['phase'](l,r)
        out=result['windows'][name]
        stamps=[x for x in times if l<=x<r]
        pairs=[(by[u][0],by[v][0],v-u)for u,v in zip(stamps,stamps[1:])if u in by and v in by]
        assert len(pairs)==out['posePairs']
        def translated(x,y,i):
            return x['poses'][i][12:15]!=y['poses'][i][12:15]
        def movement(which):
            def change(x,y):
                if which=='cue':
                    return not x['hidden'] and not y['hidden'] and translated(x,y,17)
                if which=='balls':
                    return any(translated(x,y,i) for i in range(16))
                return x['p'][12:15]!=y['p'][12:15]
            gaps=[1000*dt for x,y,dt in pairs if change(x,y)]
            return dict(count=len(gaps),perSecond=len(gaps)/(r-l),slow=sum(x>20 for x in gaps),
                    sharePct=100*len(gaps)/len(pairs) if pairs else None)
        out['positions']={key:movement(key)for key in ('cue','balls','camera')}
        out['stableJoined']=sum(by[x][3]['stable']for x in stamps if x in by)
        out['unjoined']=len(stamps)-out['joined']
        out['repeatedTranslations']=len(pairs)-sum(any(translated(x,y,i)for i in range(16)) or
            (not x['hidden'] and not y['hidden'] and translated(x,y,17))for x,y,dt in pairs)
    result['samples']=[{k:q[k]for k in ['phase','velocity','rate','level','brightness','thermal','charging','lowPower','active','attached','moving','playing','first','target','shot','rule']}for q in state['samples']]
    result['eventSequence']=state['solved']['events']
    result['nextSequence']=state['next'].get('events')
    result['crossingGaps']={}
    for key,x in [('contact',c),('earlyEnd',c+2),('stop',t)]:
        left=[z for z in times if z<x]
        right=[z for z in times if z>=x]
        result['crossingGaps'][key]=1000*(right[0]-left[-1]) if left and right else None
def change(src,x,y):
    assert src.count(x)==1,x
    return src.replace(x,y)
s=(h.parent/'w69/analysis.py').read_text()
s=change(s,"(h/(k+'.json'))","(box/(k+'.json'))")
s=change(s,"    states[tag]=s","    motion(env,result,s,p)\n    states[tag]=s")
s=change(s,"'ledger69.json'","'ledger76.json'")
s=change(s,"'steadyRoll','tail'","'steadyRoll','earlyRoll','lateRoll','earlySteady','lateSteady','tail'")
ctx=dict(__file__=str(h/'analysis.py'),motion=motion)
exec(s,ctx)
o=ctx['o']
if not o['complete']:raise SystemExit('incomplete, no paired claim')
edges=(h.parent/'w69/edges.py').read_text()
edges=edges.replace("h/'result.json'","box/'result.json'").replace("'ledger69.json'","'ledger76.json'").replace("h/'edges.json'","box/'edges.json'")
exec(edges,dict(__file__=str(h/'analysis.py'),box=box))
out={}
for phase,which in [('shot',None),('stroke','cue'),('earlyRoll','balls'),('lateRoll','balls'),('steadyStroke','cue'),('earlySteady','balls'),('roll','balls')]:
    rows={}
    for tag,g in o['runs'].items():
        w=g['windows'][phase]
        rows[tag]=dict(fps=w['fps'],seconds=w['seconds'],n=w['shown'],over20=w['over20'],within20Pct=w['within20Pct'],
            p95=w['ms']['p95'],maxSlowRun=w['maxSlowRun'],pairs=w['posePairs'],notJoined=w['unjoined'],
            positions=w['positions'].get(which),willToShown=w['willToShownMs']['p50'])
    def improves(k):
        a,b=rows['A'+k],rows['B'+k]
        if a['notJoined'] or b['notJoined']:return None
        if phase=='shot':return a['fps']<b['fps'] and a['within20Pct']<b['within20Pct']
        return a['over20']>b['over20'] and a['positions']['perSecond']<b['positions']['perSecond']
    out[phase]=dict(results=rows,positive=[improves(k)for k in ('1','2')])
save('paired.json',out)
