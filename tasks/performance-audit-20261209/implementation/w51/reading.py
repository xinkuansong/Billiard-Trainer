from pathlib import Path
import sys,json,collections,statistics
dst=Path(sys.argv[1])
d=json.loads((dst/'state.json').read_bytes())
print({k:v for k,v in d.items() if k not in ('frames','samples')})
for s in d['samples']:
    f=[e for e in d['frames'] if e['n']==s['n']]
    x=s['inputs']
    a=x[0]['sent']
    mt=[e for e in f if e['event']=='will']
    print(s['n'],s['env'],s['rest'],s['solved'],len(x),[round((r['arrival']-a)*1000,1) for r in x[:4]],'queueMax',round(max((r['arrival']-r['sent'])*1000 for r in x),2))
    print(collections.Counter(e['event'] for e in f),collections.Counter((e['width'],e['height'],e['format']) for e in f if e['event']=='get'),'zero',sum(e['event']=='shown' and e['time']==0 for e in f))
    print('will',[(round((m['time']-a)*1000,1),next((r['index'] for r in x if r['pose']==m['m']),None)) for m in mt[:7]])
