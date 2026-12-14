"""Use the archived offscreen scene with the production model and alignment footer."""
import hashlib,json,subprocess,os,shutil
from pathlib import Path
assert __debug__
here=Path(__file__).resolve().parent
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
old=Path('output/local-test-runs/1c66dc067b89492390a8c0917141ac54/evidence')
package=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
assert sha(old/'sha.json')=='4657f12892bc2b9fde57bec54d7118a6ac534cf20a68cd4461e03a81c06706bf'
for p,h in json.loads((old/'sha.json').read_text()).items(): assert sha(p)==h
asset=Path('CuePhys/Resources/ModelTrial20261010_TaiQiuZhuo.usdz')
assert sha(asset)==sha(package/'assets/table.usdz')
assert sha(asset) in Path('CuePhys/Core/Scene/ModelAssetTrial.swift').read_text()
for f in ['camera.bin','balls.bin','W30-base.surface']:shutil.copyfile(old/f,ev/f)
b3=(old/'B3-base.surface').read_text()
lights=b3[b3.index('float3 v62EmitterCenter'):b3.index('// Research-only mask predicate')]
lighting=Path('CuePhys/Core/Scene/MobileReferenceLighting.swift')
body=lighting.read_text().split('static let matteWoodShader =')[1].split('"""')[1]
(ev/'wood.surface').write_text('#pragma declaration\n'+lights+body)
src=(old/'native.swift').read_text()
main=src[:src.index('var reports = [[String:Any]]()')].replace('root.appendingPathComponent("assets/table.usdz"),options:nil','root.appendingPathComponent("assets/table.usdz"),options:[.checkConsistency:true]')
assert '.checkConsistency:true' in main
main+=(here/'mesh.swift').read_text()+(here/'screen.swift').read_text()+src[src.index('final class AngleTrainingScene'):]
(ev/'native.swift').write_text(main)
files=[asset,lighting,here/'PLAN.md',here/'run.py',here/'mesh.swift',here/'screen.swift',ev/'native.swift',ev/'wood.surface']
(ev/'inputs.json').write_text(json.dumps({str(p):sha(p) for p in files},indent=2))
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'native.swift','-o',work/'scene'],stderr=log,check=True)
subprocess.run([work/'scene',package,ev,'2360','180'],check=True)
