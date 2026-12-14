"""Use the previous standalone USDZ fixture with both complete surface programs."""
import hashlib, json, os, subprocess, sys
from pathlib import Path

here = Path(__file__).resolve().parent
work = Path(os.environ['QIUJI_TEST_WORK'])
out = Path(os.environ['QIUJI_TEST_EVIDENCE'])
field = Path(sys.argv[1])
manifest = json.loads((field/'manifest.json').read_text())
package = Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
template = Path('output/render-activity-20261113/c1-static-field-compact/scene.swift')
assets = {}


def read(path, expected=None):
    data = path.read_bytes()
    sha = hashlib.sha256(data).hexdigest()
    if expected and sha!=expected:
        raise ValueError(path)
    assets[str(path)]=sha
    return data


old = read(template,'289e47f9dc2eae03e0beb63b3e57975e4dc894ae99ea5d1a77d9958691ffb6c8').decode()
for part in ['manifest.json','assets/table.usdz','assets/rail-ao.png','reference-environment.hdr','rig.json']:
    read(package/part)
for name in ('W29','B3'):
    path,sha = manifest['sources'][name]
    (work/(name+'.surface')).write_bytes(read(Path(path),sha))
    read(field/(name+'.surface'),manifest['patched'][name])
read(field/'field.bin',manifest['packed'])
res = Path('CuePhys/Resources')
read(res/'StaticClothIrradiance-v1.bin',manifest['asset'])
read(res/'ClothSpecularLTC-v1.bin')
read(res/'MobileRailDirectVisibility-v1.bin')
prefix = old[:old.index('let shaderRoot=')]+old[old.index('let headroom='):old.index('let prepareStart=')]
prefix = prefix.replace('for c in 0..<3 {let d=', 'for c in 0..<4 {let d=')
assert 'for c in 0..<4 {let d=' in prefix
main = prefix+read(here/'scene.swift').decode()+'\n'+old[old.index('final class AngleTrainingScene'):]
(out/'native.swift').write_text(main)
(out/'input.json').write_text(json.dumps(assets,indent=2))
with (out/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',out/'native.swift','-o',work/'native'],stderr=log,check=True)
subprocess.run([work/'native',package,out,'1400','160',work,field],check=True)
