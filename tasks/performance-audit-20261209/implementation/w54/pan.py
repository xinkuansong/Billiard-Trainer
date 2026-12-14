"""Score only a new gesture using the W53 input/draw/GPU/receipt matching contract."""
import sys,json,hashlib,statistics as st
from pathlib import Path
H=Path(__file__).resolve().parent
old=H.parent/'w53'
d=Path(sys.argv[1])
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def read(p):return json.loads(p.read_bytes())
p=d/'direct.json'
assert sha(H.parent/'w51/events.py')==read(old/'identity.json')['w51Match']
original=(old/'pan.py').read_text()
prefix=original.split('for name,p in [')[0]
loop=original[original.index("    r=read(p)"):original.index("    print(name,rep['long']")]
ns={'__file__':str(old/'pan.py'),'newFile':p}
exec(prefix+"for name,p in [('W53',newFile)]:\n"+loop,ns)
rep=ns['out']['W53']
r=read(p)
ref0=read(old/'pan.json')['W53']
ref=Path(ref0['path'])
assert sha(ref)==ref0['sha']
baseline=read(ref)
aim=lambda a:[t for t in a['events'] if t['type']=='aim']
match=ns['match']
pans,x,rec,frames,start,seen,on,intervals=match(r)
gaps=[(a['at']-b['at'])*1000 for a,b in zip(list(seen.values())[1:],list(seen.values()))]
rep['same']={k:baseline[k]==r[k]for k in ['before','after','rate','closeup','msaa','scale','bounds']}
rep['same'].update({k:sum(t[k]==u[k]for t,u in zip(aim(baseline),x))for k in ('pose','aim','delta')})
rep['duration']=(r['release']-start)*1000
rep['directions']=len(seen)
rep['directionGaps']=ns['stats']([dict(x=v)for v in gaps],'x')
rep['firstMs']=1000*(next(iter(seen.values()))['at']-start)if seen else None
rep['startShown']=[i for i in (1,2)if i in seen]
rep['lateAge']=ns['stats']([a for a in rep['rows']if a['active'] and a['sample']>=300],'age')
rep['lateInput']=ns['stats']([a for a in rep['rows']if a['active'] and a['sample']>=300 and a['input']],'inputToPresent')
print({k:v for k,v in rep.items() if k not in ['path','groups','rows','sha','end']})
(d/'pan.json').write_text(json.dumps(rep,indent=1))
