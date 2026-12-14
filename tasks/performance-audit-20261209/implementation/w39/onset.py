"""Single six-input trace, separate from the full F1 and F2 samples."""
import json, sys, collections, hashlib
from pathlib import Path
home=Path(__file__).resolve().parent
out=Path(sys.argv[1])
ev=Path((out/'run.txt').read_text().strip())/'evidence'
path=ev/'T1'
data=json.loads((path/'motion.json').read_text())['events']
rows=lambda k:[r for r in data if r['k']==k]
def by(k,field='seq'):
    d={r[field]:r for r in rows(k)}
    assert len(d)==len(rows(k))
    return d
status=json.loads((path/'done.json').read_text())
assert status['status']=='complete' and status['pid']==json.loads((path/'started.json').read_text())['pid']
origin=rows('arrival')[0]['src']
ms=lambda t:round((t-origin)*1000,6)
marks,requests,sub,gpu=[by(k) for k in ('mark','issued','submit','gpu')]
get,on=by('get','j'),by('on','j')
assert all(x.keys()==requests.keys() for x in (marks,sub,gpu,get,on))
assert len(rows('input'))==6 and not rows('failed')
assert len(rows('will'))==len(requests)
frames=[]
for seq,r in requests.items():
    d,s,g,p,m=[v[seq] for v in (get,sub,gpu,on,marks)]
    assert g['status']==4 and not g['error'] and s['issued']==r['t']<=d['t']<=d['end']<=s['start']<=s['end']
    w,=[v for v in rows('will') if s['start']<=v['t']<=s['encoded']]
    pair=[i+1 for i,x in enumerate(rows('input')) if x['pose'][12:15]==w['pose'][12:15]]
    frames.append(dict(seq=seq,eye=pair,drawable=d['drawable'],issue=ms(r['t']),mark=[ms(m['t']),ms(m['end'])],get=ms(d['t']),ready=ms(d['end']),commit=ms(s['end']),
                   gpu=[ms(g['t']),ms(g['end'])],callback=ms(p['callback']),shown=ms(p['t']) if p['t']>0 else None))
print('PID',status['pid'],'counts',len(frames),'zero',[f['seq'] for f in frames if f['shown']==None])
for f in frames[:5]:print(f)
print('config',(path/'config.json').read_text())
files=[*path.glob('*.json'),ev/'trace-cmd.json',ev/'setup.py',ev/'identity0.json',ev/'LampMotion.swift']
(home/'T1.json').write_text(json.dumps(dict(run=ev.parent.name,status=status,sha256={str(p.relative_to(ev)):hashlib.sha256(p.read_bytes()).hexdigest() for p in files},
   counts=dict(collections.Counter(r['k'] for r in data)),origin=origin,frames=frames,release=ms(rows('release')[0]['t'])),indent=1))
