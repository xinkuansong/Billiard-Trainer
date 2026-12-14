"""Read managed evidence only. No rebuild, no device or shader execution."""
import json,itertools,hashlib
from pathlib import Path
import numpy as np
here=Path(__file__).resolve().parent
jobs=['818e5cc273de4d0b9bac84ee2f7a5b8f','b33d3805aade4f7d8081cab377a60ae5',
      '91c82a4a3c89436289b0a21c37d5fc6d','ba643ef011064cf8acbe19cbb8f2f578',
      '92c897b687964a99a7abe0aed5617340','66f9cebe57ff4216a70e11005b9eb5db','cabc3cfbce16457c8350ab8945f12f4e']
jobs.extend(['1645d4adfffa4f569cb4a71219ff09b6','9a6015abf6ed4543873ea8d2cba2ded7'])
root=Path('output/local-test-runs')
sha=lambda data:hashlib.sha256(data).hexdigest()
def data(j,name):return (root/jobs[j]/'evidence'/name).read_bytes()
def read(j,name):return json.loads(data(j,name))
count=0
for j,k in enumerate(jobs):
    meta=json.loads((root/k/'run.json').read_bytes())
    assert meta['state']=='reclaimed' and meta['exit_code']==0
    for path,digest in meta['evidence_sha256'].items():
        assert sha(data(j,path))==digest
        count+=1
for stage in ('','-fragment'):
    for case,values in [('control','4 2048 0 0'),('read','4 1984 0 0'),('compact','4 2048 64 256')]:
        assert data(3,case+stage+'.log').count((' '+values+' ').encode())==2
def frames(j):
    d=read(j,'shared.json' if j>=6 else 'tap.json')
    return {r['tag']:r for r in d['frames']}
setup=read(6,'shared.json')
for j in (4,5,6):
    d=read(j,'shared.json' if j>=6 else 'tap.json')
    assert all(d[k]==setup[k] for k in ('gpu','pose','slots'))
    assert data(j,'W30-W.surface')==data(4,'W30-W.surface') and data(j,'W30-tail.surface')==data(4,'W30-tail.surface')
    f=frames(j)
    assert f['restore']['sha']==f['original']['sha']
    if j==5:assert f['original']['sha']==frames(4)['original']['sha']
    assert all(0<a['gpuStartTime']<a['gpuEndTime'] for a in f.values())
    assert data(j,'main.swift').count(b'renderer.render(')==1
    if j<6:
        assert b'from:color, sourceSlice' not in data(j,'main.swift')
        assert f['normal']['sha']==f['seed']['sha']==f['disable']['sha']==f['reject']['sha']!=f['original']['sha']
        assert data(j,'read.mask')==data(j,'filled.mask')
assert sha(data(4,'W30-W.surface')).startswith('029ad2fb') and sha(data(4,'W30-tail.surface')).startswith('8449d0dd')
def bits(j,file):return np.frombuffer(data(j,file+'.mask'),dtype='<u4').reshape(1088,-1)
pairs=np.unpackbits(bits(4,'filled').view('u1'),axis=1,bitorder='little').reshape(1088,103,2,16)
allHits,repeated=[pairs[:,:,i,:].reshape(1088,-1)[:,:1640].astype(bool) for i in range(2)]
assert np.all(~repeated|allHits)
cells=bits(5,'filled').reshape(1088,1640,2)
agree=cells[:,:,1]>>16==0x4000
conflict=cells[:,:,1]==0
assert np.array_equal(allHits,agree|conflict)
assert not allHits[1160-832:1200-832,800:840].any()
assert np.all(cells[~allHits]==0xffffffff)
assert np.isfinite(cells[agree].view('<f2')[:,:3]).all()
assert np.array_equal(bits(5,'poisoned')[:,1::2]==0,allHits)
# Enumerate possible atomic interleavings for two fragments, including the poison write.
events=0
for left,right in itertools.product([(1,2),(1,3),(4,2),(4,3)],repeat=2):
    for order in set(itertools.permutations('AAABBB')):
        mem=[2**32-1]*2
        progress={'A':0,'B':0}
        different={'A':False,'B':False}
        for tag in order:
            j=progress[tag];progress[tag]+=1
            if j==2:
                if different[tag]:mem[1]=0
            else:
                v=(left if tag=='A' else right)[j]
                different[tag]|=mem[j] not in (2**32-1,v)
                mem[j]=min(mem[j],v)
        assert bool(mem[1])==(left==right)
        events+=1
