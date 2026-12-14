"""Build the two analytic responses and patch the frozen two-panel motion fixture only."""
import os, json, subprocess, shutil, hashlib, sys
from pathlib import Path

if not __debug__:
    raise RuntimeError("assertions required")
here = Path(__file__).resolve().parent
ev = Path(os.environ['QIUJI_TEST_EVIDENCE'])
work = Path(os.environ['QIUJI_TEST_WORK'])
old = Path('output/local-test-runs/ebffee573e61491fa5bcc3a20ba81b78/evidence')
expected = json.loads((old.parent/'run.json').read_bytes())['evidence_sha256']
pkg = Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()
def change(s,a,b):
    assert s.count(a)==1,a
    return s.replace(a,b)
def read(f):
    assert sha(old/f)==expected[f], f
    return (old/f).read_text()
for f in ['camera.bin','balls.bin','W30-base.surface','B3-base.surface']:
    assert sha(old/f)==expected[f]
    shutil.copyfile(old/f,ev/f)
assert sha(pkg/'assets/table.usdz')==json.loads((here.parent/'lamps/materials.json').read_bytes())['model']
gen = (here.parent/'architecture/lookup_audit.py').read_text()
gen = gen[:gen.index('def predict(')]
gen = change(gen,'here = Path(__file__).resolve().parent',f'here = Path({str(here.parent/"architecture")!r})')
gen = change(gen,'def build():','def build(nx,nz):')
gen = gen[:gen.index('    for center,lx,dz in')] + '''
    xs = [2.5399999618530273*((2*i+1)/nx-1) for i in range(nx)]
    zs = [.6349999904632568*((2*i+1)/nz-1) for i in range(nz)]
    for center,lx,dz in itertools.product([-.6349999904632568,.6349999904632568],xs,zs):
''' + gen[gen.index('        a,c = lx-x,'):]
gen = change(gen,'*6.45159980621338/4','*6.45159980621338/(nx*nz)')
gen += '''
far = build(2,2)
assert hashlib.sha256(far.tobytes()).hexdigest()==json.loads((here/"lookup_audit.json").read_bytes())["sha"]
near = build(8,4)
def pack(grid):
    assert np.isfinite(grid).all()
    return grid.transpose(3,1,2,0,4).reshape(289,1056,4)
atlas = np.concatenate([pack(far),pack(near)])
assert atlas.shape==(578,1056,4)
for i,tab in enumerate([far,near]):
    assert np.array_equal(atlas[289*i:289*(i+1)].reshape(17,17,32,33,4).transpose(3,1,2,0,4),tab)
atlas.tofile(Path(__file__).with_name("response.bin"))
'''
(ev/'generate.py').write_text(gen)
subprocess.run([sys.executable,'-B',ev/'generate.py'],check=True)
print('table',sha(ev/'response.bin'),flush=True)
lookup=(here/'lookup.metal').read_text()
guard="""abs(p.y-0.8)<0.0005 && abs(p.x)<=1.27 && abs(p.z)<=0.635 &&
 n.y>=0.97 && v.y>0.04 && v.y<0.99999 && _surface.roughness>=0.72 && _surface.roughness<=0.88"""
for route in ['W30','B3']:
    src=read(route+'-base.surface')
    if route=='W30':
        start=src.index('for(int panel=0;panel<2;++panel) {\n // 64 samples')
        end=src.index('E=v62PanelDiffuse(p,n)*',start)
        domain='!diagnosticGlobalQuality'
    else:
        start=src.index('ClothIntegral result=clothReferenceIntegral(')
        end=src.index('}// S: fixed-light field',start)
        domain='all(nearLampMasks==uint2(0u))'
    for variant,body in [('lut',lookup),('mark','E=float3(1.0);unoccludedE=float3(1.0);S=shadowPossible?float3(0,0,2):float3(2,0,0);')]:
        converted = src[:start]+f'if({domain} && {guard}){{\n'+body+'\n}else{\n'+src[start:end]+'\n}\n'+src[end:]
        if variant=='lut':
            converted=change(converted,'texture2d<float> bakedRailAO;', 'texture2d<float> clothResponse;\ntexture2d<float> bakedRailAO;')
        (ev/f'{route}-{variant}.surface').write_text(converted)
main=read('main.swift')
main=change(main,'fmt == .rgba16Unorm ? 8', '(fmt == .rgba16Unorm || fmt == .rgba16Float) ? 8')
main=change(main,'let maps:[String:MTLTexture] = try [','''let maps:[String:MTLTexture] = try [
    "clothResponse":load(output.appendingPathComponent("response.bin"),.rgba16Float,1056,578,1),''')
main=change(main,'["base","scalar"]','["base","lut","mark"]')
main=change(main,'where sources[0].contains(key)','where sources[1].contains(key)')
main=change(main,'mx<=2 && d.count/3<width*height/100','mx<=3 && d.count/3<width*height/20')
main=change(main,'    var visibility=0','''    install(f.scene,f.sources[2])
    show(f,balls,seq[0])
    _=try target.batch(4)
    let painted=try target.read()
    let signal=residual(reference[0],painted)
    var near=0, far=0
    for i in stride(from:0,to:signal.count,by:3) {
        let color=signal[i+2]
        if (color&255) > ((color>>16)&255) {near+=1} else {far+=1}
    }
    try need(near+far>0,"inactive lookup")
    try f.set(false,0)
    var visibility=0''')
main=change(main,'"ballPixels":visibility','"ballPixels":visibility,"markedNear":near,"markedFar":far')
(ev/'main.swift').write_text(main)
for p in [Path(__file__),here/'lookup.metal',here/'PLAN.md']:
    shutil.copyfile(p,ev/p.name)
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'scene'],stderr=log,check=True)
env=os.environ.copy()
env.pop("MTL_CAPTURE_ENABLED",None)
subprocess.run([work/'scene',pkg,ev,'2360','360','motion',work],env=env,check=True)
