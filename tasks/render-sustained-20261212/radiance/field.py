"""Compile the sparse offline fit to packed rows. Check the real hardware sampler."""
from pathlib import Path
import sys,os,shutil,time,subprocess,json
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here/'light'))
for k in ('VECLIB_MAXIMUM_THREADS','OPENBLAS_NUM_THREADS','OMP_NUM_THREADS'):os.environ[k]='1'
from sparse15 import src,np,prepare,projected,packet
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
for fn in ['field.py','field.swift','field.metal','PLAN.md','light/sparse15.py','light/surface15.py']:
    shutil.copyfile(here/fn,ev/Path(fn).name)
c,w,order,info=prepare(*src.offline(),'log')
good=np.zeros_like(c)
ix=np.unravel_index(order[:info['allowed']],c.shape)
good[ix]=c[ix]
coef,cost=packet(c,np.array(info['sup']),order,8192,projected(good,'log'))
old=json.loads((here/'light/log15.json').read_bytes())['tests']['8192']['cost']
assert all(cost[k]==old[k]for k in ('scalarFMA','packedBytes','directionPairs','positionPairs'))
idx=[];rows=[];values=[];ranges=[0]
for channel in coef.T.reshape(96,20,-1).transpose(1,0,2):
    for i,block in enumerate(channel):
        nonzero=np.flatnonzero(block)
        if not len(nonzero):continue
        idx.extend(nonzero)
        values.extend(block[nonzero])
        rows.append([i,len(idx)])
    ranges.append(len(rows))
assert len(idx)==8192 and len(idx)+len(rows)==cost['scalarFMA']
for k,x,t in [('value',values,'<f4'),('index',idx,'<u2'),('row',rows,'<u2'),('range',ranges,'<u2')]:
    np.array(x,dtype=t).tofile(ev/(k+'.bin'))
eyes=[];labels=[]
for i,(group,key,eye,x) in enumerate(src.inputs()):
    _,warp,_=src.points(eye)
    eyes.append([*eye,warp])
    labels.append([group,key,len(x)])
    x.astype('<f4').tofile(work/f'x{i}')
    src.truth(x,src.L8).tofile(work/f't{i}')
np.array(eyes,dtype='<f4').tofile(ev/'eyes.bin')
(ev/'labels.json').write_text(json.dumps(labels))
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'swiftcache',ev/'field.swift','-o',work/'run'],stderr=log,check=True)
loads=[]
for _ in range(360):
    lines=subprocess.check_output(['ps','-A','-o','pcpu=,comm=']).decode().strip().splitlines()
    ps=[(float(x.split()[0]),x.split(None,1)[1])for x in lines]
    loads.append([sum(v for v,k in ps),sum('swift-frontend' in k and v>10 for v,k in ps)])
    (ev/'cpu.json').write_text(json.dumps(loads))
    if len(loads)>=3 and all(n==0 and v<750 for v,n in loads[-3:]):break
    time.sleep(1)
else:raise RuntimeError('no quiet window')
with (ev/'metal.log').open('w') as log:
    subprocess.run([work/'run',ev,work,str(len(eyes))],stderr=log,stdout=log,check=True,env=dict(os.environ,MTL_DEBUG_LAYER='0'))
raw=json.loads((ev/'cost.json').read_bytes())
rows=raw['rows']
out=dict(device=raw['device'],n=len(rows),cost=cost,median=float(np.median([x['gpu']for x in rows])),
         p95=float(np.percentile([x['gpu']for x in rows],95)),groups={})
for i,(group,key,n) in enumerate(labels):
    y=np.fromfile(ev/f'y{i}','<f4')
    target=np.fromfile(work/f't{i}','<f8')
    x=np.fromfile(work/f'x{i}','<f4').reshape(-1,10)
    assert len(y)==len(target)==n and np.isfinite(y).all()
    err=abs(y-target)
    rec=out['groups'].setdefault(group,dict(n=0,over=0,peak=0,fail={}))
    rec['n']+=n;over=int((err>.0001).sum());rec['over']+=over
    if over:rec['fail'][key]=over
    j=err.argmax()
    if err[j]>rec['peak']:rec.update(peak=err[j],name=key,q=x[j].tolist(),actual=float(y[j]),reference=target[j])
(ev/'result.json').write_text(json.dumps(out,indent=1,allow_nan=False)+'\n')
print(out['median'],out['p95'],[(k,r['n'],r['over'],r['peak'])for k,r in out['groups'].items()])
