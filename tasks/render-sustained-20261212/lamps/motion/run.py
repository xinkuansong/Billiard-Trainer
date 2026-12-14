"""One macOS-only comparison with the archived fixture and original USDZ ball geometry."""
from pathlib import Path
import os, subprocess, json, hashlib, shutil
if not __debug__: raise RuntimeError("assertions required")
here=Path(__file__).resolve().parent
ev=Path(os.environ["QIUJI_TEST_EVIDENCE"])
work=Path(os.environ["QIUJI_TEST_WORK"])
source=Path("output/local-test-runs/746ae1a97e974ec3b6a0b8d202fd5819/evidence")
pkg=Path("output/render-lowdim-20261113/native-scene-guardcombo-package-r2")
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def once(s,a,b):
    assert s.count(a)==1,a
    return s.replace(a,b)
assert sha(source/'inputs.json')==json.loads((source.parent/'run.json').read_bytes())['evidence_sha256']['inputs.json']
for p,h in json.loads((source/'inputs.json').read_bytes()).items():assert sha(p)==h,p
for p,h in json.loads(Path('output/local-test-runs/1c66dc067b89492390a8c0917141ac54/evidence/sha.json').read_bytes()).items():assert sha(p)==h,p
assert sha(pkg/'assets/table.usdz')==json.loads((here.parent/'materials.json').read_bytes())['model']
files=['camera.bin','balls.bin','B3-base.surface','W30-base.surface']
for f in files:shutil.copyfile(source/f,ev/f)
loader=Path('CuePhys/Core/Scene/TableModelLoader.swift')
t=loader.read_text()
methods=t[t.index('    private static func extractBallNodes('):t.index('    /// `SCNNode.clone()`',t.index('    private static func firstGeometryNode('))]
methods=once(methods,'private static func extractBallNodes','static func extractBallNodes')
methods=once(methods,'simd_float3(worldTransform.m11, worldTransform.m12, worldTransform.m13)','SIMD3<Float>(Float(worldTransform.m11), Float(worldTransform.m12), Float(worldTransform.m13))')
methods=once(methods,'SCNVector3(worldScale, worldScale, worldScale)','SCNVector3(CGFloat(worldScale), CGFloat(worldScale), CGFloat(worldScale))')
src=(source/'native.swift').read_text()
main=src[:src.index('if mode=="trace"')]
main=once(main,'for n in remove {n.removeFromParentNode()}','''let parents=remove.compactMap{n -> (SCNNode,SCNNode)? in
    guard let p=n.parent, let name=n.name, removeNames.contains(name),name != "QiuGan" else{return nil}
    return (n,p)
}
for n in remove {n.removeFromParentNode()}''')
main=once(main,'let alignmentScene=', '''for (ball,parent) in parents {parent.addChildNode(ball)}
let ballMap=BallLoader.extractBallNodes(from:table,uniformScale:scale)
try need(ballMap.count==16,"USDZ balls")
for i in 0..<16 {
    let node=try unwrap(ballMap[i==0 ? "cueBall":"_"+String(i)],"missing ball")
    node.name="motionBall"+String(i)
    node.isHidden=true
    node.enumerateHierarchy {n,_ in
        for material in n.geometry?.materials ?? [] {material.lightingModel = .constant}
    }
    scene.rootNode.addChildNode(node)
}
let alignmentScene=''')
main+='\nenum BallLoader {\n'+methods+'\n}\n'+(here/'motion.swift').read_text()+src[src.index('final class AngleTrainingScene'):]
(ev/'main.swift').write_text(main)
inputs=[loader,here/'run.py',here/'motion.swift',here/'PLAN.md',source/'inputs.json',ev/'main.swift']+[ev/f for f in files]
(ev/'inputs.json').write_text(json.dumps({str(f):sha(f) for f in inputs},indent=2))
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'scene'],stderr=log,check=True)
env=os.environ.copy()
env.pop("MTL_CAPTURE_ENABLED",None)
subprocess.run([work/'scene',pkg,ev,'2360','360','motion',work],env=env,check=True)
