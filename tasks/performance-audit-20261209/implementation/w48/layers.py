"""Is a difference in the Metal content, or only after UI composition?"""
from pathlib import Path
import sys,json,hashlib,subprocess
root=Path(sys.argv[1]).resolve()
base=Path(__file__).resolve().parent
def read(f):return json.loads(f.read_bytes())
def sha(f):return hashlib.sha256(f.read_bytes()).hexdigest()
p=root/'pixels'
d=read(p/'result/state.json')
assert d['pid']==read(p/'launch.json')['result']['process']['processIdentifier']
assert d['status']=='done' and not d['control'] and d['foreground']
wanted={'before','opaque','restore','return','native','directTable','opaqueTable','nativeTable'}
assert set(d['captures'])==wanted
out={k:v for k,v in d.items() if k not in ('final','steps')}
out['sha']=sha(p/'result/state.json')
out['images']={k:sha(p/'result'/(k+'.png')) for k in wanted}
b=read(root/'VB/result/state.json')
out['states']={k:v==b['final']['before'] for k,v in d['final'].items()}
out['input']=all(d[k]==b[k] for k in ['mode','rotation','dimensions','visibleBalls'])
print({k:v for k,v in out.items() if k not in ['images','visibleBalls','rotation']})
groups={}
for ref,names in [('pixels',['before@opaque','before@restore','before@return','before@native','directTable@nativeTable','directTable@opaqueTable','directTable@before']),('VB',['before','before@opaque','before@native','before@return']),('wake',['before'])]:
    rows=json.loads(subprocess.check_output([root/'compare',root,'pixels',ref,*names]))
    for k,v in rows.items():
        print(ref,k,v['changed'],v['peak'],v['examples'][:2] if v['changed']<20 else '')
        if v['changed']>20:v.pop('examples')
    groups[ref]=rows
out['groups']=groups
(base/'layers.json').write_text(json.dumps(out,indent=1)+'\n')
assert all(d['captures'].values()) and out['input'] and all(out['states'].values())
assert d['nativePose'] and d['extraDraws']==0 and d['directFramesUnderReference']==0
