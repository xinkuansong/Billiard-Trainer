"""Run only the new power-chain variant in the unchanged isolated SceneKit host."""
import hashlib, json, os, shutil, difflib, subprocess
from pathlib import Path
if not __debug__:
    raise RuntimeError('Requires assertions')
here=Path(__file__).resolve().parent
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
old=Path('output/local-test-runs/1c66dc067b89492390a8c0917141ac54/evidence')
def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()
index=old/'sha.json'
assert sha(index)=='4657f12892bc2b9fde57bec54d7118a6ac534cf20a68cd4461e03a81c06706bf'
manifest=json.loads(index.read_text())
for path,digest in manifest.items():
    assert sha(Path(path))==digest,path
def once(text,old,new):
    assert text.count(old)==1
    return text.replace(old,new)
for file in ['camera.bin','balls.bin']:
    shutil.copyfile(old/file,ev/file)
for route in ['W30','B3']:
    src=old/(route+'-base.surface')
    assert str(src.resolve()) in manifest or str(src) in manifest
    base=src.read_text()
    original='float F=0.012+0.988*pow(1.0-vh,5.0);'
    chain='float fOne=1.0-vh; float fTwo=fOne*fOne; float fFour=fTwo*fTwo; float F=0.012+0.988*(fFour*fOne);'
    def change(text):
        return once(text,original,chain) if hashlib.sha256(text.encode()).hexdigest()==sha(src) else None
    new=change(base)
    assert once(new,chain,original)==base and change(new) is None and change(base+' ') is None
    marker=once(new,'float F=0.012+0.988*(fFour*fOne);','float F=0.012+0.988*(fFour*fOne); S=float3(20,0,0);')
    for key,s in [('base',base),('fifth',new),('marker',marker)]:
        (ev/(route+'-'+key+'.surface')).write_text(s)
    (ev/(route+'.diff')).write_text(''.join(difflib.unified_diff(base.splitlines(True),new.splitlines(True),'base','fifth')))
main=(old/'native.swift').read_text()
main=once(main,'(route=="W30" ? ["noSpec","noBlock","neither"] : []) + (exact ? ["fixed"]:[])','(exact ? ["fixed"]:[])')
main=main.replace('"fixed"','"fifth"')
(ev/'native.swift').write_text(main)
sources=[index,here/'PLAN.md',here/'run.py',ev/'native.swift',ev/'camera.bin',ev/'balls.bin']+list(ev.glob('*.surface'))
(ev/'inputs.json').write_text(json.dumps({str(p):sha(p) for p in sources},indent=2))
with (ev/'build.log').open('w') as out:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'native.swift','-o',work/'scene'],stderr=out,check=True)
subprocess.run([work/'scene','output/render-lowdim-20261113/native-scene-guardcombo-package-r2',ev,'2360','180'],check=True)
