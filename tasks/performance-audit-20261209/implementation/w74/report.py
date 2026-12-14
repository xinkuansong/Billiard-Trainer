"""Print read-only diagnostics: no model write is called a presentation."""
from ledger import *
sys.path.insert(0,str(h.parent/'w71'))
from reduce import pixels
sys.path.insert(0,str(h.parents[3]/'tasks/performance-control/research'))
from generation import rows as model_rows,stats_for
p=Path(sys.argv[1])
ref=h.parents[3]/'output/performance-daily-wave71-20261214/device'
s=read(p/'state.json')
a=s['steps'][0]['arrival'];up=s['lift'];z=s['steps'];sol=s['events71']
def gap(x):
    times=[ms(v-u) for u,v in zip(x,x[1:])]
    run=0;longest=0
    for t in times:
        run=run+1 if t>20 else 0
        longest=max(longest,run)
    return dict(**metrics(times),over20=sum(t>20 for t in times),longest=longest)
def latest(t,k):
    return max((e['g']for e in sol if e['stage'] in k and e['t']<=t),default=None)
def summarize():
    ledger=candidate(p)
    fs=ledger['frames']
    model=model_rows(s)
    ledger['generations']=dict(summary=stats_for(model),rows=model)
    ledger['modelWrites']=[dict(g=e['g'],index=e['n'],stage=e['stage'],
        start=ms(e['t']-a),end=ms(next(x['t'] for x in sol if x['stage']==e['stage']+'End' and x['g']==e['g'])-a))
        for e in sol if e['stage'] in ['route','apply']]
    for e in fs:
        t=e['will']
        e['requestedAtWill']=latest(t,['request'])
        e['lastVMWriteBeforeWill']=latest(t,['routeEnd','applyEnd'])
        e['writingAtWill']=[q['g'] for q in sol if q['stage']in ['route','apply']and q['t']<=t and
          any(x['stage']==q['stage']+'End' and x['g']==q['g'] and x['t']>t for x in sol)]
    cut=fs[0]['will']+.3
    for k in ['all','will','shown','legacy']:
        selected=[u for u in fs if a<=u['display']<up and
            (k=='all' or k=='will' and u['will']>=cut or k=='shown' and u['display']>=cut or k=='legacy' and u['display']>=a+.3)]
        ledger['window'][k].update(allGaps=gap([e['display'] for e in selected]),
            freshGaps=gap([e['display'] for e in selected if e['new']]),
            lagStages={field:metrics(e[field]for e in selected)for field in ['get','pending','queue','ready','encode','gpu','toDisplay']})
    calls=[t for t in z if t['begin']>=cut]
    ledger['sustainedCallbacks']=metrics(ms(t['end']-t['begin']) for t in calls)
    ledger['sustainedSpans']={key:metrics(ms(t['end']-t['start'])for t in s['intervals74']
        if t['name']==key and cut<=t['start']<up) for key in ledger['spans']}
    ledger['inputGaps']={k:gap([e[k]for e in z])for k in ('planned','sent','arrival','end')}
    ledger['mainOver20']=[x['index'] for x in z if ms(x['end']-x['begin'])>20]
    ledger['afterLift']=gap([e['display']for e in fs if up<=e['display']<=up+.28])
    ledger['sources']={f.name:hashlib.sha256(f.read_bytes()).hexdigest()for f in p.iterdir()if f.suffix in ['.json','.png']and f.name in ['launch.json','state.json','block.json','args.json','start.png','end.png']}
    ledger['images']={k:{stage:pixels(ref/k/stage,p/stage)for stage in ('start.png','end.png')}for k in ['B1','B2']}
    return ledger
print(json.dumps(summarize(),indent=1,allow_nan=False))
