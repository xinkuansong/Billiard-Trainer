"""Isolated macOS capture. Run only through the local test lifecycle."""
import hashlib, json, os, shutil, subprocess
from pathlib import Path

if not __debug__: raise RuntimeError("verification requires assertions")
here=Path(__file__).resolve().parent
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
scene=Path("CuePhys/Core/Scene")
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
ref=Path('output/local-test-runs/8e4d71b242e1444fb033255077313261/evidence')
old=Path('output/local-test-runs/1c66dc067b89492390a8c0917141ac54/evidence')
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def once(s,a,b):
    assert s.count(a)==1,a
    return s.replace(a,b)
def part(s,a,b):return s[s.index(a):s.index(b,s.index(a))]
assert sha(old/'sha.json')=='4657f12892bc2b9fde57bec54d7118a6ac534cf20a68cd4461e03a81c06706bf'
for p,h in json.loads((old/'sha.json').read_text()).items(): assert sha(p)==h,p
for p,h in json.loads((here.parent/'load/data.json').read_text())['source']['checked'].items():
    if '/Scene/' in p: assert sha(p)==h
assert sha(pkg/'assets/table.usdz')==sha('CuePhys/Resources/ModelTrial20261010_TaiQiuZhuo.usdz')
for p,h in json.loads((ref/'inputs.json').read_text()).items():
    if p.endswith('native.swift'):assert sha(ref/'native.swift')==h
names=['camera.bin','balls.bin','W30-base.surface','B3-base.surface']
for name in names:
    assert sha(ref/name)==sha(old/name)
    shutil.copyfile(ref/name,ev/name)
paths=[scene/(s+'.swift') for s in ['AngleTrainingScene','MobileTableRendering','MobileReferenceLighting']]
setup,mobile,reference=[p.read_text() for p in paths]
assert setup.index('        setupLighting()')<setup.index('MobileTableRendering.applyLighting(to: self)')<setup.index('MobileReferenceLighting.apply(to: self)')
plain=part(setup,'        let ambient = SCNNode()','\n    }\n\n    /// Studio key')
convert=part(mobile,'        scene.rootNode.enumerateChildNodes','        // Reuse the less contrasty')
zero=part(reference,'        scene.rootNode.enumerateChildNodes { node,_ in\n            if node.light != nil { node.light?.intensity=0 }','        // UIImage decodes')
lights=(plain+'\n'+convert+zero).replace('UIColor','NSColor').replace('scene.surfaceY','CGFloat(0.8)')
lights=lights.replace('SCNVector3(-Float.pi / 3, Float.pi / 4, 0)','SCNVector3(-CGFloat(Float.pi) / 3, CGFloat(Float.pi) / 4, 0)').replace('SCNVector3(-Float.pi / 4, -Float.pi / 3, 0)','SCNVector3(-CGFloat(Float.pi) / 4, -CGFloat(Float.pi) / 3, 0)')
src=(ref/'native.swift').read_text()
main=src[:src.index('func verifyBounds()')]
main=once(main,'let rigURL=', 'let rootNode=scene.rootNode\n'+lights+'\nlet rigURL=')
main=once(main,'renderer.render(atTime:1','command.label=frameLabel\n        renderer.render(atTime:1')
main=once(main,'final class Target {','var frameLabel="init"\nfinal class Target {')
main+=(here/'sample.swift').read_text()+src[src.index('final class AngleTrainingScene'):]
(ev/'native.swift').write_text(main)
files=paths+[here/'run.py',here/'PLAN.md',here/'sample.swift',ev/'native.swift']+[ev/n for n in names]
(ev/'inputs.json').write_text(json.dumps({str(p):sha(p) for p in files},indent=2))
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'native.swift','-o',work/'scene'],stderr=log,check=True)
def execute(mode):
    env=os.environ.copy()
    if mode=='trace':env['MTL_CAPTURE_ENABLED']='1'
    else:env.pop('MTL_CAPTURE_ENABLED',None)
    subprocess.run([work/'scene',pkg,ev,'2360','180',mode,work],env=env,check=True)
execute('trace')
subprocess.run(['/usr/bin/zip','-0','-q','-y','-r',str(ev/'trace.zip'),'routes.gputrace'],cwd=work,check=True)
execute('compare')
