"""End-to-end Mac research table with actual W30 SCNMaterials and full HDR."""
from pathlib import Path
folder=Path(__file__).resolve().parent
exec((folder/'binding14.py').read_text().split("s=once(s,'    let m=")[0])
for name in ('table14.py','table14.swift'):
    shutil.copyfile(folder/name,ev/('s14-'+name))
mark='// INSERT_BINDING'
h=(folder/'table14.swift').read_text()
h=once(h,mark,(folder/'binding14.swift').read_text())
s=s[:s.index('func experiment() throws {')]+h+s[s.index('do {try experiment()}'):]
s=once(s,'.storeAndMultisampleResolve','.multisampleResolve')
(ev/'main.swift').write_text(s)
prior=Path('output/local-test-runs/b4b0306a832f46f3b9936c6bb6767dd4')
frames=(prior/'evidence/frames.bin').read_bytes()
assert sha(frames)==json.loads((prior/'run.json').read_bytes())['evidence_sha256']['frames.bin']
(work/'stream14').write_bytes(frames)
run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'main'],'build.log')
import time
loads=[]
for _ in range(360):
    rows=subprocess.check_output(['ps','-A','-o','pcpu=,comm=']).decode().strip().splitlines()
    values=[(float(x.split()[0]),x.split(None,1)[1]) for x in rows]
    loads.append([sum(v for v,k in values),sum('swift-frontend' in k and v>10 for v,k in values)])
    (ev/'cpu.json').write_text(json.dumps(loads))
    if len(loads)>=3 and all(n==0 and v<750 for v,n in loads[-3:]):break
    time.sleep(1)
else:raise RuntimeError('No quiet window')
with (ev/'time.log').open('w') as log:
    subprocess.run([work/'main',pkg,ev,'2360','120','time',work],stderr=log,check=True,
                   env=dict(os.environ,BIND14='packed',MTL_DEBUG_LAYER='0'))
r=json.loads((ev/'table14.json').read_bytes())
assert r['stream']==sha(frames)
out=[]
for i in range(24):
    def load(label):
        data=(work/(label+str(i)+'.half')).read_bytes()
        assert r['hashes'][label+str(i)]==sha(data)
        a=np.frombuffer(data,'<f2').reshape(1640,2360,4).astype('f')
        assert np.isfinite(a).all() and np.max(a[:,:,:3])>.1
        return a
    a,b=load('W'),load('P')
    d=np.abs(a-b)
    e=d[:,:,:3].max(2)
    y,x=np.unravel_index(e.argmax(),e.shape)
    out.append(dict(peak=float(e.max()),xy=[int(x),int(y)],a=a[y,x].tolist(),b=b[y,x].tolist(),
                    alpha=float(d[:,:,3].max()),changed=int((e>0).sum()),over01=int((e>.01).sum()),
                    over05=int((e>.05).sum()),p999=float(np.quantile(e,.999)),temp=float(np.abs(b-a-last).max()) if i%12 else None))
    last=b-a
(ev/'visual.json').write_text(json.dumps(out,indent=1))
print('worst',max(d['peak'] for d in out),'changed',sum(d['changed'] for d in out))
