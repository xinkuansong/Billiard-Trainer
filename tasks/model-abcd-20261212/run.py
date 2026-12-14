"""Build the four-arm macOS fixture from the archived reference used by the light tests."""
from pathlib import Path
import hashlib, os, json, subprocess, shutil

if not __debug__:
    raise RuntimeError('assertions required')
here = Path(__file__).resolve().parent
ev = Path(os.environ['QIUJI_TEST_EVIDENCE'])
work = Path(os.environ['QIUJI_TEST_WORK'])
pkg = Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
old = Path('output/local-test-runs/d1515bac02c140489d3cce2d26cabe9b/evidence')
expected = json.loads((old.parent / 'run.json').read_bytes())['evidence_sha256']
def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

asset = Path('CuePhys/Resources/ModelTrial20261010_TaiQiuZhuo.usdz')
assert sha(asset) == sha(pkg/'assets/table.usdz') == '73e43df002f07637656b767fdc105033d10f0d764f6d91aa7a5276cf1c885fb6'
for name in ['main.swift','camera.bin','balls.bin','W30-base.surface','B3-base.surface']:
    assert sha(old/name) == expected[name]
    if name != 'main.swift':
        shutil.copyfile(old/name, ev/name)
b3 = (ev/'B3-base.surface').read_text()
lights = b3[b3.index('float3 v62EmitterCenter'):b3.index('// Research-only mask predicate')]
lighting = Path('CuePhys/Core/Scene/MobileReferenceLighting.swift')
wood = lighting.read_text().split('static let matteWoodShader =')[1].split('"""')[1]
(ev/'wood.surface').write_text('#pragma declaration\n'+lights+wood)
s = (old/'main.swift').read_text()
s = s[:s.index('let rootNode=scene.rootNode')] + s[s.index('let rigURL='):]
s = s[:s.index('    let nodes: [SCNNode]')] + '''
    init(_ route:String) throws {
        let s=try makeScene(package)
        scene=s
        target=try Target(s.renderer,width,height)
        let lights=s.scene.rootNode.childNodes.compactMap{$0.light}
        try need(lights.count==2 && lights.allSatisfy{$0.type == .area && !$0.castsShadow && $0.intensity>0},"lights")
        configure(s)
        let base=try variant(route,"base")
        for m in s.mats {
            for (key,texture) in maps where base.contains(key) {
                m.setValue(SCNMaterialProperty(contents:texture),forKey:key)
            }
        }
        install(s,base)
    }
}
''' + s[s.index('enum BallLoader {'):]
s = s.replace('root.appendingPathComponent("assets/table.usdz"),options:nil','root.appendingPathComponent("assets/table.usdz"),options:[.checkConsistency:true]')
s = s.replace('try data.write(to:output.appendingPathComponent(name+".bgra8"))','')
s = s.replace('case "yaw":','''case "third":break
        case "under":
            let eye=SCNNode()
            eye.simdPosition=SIMD3(2.1,0.50,2.1)
            eye.simdLook(at:SIMD3(0,0.4,0))
            c=eye.simdTransform
        case "yaw":''')
s = s[:s.index('func residual(')] + (here/'bench.swift').read_text() + '\n' + s[s.index('final class AngleTrainingScene'):]
(ev/'main.swift').write_text(s)
inputs=[here/'run.py', here/'bench.swift',here/'PLAN.md',old/'main.swift',asset,lighting,
        pkg/'rig.json',pkg/'manifest.json',pkg/'reference-environment.hdr',*list((pkg/'assets').glob('*')),
        *list(Path('CuePhys/Resources').glob('*.bin')), *list(ev.glob('*.*'))]
def manifest():
    return {str(p):sha(p) for p in inputs if p.is_file() and p.name!='command.log'}
frozen=manifest()
(ev/'inputs.json').write_text(json.dumps(frozen,indent=2))
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'scene'],stderr=log,check=True)
env=os.environ.copy()
env.pop('MTL_CAPTURE_ENABLED',None)
subprocess.run([work/'scene',pkg,ev,'2360','360','motion',work],env=env,check=True)
assert manifest()==frozen
