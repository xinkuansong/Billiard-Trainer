"""Fresh native renderer per case. Isolate just the one real material before the first draw."""
from pathlib import Path
import os,shutil,hashlib,json,subprocess,numpy as np
here=Path(__file__).resolve().parent
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
prior=Path('output/local-test-runs/5b65ed22ee3f42ff874eb07614fe576a')
def sha(b):return hashlib.sha256(b).hexdigest()
def load(name):
    b=(prior/'evidence'/name).read_bytes()
    assert sha(b)==json.loads((prior/'run.json').read_text())['evidence_sha256'][name]
    return b
assert sha((pkg/'assets/table.usdz').read_bytes())==json.loads((here.parent/'lamps/materials.json').read_bytes())['model']
for f in ('camera.bin','balls.bin','plane.bin','response.bin','fold.bin','W30-W.surface'):
    (ev/f).write_bytes(load(f))
for f in ['D.py','D.swift','PLAN.md']:shutil.copyfile(here/f,ev/f)
s=load('main.swift').decode()
sub=s[s.index('    var count=0\n    s.table.enumerateHierarchy'):s.index('    axisIndex.enabled=false\n    install(s,f.sources[0])')].replace('s.table.enumerateHierarchy','table.enumerateHierarchy').replace('n.geometry=sub;','n.geometry=sub;n.categoryBitMask=4096;')
s=s[:s.index('func experiment() throws')]+(here/'D.swift').read_text()+'\n'+s[s.index('do {try experiment()}'):]
s=s.replace('let package = URL','let lightCase=ProcessInfo.processInfo.environment["LIGHT_CASE"]!\nlet package = URL',1)
s=s.replace('for p in panels {',sub+'''
if lightCase=="black" {scene.lightingEnvironment.intensity=0}
for p in panels {
 if ["none","black"].contains(lightCase){continue}
''')
s=s.replace('let node=SCNNode();node.light=light;', '''light.categoryBitMask=lightCase.hasSuffix("Out") ? 1:4096
 if lightCase.hasPrefix("point"){light.type = .omni;light.intensity=750}
 let node=SCNNode();node.light=light;''')
s=s.replace('lights.count==2 && lights.allSatisfy{$0.type == .area && !$0.castsShadow && $0.intensity>0}', '''lights.count==(["none","black"].contains(lightCase) ? 0:2) && lights.allSatisfy{$0.type == (lightCase.hasPrefix("point") ? .omni:.area) && $0.categoryBitMask==(lightCase.hasSuffix("Out") ? 1:4096) && $0.intensity>0}''')
assert s.count('n.categoryBitMask=4096')==1 and s.count('point")')==2
(ev/'main.swift').write_text(s)
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'native'],stderr=log,check=True)
out={}
with (ev/'validate.log').open('w') as log:
    for kind,lights in [('pbr',['area','areaOut','none','point','pointOut']),('w30',['area','areaOut','none','black']),('emission',['area','none','black'])]:
        for arm in lights:
            subprocess.run([work/'native',pkg,ev,'2360','120','validate',work],env=dict(os.environ,MTL_DEBUG_LAYER='1',LIGHT_CASE=arm,MATERIAL=kind),check=True,stderr=log)
def read(k,pose):
    b=(work/(k+'-'+pose+'.rgba')).read_bytes()
    out.setdefault('sha',{})[k+'-'+pose]=sha(b)
    a=np.frombuffer(b,'<f2').reshape(-1,4)[:,:3].astype('f4')
    assert np.isfinite(a).all() and a.max()>0
    return a
for pose in ('base','low'):
    out[pose]={}
    for x,y in [('pbr-area','pbr-none'),('pbr-areaOut','pbr-none'),('pbr-area','pbr-areaOut'),('pbr-point','pbr-none'),('pbr-pointOut','pbr-none'),('pbr-point','pbr-pointOut'),('w30-area','w30-areaOut'),('w30-area','w30-none'),('w30-none','w30-black'),('w30-black','emission-black'),('emission-none','emission-black'),('emission-area','emission-none')]:
        diff=abs(read(x,pose)-read(y,pose)).max(1)
        out[pose][x+'/'+y]=[int((diff>0).sum()),float(diff.max()),float(np.percentile(diff,99))]
        print(pose,x,y,out[pose][x+'/'+y][:2])
log=(ev/'validate.log').read_text().lower()
assert log.count('validation enabled')==12 and 'error:' not in log
(ev/'result.json').write_text(json.dumps(out,indent=2)+'\n')
