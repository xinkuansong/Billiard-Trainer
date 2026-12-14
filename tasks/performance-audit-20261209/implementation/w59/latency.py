"""Link each accepted callback to its one recognizer entry. Count presence of every raw event independently."""
from pathlib import Path
import sys
from gesture import read,sha,stats,ms
import json
h=Path(__file__).resolve().parent
out={}
g=read(h/'gesture.json')
for name in ('baseline','cached'):
    d=Path(sys.argv[1])/name
    raw=read(d/'state.json')
    pairs=[]
    for event in raw['events']:
        if event['type']=='pan':pairs.append([event])
        else:pairs[-1].append(event)
    assert len(pairs[-1])==1 and pairs[-1][0]['state']==3 and all(len(z)==2 for z in pairs[:-1])
    assert g[name]['sha']==sha(d/'state.json')
    p0=pairs[0][0]['t']
    first4=read(d/'timing/delivery.json')[:4]
    l=[]
    for x in g[name]['changes']:
        pan,aim=pairs[x['input']-1]
        assert x['aim']==aim['aim'] and ms(aim['t'],p0)==x['accepted']
        l.append(dict(n=x['input'],enter=ms(pan['t'],p0),toAcceptance=ms(aim['t'],pan['t']),afterAcceptance=x['lag'],
                    full=round(x['shown']-ms(pan['t'],p0),5)))
    prep=raw['prep']
    origin=raw['start3D']
    a=out[name]=dict(source=sha(d/'state.json'),startMS=stats([l[0]['full']]),first4=first4,
        firstRender=min(ms(z['time'],origin) for z in prep if z['event']=='will' and z['time']>origin),
        firstDrawable=min(ms(z['time'],origin) for z in prep if z['event']=='get' and z['time']>origin),
        newDirectionPan=stats(z['full']for z in l),steadyPan=stats(z['full']for z in l if z['enter']>=300),
        lastPanToRelease=ms(raw['release'],pairs[-2][0]['t']),firstTwo=l[:2])
    print(name,{k:v for k,v in a.items()if k not in ('source','first4')})
(h/'latency.json').write_text(json.dumps(out,indent=1)+'\n')
