"""Inspect first two camera assignments and receipts, never replace a zero with later feedback."""
from trace52 import *
out={}
for mode,p in zip(('W51','W52C'),sys.argv[1:]):
    path=Path(p)/'direct.json'
    r=read(path)
    assert r['direct'] and r['status']=='gesture'
    pans=[e for e in r['events']if e['type']=='pan']
    x=[e for e in r['events']if e['type']=='aim']
    ms=lambda v:round(1.e3*(v-pans[0]['t']),4)
    events=lambda k:sorted((e for e in r['frames']if e['event']==k),key=lambda e:e['id'])
    g=events('get');z=events('will');end=events('did')
    h={e['id']:e['time']for e in events('shown')}
    assert len(g)==len(z)==len(end)
    rows=[]
    for i,f in enumerate(z[:4]):
        assert g[i]['time']<=f['start']<=f['time']<=end[i]['start']<=end[i]['time']<=g[i+1]['start']
        a=[j+1 for j,v in enumerate(x)if v['pose']==f['m']]
        b=[j+1 for j,v in enumerate(x)if v['pose'][12:15]==f['p'][12:15]]
        time=h[g[i]['id']]
        rows.append(dict(frame=i+1,model=a,presentationTranslation=b,stable=(f['m'],f['p'])==(end[i]['m'],end[i]['p']),
             acquireStart=ms(g[i]['start']),acquired=ms(g[i]['time']),will=ms(f['time']),receipt=ms(time)if time else 0))
    out[mode]=dict(raw=sha(path),n=len(x),start=pans[0]['xy'],end=pans[-1]['xy'],last=x[-1]['aim'],firstFrames=rows)
(base/'pan_start.json').write_text(json.dumps(out,indent=1))
