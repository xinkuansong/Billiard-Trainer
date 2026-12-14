"""Separate camera-to-system evidence for zero receipts. Never add these to accepted display metrics."""
from pathlib import Path
import sys,json,hashlib
h=Path(__file__).resolve().parent
def load(p):return json.loads(p.read_bytes())
a=Path(sys.argv[1])
base=load(h/'result.json')
series={}
initial={}
for kind,r in base.items():
    d=a/kind/'gesture'
    for name in ['pipeline.json','direct.json','pan.json']:
        assert hashlib.sha256((d/name).read_bytes()).hexdigest()==r['hashes'][name]
    p=load(d/'pipeline.json')
    rec=load(d/'direct.json')
    pan=load(d/'pan.json')
    e=lambda label:sorted([z for z in rec['frames'] if z['event']==label],key=lambda z:z['id'])
    x=[z for z in rec['events'] if z['type']=='aim']
    start=next(z['t']for z in rec['events']if z['type']=='pan')
    o=e('will')[0]['time']
    rows=[];initial[kind]=[]
    for i,f in enumerate(p['rows']):
        assert f['candidates']==1 and f['k']==i+1
        row=pan['rows'][i]
        assert f['k']==row['k'] and abs(f['will']-row['sample'])<.01
        if i<3:
            w,y,g=[e(k)[i]for k in ('will','did','get')]
            assert g['start']<=g['time']<=w['start']<=w['time']<=y['start']<=y['time']
            assert y['time']<=e('get')[i+1]['start']
            assert w['m']==y['m'] and w['p']==y['p'] and w['p'][12:15]==w['m'][12:15]
            ix,=[k for k,item in enumerate(x)if item['t']<=w['time'] and w['m']==item['pose']]
            assert i==2 and f['appMatch'] and row['input']==ix+1 or i<2 and f['receipt'] is None and ix==i and not row.get('input')
            swap=(o-start)*1e3+f['swap']
            initial[kind].append(dict(k=i+1,input=ix+1,appReceipt=f['appMatch'],fromPanToWill=round((w['time']-start)*1e3,4),
                fromPanToSwap=round(swap,4),fromAimToSwap=round(swap-(x[ix]['t']-start)*1e3,4),targetFromPan=round((o-start)*1e3+f['targetRefresh'],4)))
        if (o-start)*1e3+f['swap']<=(rec['release']-start)*1e3:
            rows.append([f['k'],*[round(f[key]-f['will'],3)for key in ('targetRefresh','end','compEnd','swap')],int(bool(f['appMatch'])),int(f['k']in r['long'])])
    assert len(rows)==r['shown']+2
    series[kind]=rows
(h/'first.json').write_text(json.dumps(initial,indent=1)+'\n')
for name,data in initial.items():print(name,[(r['input'],r['fromPanToSwap'],r['fromAimToSwap'])for r in data])
template=(h/'chart.in.html').read_text()
(h/'index.html').write_text(template.replace('DATA_HERE',json.dumps(series,separators=(',',':'))))