f=frames(6)
assert list(f)==['original','preheat','normal','build','read','mark','cancel','restore']
assert all(t['hdr']==(k!='build') for k,t in f.items())
assert all(f[k]['sha']==f['original']['sha'] for k in ['preheat','normal','read','cancel','restore'])
assert f['mark']['sha']!=f['normal']['sha']
assert read(6,'counts.json')['mark']['outside']==0 and read(6,'counts.json')['mark']['changed']>1000000
assert setup['sheet']<=16*1024**2
w=json.loads((here.parent/'strip/review70.json').read_bytes())
g=w['gpu43']
gain=w['seedHot']['gpu']['median']
limit=g['warm']['sum']-gain
def packed(j,name):return np.unpackbits(np.frombuffer(data(j,name+'.bits'),dtype='u1')).reshape(2360,1640).astype(bool)
assert data(7,'main.swift')==data(8,'main.swift')
for j in (7,8):
    for name in ['W30-W.surface','W30-tail.surface','W30-finish.surface','rack.bin','pose.bin']:
        assert data(j,name)==data(6,name)
    records=frames(j)
    assert records['open']['sha']==records['cancel']['sha']==records['openAgain']['sha']
    assert records['closed']['sha']==records['closedControl']['sha']
    assert (records['revealed']['sha']==records['open']['sha'])==(j==8)
    assert not np.any(packed(j,'mixed')&packed(j,'marked'))
assert data(7,'changed.bits')==data(8,'changed.bits') and data(7,'mixed.bits')==data(8,'mixed.bits')
before,after=packed(7,'marked'),packed(8,'marked')
covered=packed(7,'changed')
assert np.argwhere(covered&before).tolist()==[[978,1328]]
assert not (covered&after).any() and not packed(8,'readDelta').any()
good=packed(8,'alphaOK')
safe=good.copy()
for i,j in itertools.product((-1,0,1),repeat=2):safe&=np.roll(good,(i,j),(0,1))
safe[:833]=False
safe[1919:]=False
assert not np.any(after&~safe)
assert not np.any(after&~before)
guard=dict(unguarded=read(7,'counts.json'),guarded=read(8,'counts.json'),retained=float(after.sum()/before.sum()),
   mismatchWithPriorMask=int((after!=(before&safe)).sum()),oldOverlapXY=[1328,978],
   controls=[frames(j)['open']['sha'] for j in (7,8)],
   firstUseMS={k:[v['cpuEncodeMS'],v['gpuMS'],v['wallMS']] for k,v in frames(8).items()})
result=dict(reveal=guard,controlSHA=[frames(j)['original']['sha'] for j in (4,5,6)],verifiedFiles=count,jobs=jobs,atomicOrders=events,
    touched=int(allHits.sum()),multiple=int(repeated.sum()),agree=int(agree.sum()),conflicts=int(conflict.sum()),
    source=sha(data(4,'W30-W.surface')),fragment=sha(data(4,'W30-tail.surface')),
    single=read(4,'counts.json'),unanimous=read(5,'counts.json'),shared=read(6,'counts.json'),
    sharedMiB=setup['sheet']/2**20,peakIfExtraResolveMiB=(setup['sheet']+setup['target']['resolve'])/2**20,
    ms={k:[v['cpuEncodeMS'],v['gpuMS'],v['wallMS']] for k,v in f.items()},
    referenceW30Only=dict(allA=g['allA'],warm=g['warm']['sum'],idealFreeTap=limit,idealPct=100*(1-limit/g['allA']),
                          additionalPoints=100*gain/g['allA'],perFrame= gain/43))
(here/'audit.json').write_text(json.dumps(result,indent=2)+'\n')
print({k:v for k,v in result.items() if k not in ['jobs','single','unanimous','shared','ms']})
