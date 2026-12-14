from pathlib import Path
import sys,os
base=Path(__file__).resolve().parent
old=base.parent/'moments'
sys.path.insert(0,str(old))
driverSource=(old/'run.py').read_text()
exec(driverSource.split("for name in ('run.py'")[0])
prior=Path('output/local-test-runs/026564ab13a3470284f1bed37582da1a')
here=base
for p in here.glob('*.py'):shutil.copyfile(p,ev/p.name)
shutil.copyfile(here/'PLAN.md',ev/'PLAN.md')
for name in ['build','cubic','fourth']:(ev/(name+'.metal')).write_text(frozen(name+'.metal'))
def host(names):
    return once(frozen('main.swift'),'for name in ["W", "P2", "C", "F", "G", "I", "J", "K"] {','for name in '+json.dumps(names)+' {')
def camera(s,poses):
    s=once(s,'mode=="validate" ? ["base"]:["base","turn","low","high","rack"]',json.dumps(poses))
    return once(s,'s.eye.simdTransform=pose=="low"', '''if pose.hasPrefix("height") {
            s.eye.simdPosition=SIMD3(-1.72, Float(pose.dropFirst(6))!, -0.31)
            s.eye.simdLook(at:SIMD3(0,0.8,0))
        } else {s.eye.simdTransform=pose.hasPrefix("yaw") ? State("yaw",Int(pose.dropFirst(3))!).camera : pose=="low"''').replace('cameraWorld))\n        SCNTransaction.flush()', 'cameraWorld))}\n        SCNTransaction.flush()')
def validate(s,names):
    (ev/'orders.json').write_text(json.dumps([names]))
    src=(old/'probe.py').read_text()
    exec(src[src.index("(ev/'main.swift').write_text"):src.index('out={}')])
def readImage(p,k):
    im=json.loads((ev/(p+'-validate.json')).read_bytes())['images']
    raw=(work/(p+'-'+k+'.rgba')).read_bytes()
    assert sha(raw)==im[k]
    a=np.frombuffer(raw,'<f2').reshape(1640,2360,4).astype('f')
    assert np.isfinite(a).all()
    return a.transpose(2,0,1)
