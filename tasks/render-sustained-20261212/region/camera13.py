"""A16 captured camera transforms inside the archived simplified Mac host."""
import json,sys,hashlib,subprocess,os,shutil,ast,time
from pathlib import Path
here=Path(__file__).resolve().parent
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
m=json.loads((here/'transfer13.json').read_bytes())
p=Path('output/local-test-runs')/m['macRun']
pad=json.loads((here.parent/'response/device.json').read_bytes())
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
assert hashlib.sha256((pkg/'assets/table.usdz').read_bytes()).hexdigest()==json.loads((here.parent/'lamps/materials.json').read_bytes())['model']
def verified(name):
    d=(p/'evidence'/name).read_bytes()
    assert hashlib.sha256(d).hexdigest()==json.loads((p/'run.json').read_bytes())['evidence_sha256'][name]
    return d
for k in [*m['verifiedProgram']['inputs'],'W30-lut.surface','W30-mark.surface','balls.bin','camera.bin']:
    (ev/k).write_bytes(verified(k))
for f in [Path(__file__),here/'PLAN.md',here/'transfer13.json']:shutil.copyfile(f,ev/f.name)
s=verified('main.swift').decode()
def matrix(k):
    r=ast.literal_eval(pad[k]['cfg']['camera'][14:-1])
    assert len(r)==4 and all(len(v)==4 for v in r)
    return 'simd_float4x4(columns:('+','.join('V('+','.join(str(t) for t in v)+')' for v in r)+'))'
s=s.replace('        case "yaw":','        case "first":c='+matrix('first')+'\n        case "third":c='+matrix('third')+'\n        case "yaw":')
a=s.index('    let archive=',s.index('func bench('))
b=s.index('    for (j,order)',a)
s=s[:a]+'''    let hFrames=checks
    for arm in [0,1] {
        install(f.scene,f.sources[arm])
        show(f,balls,seq[0])
        _=try t.batch(8)
    }
    let orders=["AA","AJ","JA","JA","AA","AJ","AJ","JA","AA"]
'''+s[b:]
a=s.index('            for (i,x) in seq.enumerated()',s.index('func bench('))
b=s.index('            let tail=',a)
s=s[:a]+'''            for r in try t.batch(8) {
                gpu.append(r.gpu);wall.append(r.syncWall);enc.append(r.encode)
            }
            try need(f.scene.eye.simdTransform==seq[0].camera && seq[0].digest==(checks[0]["input"] as? String),"input drift")
'''+s[b:]
a=s.index('        let continuous=',s.index('try need(mode=="motion"'))
b=s.index('        for (key,seq)',a)
s=s[:a]+'''        let sequences=["third","first"].map{($0,[State($0,0)])}
'''+s[b:]
assert s.count('case "first":c=')==1
(ev/'main.swift').write_text(s)
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'scene'],stderr=log,check=True)
h=[]
for i in range(360):
    procs=[(float(t.split()[0]),t.split(None,1)[1]) for t in subprocess.check_output(['ps','-A','-o','pcpu=,comm='],text=True).splitlines()]
    h.append((sum(v for v,_ in procs),sum('swift-frontend' in k and v>10 for v,k in procs)))
    (ev/'cpu.json').write_text(json.dumps(h))
    if len(h)>=3 and all(n==0 and v<750 for v,n in h[-3:]):break
    time.sleep(1)
else:raise RuntimeError('no quiet window')
subprocess.run([work/'scene',pkg,ev,'2360','360','motion',work],check=True)
