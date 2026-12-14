"""Read saved phone callbacks once. Never combine timelines or replace a missing swap."""
from pathlib import Path
import json,sys,hashlib,itertools
if not __debug__:raise RuntimeError('assertions required')
h=Path(__file__).resolve().parent
out=Path('output/performance-w69-phone-20261214/landscape')
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
read=lambda p:json.loads(p.read_bytes())
def save(f,x):f.write_text(json.dumps(x,indent=1,ensure_ascii=False,allow_nan=False)+'\n')
m=h.parents[1]/'w66/measure.py'
assert sha(m)==read(h/'identity.json')[str(m.relative_to(Path.cwd()))]
src=m.read_text()
part=src[:src.index('q=prev/')].replace("box=Path(sys.argv[1]);prev=Path(sys.argv[2])","").replace("p=box/'device/shot'","")
w=(h.parent/'analysis.py').read_text()
scope=dict(itertools=itertools)
exec(w[w.index('def compare('):w.index('runs={}')],scope)
rows={}
states={}
for tag in ['A1','B1']:
    p=out/'device'/tag
    if not (p/'block.json').exists():continue
    ctx=dict(__file__=str(m),p=p)
    exec(part,ctx)
    s,ledger,data=map(ctx.get,('s','ledger','results'))
    a,c,t=map(ctx.get,('a','c','t'))
    by=ctx['bytime']
    def changes(x,y,i):
        return x['poses'][i][12:15]!=y['poses'][i][12:15]
    for label,left,right,kind in [('stroke',a,c,'stick'),('earlyRoll',c,min(t,c+2),'ball'),('roll',c,t,'ball')]:
        win=ctx['phase'](left,right)
        stamps=[time for time in ctx['allpos'] if left<=time<right]
        pairs=[(by[x][0],by[y][0]) for x,y in zip(stamps,stamps[1:]) if x in by and y in by]
        assert len(pairs)==win['posePairs']
        count=sum((not u['hidden'] and not v['hidden'] and changes(u,v,17)) if kind=='stick'
                  else any(changes(u,v,i)for i in range(16)) for u,v in pairs)
        win['translationCount']=count
        win['perSecond']=count/(right-left)
        data['windows'][label]=win
    data['provenance']={k:sha(p/k) for k in ['args.json','launch.json','state.json','block.json']}
    data['qualification']=read(p/'qualified.json') if (p/'qualified.json').exists() else None
    data['source']={k:s[k]for k in ('selectedFPS','scale','hdr','bounds','cameraFOV','ready69','final69')}
    data['marks']=ctx['inputs']
    save(p/'ledger.json',ledger)
    states[tag]=s
    rows[tag]=data
    print(tag,data['audit'],data['conditions'])
    for k in ('shot','stroke','earlyRoll','roll'):
        z=data['windows'][k]
        print(k,*[round(z[u],3) for u in ['seconds','fps','shown','over20','within20Pct','maxSlowRun']],z['ms'].get('p95'),z.get('translationCount'))
    print(data['edge'])
result=dict(runs=rows,verifiedPair=False)
if len(rows)==2:
    x,y=states.values()
    result['difference']=scope['compare'](x,y)
    result['sameFinalCenters']=all(u[12:15]==v[12:15]for u,v in zip(x['final'][:16],y['final'][:16]))
    result['verifiedPair']=all(r['qualification'] and r['qualification']['originalArmMatch'] for r in rows.values())
    print('cross',result['verifiedPair'],result['sameFinalCenters'],str(result['difference'])[:950])
save(out/'results.json',result)
