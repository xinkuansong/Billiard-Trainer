"""Only complete user strikes. Exclude the separate check run and auto camera requests."""
import json,sys,statistics as st,collections,math
from pathlib import Path
f=Path(sys.argv[1])
s=json.loads((f.parent/'ready.json').read_bytes())
begin=s['samples'][0]['t']
data=[json.loads(z.read_bytes())for z in f.glob('block-*.json')if z.name!='block-1001.json']
steps=sorted([u for d in data for u in d['inputs']if u['t']>=begin],key=lambda x:x['t'])
ts=sorted(set(r['time']for d in data for r in d['events'] if r['event']=='shown' and r['time']>=begin))
def span(a,b):
    t=[x for x in ts if a<=x<b]
    if len(t)<2:return dict(n=len(t))
    g=sorted((y-x)*1000 for x,y in zip(t,t[1:]))
    return dict(n=len(t),seconds=b-a,fps=len(t)/(b-a),p95=g[math.ceil(.95*len(g))-1],maximum=max(g),over25=sum(x>25 for x in g))
shots=[]
strike=touch=None
for e in steps:
    if e['action']=='strike':strike=e['t'];touch=None
    elif e['action']=='contact':touch=e['t']
    elif e['action']=='stop' and touch and strike and strike<touch<e['t']<ts[-1]:
        shots.append(dict(t=strike,shot=span(strike,e['t']),roll=span(touch,e['t'])))
        strike=touch=None
result=dict(pid=s['pid'],actions=dict(collections.Counter(e['action']for e in steps)),shots=shots)
for key in ('shot','roll'):
    a=[r[key]for r in shots if 'fps'in r[key]]
    if not a:continue
    result[key]=dict(n=sum(z['n']for z in a),seconds=sum(z['seconds']for z in a),over25=sum(z['over25']for z in a))
    result[key]['fps']=result[key]['n']/result[key]['seconds']
print({k:v for k,v in result.items()if k!='shots'})
Path(sys.argv[2]).write_text(json.dumps(result,indent=1)+'\n')
