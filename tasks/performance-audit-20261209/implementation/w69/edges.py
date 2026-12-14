"""Read W69 ledgers for terminal slow runs and cross-process drift. No regrouping of ABBA."""
from pathlib import Path
import json,hashlib,sys,statistics as st,struct,itertools
h=Path(__file__).resolve().parent
p=Path(sys.argv[1])/'device'
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
d=read(h/'result.json')
def num(v,kind='d'):return struct.unpack('>'+kind,struct.pack('>'+('Q'if kind=='d'else'I'),int(v)))[0]
out=dict(ledger={},controls={},mean={},source=sha(h/'result.json'))
s={}
for name,g in d['runs'].items():
    q=p/name
    assert all(sha(q/f)==v for f,v in g['sha256'].items())
    s[name]=r=read(q/'state.json')
    b=read(q/'block.json')
    w=sorted([v for v in b['events']if v['event']=='will'],key=lambda v:v['start'])
    a,c,t=[x['t']for x in b['inputs'][:3]]
    frames=read(q/'ledger69.json')
    assert all(j['index']==i for i,j in enumerate(frames))and len(w)==len(frames)
    pos=[z for z in frames if z['shown'] and z['shown']>=1000*(t-a)]
    gaps=[(x,y,y['shown']-x['shown'])for x,y in zip(pos,pos[1:])]
    end=[pos[-1]]
    for x,y,z in reversed(gaps):
        if z<=20:break
        end.insert(0,x)
    same=lambda x,y:all(w[x['index']][k]==w[y['index']][k]for k in ['p','poses','hidden'])
    changed=[z for x,y,z in gaps if not same(x,y)]
    camera=[z for x,y,z in gaps if w[x['index']]['p']!=w[y['index']]['p']]
    out['ledger'][name]=dict(sha=sha(q/'ledger69.json'),unstableMsPastStop=[z['shown']-1000*(t-a) for z in frames if not z['stable'] and z['shown']],
        terminalSlowRun=len(end)-1,terminalAllSame=all(same(x,end[-1])for x in end),
        terminalFromMs=end[0]['shown']-1000*(t-a),terminalThroughMs=end[-1]['shown']-1000*(t-a),
        changedTailPairs=len(changed),changedTailSlow=sum(z>20 for z in changed),cameraPairs=len(camera),cameraSlow=sum(z>20 for z in camera),
        terminalStable=all(x['stable']for x in end),
        endState={k:r['samples'][-1][k] for k in ['rule','shot','playing','moving','first','target','aim']},
        initialTranslationDifferences=[key for i,key in enumerate(r['keys65']) if r['initial'][i][12:15]!=s['A1']['initial'][i][12:15]],
        seconds=(t-a),firstPositiveAfterLaunchBallMs=next(x['shown'] for x in frames if x['shown']>=1000*(c-a))-1000*(c-a))
for n,m in [('A1','B1'),('A2','B2'),('A1','A2'),('B1','B2')]:
    a,b=s[n],s[m]
    eq=lambda keys:[k for k in keys if a['ready69'][k]!=b['ready69'][k]]
    pa,pb=[r['samples'][-1]['board']for r in (a,b)]
    assert set(pa)==set(pb)
    drift={k:[num(y)-num(x)for x,y in zip(pa[k],pb[k])]for k in pa if pa[k]!=pb[k]}
    ra,rb=[r['samples'][1]for r in [a,b]]
    out['controls'][n+m]=dict(durationDiffUs=1e6*(num(b['solved']['time'],'f')-num(a['solved']['time'],'f')),endBoardDelta=drift,
       endMax=max((abs(x)for v in drift.values()for x in v),default=0),initialBindingDifferences=eq(['byBall','slotBits','geometry','fragment']),
       nextAimAtStop=[k for k in ra['aim'] if ra['aim'][k]!=rb['aim'][k]],endControlsEqual=out['ledger'][n]['endState']==out['ledger'][m]['endState'])
for letter in ['A','B']:
    arms=[r for k,r in d['runs'].items()if k[0]==letter]
    out['mean'][letter]={phase:{key:st.mean(x['windows'][phase][key] for x in arms)for key in ['fps','within20Pct','over20']} for phase in ['shot','steadyStroke','steadyRoll']}
    out['mean'][letter]['allSlow']=sum(r['windows']['shot']['over20']for r in arms)
out['fpsPct']=100*(out['mean']['B']['shot']['fps']/out['mean']['A']['shot']['fps']-1)
out['slowCountReductionPct']=100*(1-out['mean']['B']['allSlow']/out['mean']['A']['allSlow'])
(h/'edges.json').write_text(json.dumps(out,indent=1,ensure_ascii=False)+'\n')
for k,v in out['ledger'].items():print(k,{i:x for i,x in v.items() if i not in ('sha','endState')})
for k,v in out['controls'].items():print(k,{i:x for i,x in v.items() if i!='endBoardDelta'})
print(out['mean'],out['fpsPct'],out['slowCountReductionPct'])
