"""Compare the direct and grouped GPU algorithms on identically selected blocks."""
from inputs import *
import subprocess,os,shutil
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
for f in ('PLAN.md','inputs.py','block.py','rate.swift','rate.metal','rate.py'):
    shutil.copyfile(here/f,ev/f)
# Reuse exactly the offline eligibility and center arithmetic. Only the material inputs are sent.
module=(here/'block.py').read_text()
exec(module[:module.index('out={')])
samples=[];refs=[]
for name,raw,k,bed,balls,y in scenes():
    p,n,v,r=raw[:,:3],unit(raw[:,4:7]),unit(raw[:,8:11]),raw[:,11]
    x=np.c_[p,n,v,r]
    ok=bed&(margin(p,balls)>1.e-5)&(abs(p[:,1]-.8)<2.e-5)&(abs(p[:,0])<=1.27)&(abs(p[:,2])<=.635)&(n[:,1]>=.97)&(r>=.72)&(r<=.88)&(dot(n,v)[:,0]>.05)
    grid=np.full(400*600,-1);grid[k[ok]]=np.where(ok)[0]
    g=grid.reshape(100,4,150,4).transpose(0,2,1,3).reshape(-1,16)
    g=g[(g>=0).all(1)]
    c,u,dev=centered(x[g])
    ids=g[(dev<=limits).all(1)].ravel()
    assert not y[ids,3].any() and not y[ids,7].any()
    samples.append(np.c_[p[ids],np.zeros(len(ids)),n[ids],np.zeros(len(ids)),v[ids],r[ids]])
    refs.append(y[ids,12])
data=np.concatenate(samples).astype('<f4')
ref=np.concatenate(refs)
assert len(data)==len(ref)==170992
np.concatenate([data,data[-16:]]).tofile(work/'samples')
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
            assert len(got)==171008 and np.isfinite(got).all()
            proxy=abs(got[:len(ref)]-ref)*factor
            out[i]=dict(maximum=float(proxy.max()),p99=float(np.percentile(proxy,99)),above=int((proxy>1).sum()))
        print(out,flush=True)
        assert out[0]['maximum']<.01 and out[1]['above']>0 and out[2]['maximum']<.2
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
