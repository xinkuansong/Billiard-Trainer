"""Report exact input coverage separately from a newer pose first reaching the screen."""
import sys, json, hashlib
from pathlib import Path
h=Path(__file__).resolve().parent
gate=Path(sys.argv[1]).name=='gate'
outDir=h/'gate' if gate else h
d=Path(sys.argv[1])/'timing'
def read(p):return json.loads(p.read_bytes())
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
state=read(d/'state.json')
timing=read(outDir/'timing.json')
assert sha(d/'state.json')==timing['source'] and timing['pid']==state['pid']
modes={}
for s,t in zip(state['samples'],timing['runs'],strict=True):
    assert s['mode']==t['mode'] and s['accepted']==state['sourceDeltas']
    zero=s['inputs'][0]['arrival']
    def ms(v):return round((v-zero)*1000,4)
    def rd(v):return round(v,4)
    frames=t['rows']
    confirmed=[f for f in frames if f.get('appMatch') is True and f.get('input')]
    assert all(f['candidates']==1 and f['compEnd']<=f['swap'] for f in confirmed)
    coverage={}
    for f in confirmed:
        coverage.setdefault(f['input'],f)
    rows=[]
    for i,a in enumerate(s['inputs'],1):
        assert a['index']==i
        f=coverage.get(i)
        newer=next((x for x in confirmed if x['input']>=i),None)
        row=dict(i=i,planned=ms(a['planned']),sent=ms(a['sent']),arrival=ms(a['arrival']),end=ms(a['end']),
                wait=rd((a['arrival']-a['sent'])*1000),exact=None,newer=None)
        if f:
            row['exact']=dict(frame=f['k'],swap=f['swap'],fromSent=rd(f['swap']-ms(a['sent'])),fromArrival=rd(f['swap']-ms(a['arrival'])))
        if newer:
            row['newer']=dict(input=newer['input'],swap=newer['swap'],fromSent=rd(newer['swap']-ms(a['sent'])))
        rows.append(row)
    modes[s['mode']]=dict(inputs=rows,unique=list(coverage),frames=len(frames),
        matched=sum(f.get('appMatch') is True for f in frames),unconfirmed=[f['k'] for f in frames if not f.get('appMatch')],
        misses=[f['k'] for f in frames if f.get('miss')])
    print('mode',s['mode'],'exact coverage',list(coverage),'misses',modes[s['mode']]['misses'])
    for row in rows:print(row)
candidate,ref=modes[1],modes[0]
common=sorted(set(ref['unique'])&set(candidate['unique']))
paired={i:rd(candidate['inputs'][i-1]['exact']['fromSent']-ref['inputs'][i-1]['exact']['fromSent']) for i in common}
print('candidate minus reference by actual send time',paired)
(outDir/'visible.json').write_text(json.dumps(dict(timing=sha(outDir/'timing.json'),source=timing['source'],modes=modes,deltaByInputMS=paired),indent=1)+'\n')
