"""Verify the new sampler-only experiment, including all mip levels."""
import sys,json,hashlib,numpy as np
from pathlib import Path
from analysis import read
from pack import packed
import static
here=Path(__file__).resolve().parent
if not __debug__:raise RuntimeError('requires assertions')
proof={}
def verify(uid,ok):
    root=Path('output/local-test-runs')/uid
    ev=root/'evidence'
    meta=read(root/'run.json')
    assert (meta['exit_code']==0)==ok and meta['state']=='reclaimed'
    for k,h in meta['evidence_sha256'].items():
        assert hashlib.sha256((ev/k).read_bytes()).hexdigest()==h
    proof[uid]=dict(exit=meta['exit_code'],files=len(meta['evidence_sha256']))
    return ev
verify('fb15856fbb7d4b4a860af398223f5dbe',False)
main=verify('06ebad01b5b54e38beae1e21538cded0',True)
validated=verify('d8be861f67c4478bbd6c1a8c6bff2108',False)
assert 'No quiet window' in (validated/'command.log').read_text()
ev=verify('90ef9dee60af4c0ea1dc13b11c1e4b68',True)
for k in ['main.swift','levels.json','base-validate.json','validate.log','f15.metal','packed.metal','orders.json']:
    assert (validated/k).read_bytes()==(ev/k).read_bytes()
assert (ev/'pack_time.py').read_bytes()==(here/'pack_time.py').read_bytes()
assert read(ev/'inputs.json')['native']=='2ff728214fc497c9c2314a5aa2f5b596ce186ba6a33dacafe6c79d67d323acb0'
for name in ['variants.py','probe.swift','PLAN.md','run.py','pack.py','PACK.md']:
    assert (ev/name).read_bytes()==(here/name).read_bytes()
assert (ev/'f15.metal').read_bytes()==(main/'f15.metal').read_bytes()
assert (ev/'packed.metal').read_text()==packed((main/'f15.metal').read_text())
log=(ev/'validate.log').read_text().lower()
assert 'validation enabled' in log and 'error:' not in log
assert all(v<850 and n==0 for v,n in read(ev/'cpu.json')[-4:-1])
levels=read(ev/'levels.json')
assert len(levels)==12
ranges=[]
for i,item in enumerate(levels):
    def get(k):
        name=f'MTLTexture-{k}-0-mipmap{i}-slice0'
        f=static.trace/name
        block=f.read_bytes() if f.is_file() else static.block(name.encode())
        return block[256:256+4*(2048>>i)**2]
    a,b=get(142),get(139)
    assert set(a[3::4])=={255}
    ranges.append(dict(level=i,rangeR=[min(b[0::4]),max(b[0::4])],gray=b[0::4]==b[1::4]==b[2::4]))
    c=bytearray(a);c[3::4]=b[0::4]
    assert len(a)==len(b)==len(c)==item['size']
    assert [read(ev/'inputs.json')[f'{k}-{i}'] for k in [142,139,143]]==item['sha']
    assert [hashlib.sha256(buf).hexdigest() for buf in (a,b,c)]==item['sha']
result=dict(proof=proof,thermal=1,roughness=ranges,bytesPerMap=sum(v['size'] for v in levels),poses={})
def measure(ev,k,rounds,thermal):
    trace=read(ev/(k+'-time.json'))
    ref=read(main/(k+'-time.json'))
    assert all(trace[f]==ref[f] for f in ['device','balls','active'])
    assert trace['images']['packed']==trace['images']['f15']==ref['images']['f15']
    rows=trace['rows']
    states=sorted({x['thermal'] for x in rows})
    if thermal is not None:assert states==[thermal]
    assert len(rows)==3*rounds and all(x['thermal']<2 and len(x['gpu'])==10 and min(x['gpu'])>0 for x in rows)
    order=read(ev/'orders.json')
    pairs=[];jitter=[];sensitivity=[]
    for i in range(rounds):
        g=rows[3*i:3*i+3]
        if i%2:g=g[::-1]
        assert [r['arm'] for r in g]==['f15','f15','packed']
        assert all(r['round']==i and r['arm']==order[i][r['index']] for r in g)
        ctrl,base,alt=[np.mean(r['gpu']) for r in g]
        jitter.append(abs(1-base/ctrl));pairs.append(1-alt/base)
        sensitivity.append(1-np.median(g[2]['gpu'])/np.median(g[1]['gpu']))
    limits=max(.05,2*np.median(jitter));mid=np.median(pairs)
    sides=[np.median(pairs[i::2]) for i in [0,1]]
    times={a:np.percentile([t for r in rows if r['arm']==a for t in r['gpu']],[50,95]).tolist() for a in ['f15','packed']}
    record=dict(states=states,sha=trace['images']['packed'],times=times,pairs=pairs,noise=jitter,median=mid,sides=sides,
        medianSensitivity=np.median(sensitivity),threshold=limits,passSpeed=bool(mid>limits and min(sides)>0))
    print(k,np.round(list(times.values()),4).flatten(),np.round(100*np.array([mid,*sides,np.median(jitter),limits,np.median(sensitivity)]),3))
    return record
for k in ['base','turn','low','high','rack']:
    result['poses'][k]=measure(ev,k,16,1)
uid='bc0116bf440c440b88b9441c96ea9903'
status=read(Path('output/local-test-runs')/uid/'run.json')
extra=verify(uid,status['exit_code']==0)
assert (extra/'low.py').read_bytes()==(here/'low.py').read_bytes()
for name in ['packed.metal','f15.metal','levels.json']:
    assert (extra/name).read_bytes()==(ev/name).read_bytes()
assert (extra/'main.swift').read_text()==(ev/'main.swift').read_text().replace('["base","turn","low","high","rack"]','["low"]')
if status['exit_code']==0:
    assert all(v<600 and n==0 for v,n in read(extra/'cpu.json')[-4:-1])
    result['lowOnly']=measure(extra,'low',32,None)
else:
    assert 'No quiet window' in (extra/'command.log').read_text()
    assert not (extra/'low-time.json').exists() and len(read(extra/'cpu.json'))==90
    result['lowOnly']=dict(timed=False)
(here/'pack.json').write_text(json.dumps(result,indent=2,allow_nan=False)+'\n')
print(result['proof'],result['bytesPerMap'])
