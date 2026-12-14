"""Short deterministic image case. Retain all differences, including non-aim content."""
from pathlib import Path
import hashlib,json,sys
base=Path(__file__).resolve().parent
home=Path(sys.argv[1])
def read(f):return json.loads(f.read_bytes())
def sha(f):return hashlib.sha256(f.read_bytes()).hexdigest()
pix=read(base/'pixels-fixed.json')
checks={}
data={}
cases={}
for tag in ['VA','VB']:
    f=home/tag/'result/state.json'
    obj=read(f)
    assert obj['pid']==read(home/tag/'launch.json')['result']['process']['processIdentifier']
    assert obj['status']=='done' and obj['control']==(tag=='VA') and obj['foreground']
    assert all(obj['captures'].values()) and len(obj['captures'])==3
    assert obj['counts']['release']['intents']==7 and obj['counts']['loupe']['intents']==6
    checks[tag+'.visible']=obj['counts']['loupe']['visible']>0 and obj['hasSnapshot'] and not obj['counts']['release']['visible']
    checks[tag+'.routing']=(obj['counts']['release']['filtered']>0)==(tag=='VB') and not obj['counts']['loupe']['filtered']
    cases[tag]=obj
    data[tag]=dict(sha=sha(f),pid=obj['pid'],rotation=obj['rotation'],counts=obj['counts'],images={k:sha(f.parent/(k+'.png')) for k in pix})
a,b=cases.values()
for k in ('rotation','visibleBalls','dimensions','mode'):
    checks[k]=a[k]==b[k]
for k,row in pix.items():
    checks['state.'+k]=a['final'][k]==b['final'][k]
    checks['pixels.'+k]=row['w']==2360 and row['h']==1640 and row['centerColors']>1 and row['changed']==0
failed=[k for k,v in checks.items() if not v]
(base/'visual.json').write_text(json.dumps(dict(cases=data,checks=checks,failed=failed),indent=2)+'\n')
print('failed:',failed,'changed:',{k:r['changed'] for k,r in pix.items()})
for k in pix:
    print(k,[f for f in a['final'][k] if a['final'][k][f]!=b['final'][k].get(f)])
assert not failed
