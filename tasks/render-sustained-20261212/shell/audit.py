"""Cross-check all expanded corner attributes against the frozen Metal streams."""
from pathlib import Path
import struct, hashlib, json
from collections import Counter
if not __debug__: raise RuntimeError("Checks required")
a=Path('output/local-test-runs/5f52a2b48ace408cb3f54c2076d1f970/evidence')
trace=Path('output/performance-daily-wave27-20261212/third.gputrace')
def sha(b):return hashlib.sha256(b).hexdigest()
def read(p):return json.loads(p.read_bytes())
for key,h in read(a/'inputs.json').items():assert sha(Path(key).read_bytes())==h
assert read(a.parent/'run.json')['exit_code']==0
v=read(Path(__file__).resolve().parents[1]/'load/vertices.json')
def payload(name):
    b=(trace/name).read_bytes()
    assert sha(b)==v['sha256'][name]
    return b
row=v['draws'][0]
idx=struct.unpack_from('<48429I',payload(row['index']))
attrs=[(payload(name),stride) for name,stride in row['bindings']]
digest=[sha(b''.join(b[i*w:(i+1)*w] for i in idx)) for b,w in attrs]
memo={}
remapped=[]
for i in idx:
    key=tuple(b[i*w:(i+1)*w] for b,w in attrs)
    remapped.append(memo.setdefault(key,len(memo)))
meta=read(a/'mesh.json')
assert digest==meta['original']==meta['after']
assert len(memo)==meta['unique']==19728 and len(idx)==meta['count']
assert sha(struct.pack('<48429I',*remapped))==meta['indices']
checks=read(a/'checks.json')
assert [e['pose'] for e in checks]==[0,1,2]
assert all(c['a']==c['aa']==c['restore'] for c in checks)
assert [c['a']==c['b'] for c in checks]==[True,False,True]
assert not list(a.glob('time-*.json'))
orig,new=[(a/(label+'-1.bgra8')).read_bytes() for label in ['original','candidate']]
assert len(orig)==len(new)==2360*1640*4
assert [sha(orig),sha(new)]==[checks[1][k] for k in ('a','b')]
channels=Counter()
pixels=Counter()
for i in range(0,len(orig),4):
    if orig[i:i+4]!=new[i:i+4]:
        delta=[abs(x-y) for x,y in zip(orig[i:i+4],new[i:i+4])]
        channels.update(v for v in delta if v)
        pixels[max(delta)]+=1
assert checks[1]['changed']==dict(changedPixels=sum(pixels.values()),changedChannels=sum(channels.values()),maximumChannelDifference=max(pixels))
print(json.dumps(dict(run=a.parent.name,mesh=meta,controls=[c['hidden']['changedPixels'] for c in checks],
   changed=[c['changed'] for c in checks],maxChannelDeltaByPixel=dict(sorted(pixels.items()))),indent=2))
