"""Same-frame three-arm incremental comparison for analytic diffuse path."""
from pathlib import Path
import os,hashlib,json,shutil,subprocess,numpy as np
if not __debug__:
    raise RuntimeError("assertions required")
ev=Path(os.environ["QIUJI_TEST_EVIDENCE"])
work=Path(os.environ["QIUJI_TEST_WORK"])
here=Path(__file__).resolve().parent
pkg=Path("output/render-lowdim-20261113/native-scene-guardcombo-package-r2")
prev=Path("output/local-test-runs/b8eeeef74e3c444e8375bbd98a938161/evidence")
hashes=json.loads((prev.parent/'run.json').read_bytes())['evidence_sha256']
def get(name):
    p=prev/name
    assert hashlib.sha256(p.read_bytes()).hexdigest()==hashes[name]
    return p
def one(s,a,b):
    assert s.count(a)==1,a
    return s.replace(a,b)
for name in ['W30-base.surface','W30-lut.surface','camera.bin','balls.bin','response.bin']:
    shutil.copyfile(get(name),ev/name)
for p in [Path(__file__),here/'plane.metal',here/'COMBINED.md']:
    shutil.copyfile(p,ev/p.name)
assert hashlib.sha256((pkg/'assets/table.usdz').read_bytes()).hexdigest()==json.loads((here.parent/'lamps/materials.json').read_bytes())['model']

def field(x,z):
    p=np.stack(np.broadcast_arrays(x,0.8,z),axis=-1)
    total=np.zeros_like(p)
    for center in [-.6349999904632568,.6349999904632568]:
        c=np.array([0,3,center])-p
        u=np.array([2.5399999618530273,0,0])
        w=np.array([0,0,.6349999904632568])
        panel=np.zeros_like(p)
        rays=[d/np.linalg.norm(d,axis=-1,keepdims=True) for d in [c-u-w,c-u+w,c+u+w,c+u-w]]
        for a,b in zip(rays,rays[1:]+rays[:1]):
            q=np.cross(a,b)
            norm=np.linalg.norm(q,axis=-1,keepdims=True)
            panel+=q*np.arctan2(norm,(a*b).sum(axis=-1,keepdims=True))/norm
        assert np.all(panel[...,1]>0)
        total+=panel*.5
    return total

x,z=np.meshgrid(np.linspace(-1.27,1.27,257),np.linspace(-.635,.635,129))
bias=np.array([1.,0.,1.])
values=(field(x,z)+bias)/2
assert values.min()>=0 and values.max()<=1,(values.min(),values.max())
table=np.zeros((129,257,4),dtype='<u2')
table[:,:,:3]=np.rint(values*65535)
table.tofile(ev/'plane.bin')
decoded=table[...,:3].astype(float)*2/65535-bias
mid=(decoded[1:,1:]+decoded[:-1,1:]+decoded[1:,:-1]+decoded[:-1,:-1])/4
truth=field((x[1:,1:]+x[:-1,:-1])/2,(z[1:,1:]+z[:-1,:-1])/2)
err=np.linalg.norm(mid-truth,axis=-1)
(ev/'accuracy.json').write_text(json.dumps(dict(samples=err.size,peak=err.max(),p99=np.quantile(err,.99))))
print('plane',err.max(),flush=True)

src=get('W30-lut.surface').read_text()
src=one(src,'texture2d<float> clothResponse;','texture2d<float> clothPlane;\ntexture2d<float> clothResponse;')
src=one(src,'E=v62PanelDiffuse(p,n)*(E/max(unoccludedE,float3(0.000001)));',(here/'plane.metal').read_text())
(ev/'W30-joint.surface').write_text(src)
mark=one(src,'planeIrradiance=float3(1.0,0.985,0.96)*(12.96944123374527/3.14159265)*dot(n,planeDirection);','planeIrradiance=float3(4.0,0.0,0.0)+1e-6*planeDirection;')
(ev/'W30-mark.surface').write_text(mark)
for key in ['yaw','roll','spread']:
    shutil.copyfile(get(f'W30-{key}.json'),ev/f'H-{key}.json')
s=get('main.swift').read_text()
s=one(s,'    "clothResponse":load','    "clothPlane":load(output.appendingPathComponent("plane.bin"),.rgba16Unorm,257,129,1),\n    "clothResponse":load')
s=one(s,'["base","lut","mark"]','["base","joint","mark","lut"]')
s=one(s,'for route in ["W30","B3"]','for route in ["W30"]')
i=s.index('    for j in 0..<9 {',s.index('func bench('))
j=s.index('            show(f,balls,seq[0])',i)
s=s[:i]+'''
    let archive=output.appendingPathComponent("H-"+key+".json")
    let old=try JSONSerialization.jsonObject(with:Data(contentsOf:archive)) as! [String:Any]
    let hFrames=old["frames"] as! [[String:Any]]
    for arm in [0,3,1] {
        install(f.scene,f.sources[arm])
        for x in seq { show(f,balls,x); _=try t.frame() }
    }
    let orders=["AA","AHJ","HJA","JAH","AA","JHA","AJH","HAJ","AA"]
    for (j,order) in orders.enumerated() {
        let aa=order=="AA"
        for ch in order {
            let arm = String(ch)
            let id = ch=="A" ? "a":"b"
            let refs = ch=="H" ? hFrames:checks
            install(f.scene,f.sources[ch=="H" ? 3:(ch=="J" ? 1:0)])
''' + s[j:]
s=one(s,'first==(checks[0][id]','first==(refs[0][id]')
s=one(s,'tail==(checks.last![id]','tail==(refs.last![id]')
(ev/'main.swift').write_text(s)
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'scene'],stderr=log,check=True)
subprocess.run([work/'scene',pkg,ev,'2360','360','motion',work],check=True)
