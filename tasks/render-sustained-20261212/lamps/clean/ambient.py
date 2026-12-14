"""Render the previously untested two-panel-only state against archived raw pixels."""
import hashlib, json, os, shutil, subprocess
from pathlib import Path
old=Path('output/local-test-runs/746ae1a97e974ec3b6a0b8d202fd5819/evidence')
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
hashes=json.loads((old.parent/'run.json').read_bytes())['evidence_sha256']
def check(name):
    assert hashlib.sha256((old/name).read_bytes()).hexdigest()==hashes[name]
check('native.swift')
check('capture.json')
for name in ['camera.bin','balls.bin','W30-base.surface','B3-base.surface']:
    check(name)
    shutil.copyfile(old/name,ev/name)
for route in ('W30','B3'):
    for state in ('installed','detached'):
        name=route+'-'+state
        check(name+'.bgra8')
        assert hashes[name+'.bgra8']==json.loads((old/'capture.json').read_bytes())[name]
assert hashlib.sha256((pkg/'assets/table.usdz').read_bytes()).hexdigest()==json.loads((Path(__file__).parent.parent/'materials.json').read_bytes())['model']
src=(old/'native.swift').read_text()
src=src[:src.index('let rootNode=scene.rootNode')]+src[src.index('let rigURL='):]
src=src[:src.index('let mode = CommandLine.arguments[5]')]+'''
let archive=URL(fileURLWithPath:CommandLine.arguments[5],isDirectory:true)
for route in ["W30","B3"] {
    let s=try makeScene(package)
    let target=try Target(s.renderer,width,height)
    let lights=s.scene.rootNode.childNodes.compactMap{$0.light}
    try need(lights.count==2 && lights.allSatisfy{$0.type == .area && !$0.castsShadow && $0.intensity>0},"unexpected lights")
    configure(s)
    let base=try variant(route,"base")
    for m in s.mats {
        for (key,texture) in maps where base.contains(key) {
            m.setValue(SCNMaterialProperty(contents:texture),forKey:key)
        }
    }
    install(s,base)
    upload(s,ballsAt(0),false)
    _=try target.batch(4)
    let image=try target.read()
    var result:[String:Any]=["twoPanels":sha(image)]
    for state in ["installed","detached"] {
        let prior=try Data(contentsOf:archive.appendingPathComponent(route+"-"+state+".bgra8"))
        try need(prior.count==image.count,"size")
        result[state]=difference(prior,image)
    }
    try write(result,route+".json")
}
'''+src[src.index('final class AngleTrainingScene'):]
(ev/'two-panels.swift').write_text(src)
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'two-panels.swift','-o',work/'scene'],stderr=log,check=True)
subprocess.run([work/'scene',pkg,ev,'2360','180',old],check=True)
for route in ('W30','B3'):print(route,(ev/(route+'.json')).read_text())
