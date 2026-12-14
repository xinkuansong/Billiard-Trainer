"""Compare the direct and grouped GPU algorithms including online deviation gating and fallback."""
from inputs import *
import subprocess,os,shutil
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
for f in ('PLAN.md','inputs.py','block.py','rate.swift','screen.metal','screen.py'):
    shutil.copyfile(here/f,ev/f)
# Reuse exactly the offline eligibility and center arithmetic. Only the material inputs are sent.
module=(here/'block.py').read_text()
exec(module[:module.index('out={')])
(ev/'rate.metal').write_bytes((here/'screen.metal').read_bytes())
samples=[];refs=[]
for name,raw,k,bed,balls,y in scenes():
    p,n,v,r=raw[:,:3],unit(raw[:,4:7]),unit(raw[:,8:11]),raw[:,11]
    x=np.c_[p,n,v,r]
    ok=bed&(margin(p,balls)>1.e-5)&(abs(p[:,1]-.8)<2.e-5)&(abs(p[:,0])<=1.27)&(abs(p[:,2])<=.635)&(n[:,1]>=.97)&(r>=.72)&(r<=.88)&(dot(n,v)[:,0]>.05)
    ids=np.where(ok)[0]
    assert not y[ids,3].any() and not y[ids,7].any()
    z=np.zeros((600*400,12))
    z[:,5]=1;z[:,9]=1;z[:,11]=.8
    z[k[ids]]=np.c_[p[ids],np.ones(len(ids)),n[ids],np.zeros(len(ids)),v[ids],r[ids]]
    ref=np.zeros(600*400)
    ref[k[ids]]=y[ids,12]
    order=np.arange(600*400).reshape(100,4,150,4).transpose(0,2,1,3).ravel()
    samples.append(z[order])
    refs.append(ref[order])
data=np.concatenate(samples).astype('<f4')
ref=np.concatenate(refs)
assert len(data)==len(ref)==1200000
data.tofile(work/'samples')
subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'rate.swift','-o',work/'run'],check=True)
out={}
for stage in ('validate','time'):
    with (ev/(stage+'.log')).open('w') as log:
        subprocess.run([work/'run',ev,work,stage],env=dict(os.environ,MTL_DEBUG_LAYER='1' if stage=='validate' else '0'),stderr=log,check=True)
    if stage=='validate':
        log=(ev/'validate.log').read_text().lower()
        assert 'validation enabled' in log and 'error:' not in log
        for i in range(3):
            got=np.fromfile(work/(str(i)+'.bin'),'<f4')
            assert len(got)==1200000 and np.isfinite(got).all()
            assert (got[data[:,3]==0]==0).all()
            if i==0:base=got
            if i==1:
                passed=got<0
                assert np.all(passed.reshape(-1,16).sum(1)%16==0)
            if i==2:assert np.array_equal(passed,got<0)
            proxy=abs(abs(got)-ref)*factor
            out[i]=dict(maximum=float(proxy.max()),p99=float(np.percentile(proxy,99)),above=int((proxy>1).sum()))
        print(out,flush=True)
        out['eligible']=int(data[:,3].sum())
        out['passed']=int(passed.sum())
        out['mixedSIMD']=int(np.count_nonzero(passed.reshape(-1,32).sum(1)==16))
        assert out[0]['maximum']<.01 and out[1]['maximum']<.01 and out[2]['maximum']<.2 and passed.sum()>100000
rows=json.loads((ev/'timing.json').read_bytes())
assert len(rows)==48 and max(r['thermal'] for r in rows)<2
timing=[]
for j in range(1,16):
    r=[t for t in rows if t['i']==j]
    keys=[t['method'] for t in r]
    if sorted(keys)==[0,1,2]:timing.append([r[keys.index(i)]['ms'] for i in range(3)])
assert len(timing)==12
a=np.array(timing)
out['medianMs']=np.median(a,0).tolist()
out['percentSaved']=np.median(100*(1-a/a[:,0:1]),0).tolist()
out['wins']=(a<a[:,0:1]).sum(0).tolist()
print(out)
(ev/'result.json').write_text(json.dumps(out,indent=2))
