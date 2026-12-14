"""New negative control: move an opaque, slanted foreground object off the central strip."""
from pathlib import Path
import os,sys,shutil,json,subprocess as sp
import numpy as np
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parents[1]/'radiance'))
from sources import sealed,once,digest
ev,work=[Path(os.environ['QIUJI_TEST_'+k]) for k in ('EVIDENCE','WORK')]
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
assert digest((pkg/'assets/table.usdz').read_bytes())==json.loads((here.parents[1]/'lamps/materials.json').read_text())['model']
job='cabc3cfbce16457c8350ab8945f12f4e'
for name in ('slots','camera','balls','fold','plane','response','joint14','rack','pose'):
    (ev/(name+'.bin')).write_bytes(sealed(name+'.bin',job))
for tag in ('W','join','tail','finish'):
    name='W30-'+tag+'.surface'
    (ev/name).write_bytes(sealed(name,job))
s=sealed('main.swift',job).decode()
s=s[:s.index('    program(false)')]+'''    let plane=SCNPlane(width:0.13,height:0.007)
    let bar=SCNNode(geometry:plane)
    let solid=SCNMaterial()
    solid.lightingModel = .constant;solid.diffuse.contents=NSColor.red
    solid.isDoubleSided=true;solid.writesToDepthBuffer=true;solid.readsFromDepthBuffer=true
    plane.materials=[solid]
    bar.position=SCNVector3(0,0,-0.4);bar.eulerAngles.z=0.31
    bar.isHidden=true
    f.scene.eye.addChildNode(bar)
    func cover(_ show:Bool){
        SCNTransaction.begin();SCNTransaction.disableActions=true;bar.isHidden = !show
        SCNTransaction.commit();SCNTransaction.flush()
    }
    program(false)
    try draw("open",-1)
    cover(true)
    try draw("closed",-1)
    program(true)
    try draw("closedControl",0)
    try draw("blockedBuild",1)
    cover(false)
    try draw("revealed",2)
    try draw("mark",3)
    try draw("cancel",0)
    program(false)
    try draw("openAgain",-1)
'''+s[s.index('\n}\n\ndo {try experiment()'):]
(ev/'main.swift').write_text(s)
shutil.copyfile(here/'reveal.py',ev/'reveal.py')
with (ev/'build.log').open('w') as log:
    sp.run(['xcrun','swiftc','-suppress-warnings','-module-cache-path',work/'cache',ev/'main.swift','-o',work/'main'],stderr=log,check=True)
with (ev/'experiment.log').open('w') as log:
    sp.run([work/'main',pkg,ev,'1640','90','check',work,'W30'],stdout=log,stderr=sp.STDOUT,env=dict(os.environ,MTL_DEBUG_LAYER='1'),timeout=105,check=True)
def pixels(tag):return np.memmap(work/(tag+'.raw'),dtype='<u2',mode='r',shape=(2360,1640,4))
def diff(a,b):return np.any(pixels(a)!=pixels(b),2)
mask=diff('open','closed')
hit=diff('mark','open')
delta=diff('revealed','open')
alpha=pixels('blockedBuild')[:,:,3].view('<f2')
rejected=(alpha!=np.float16(.625))
result=dict(covered=int(mask.sum()),marked=int(hit.sum()),revealedMarked=int((mask&hit).sum()),
  mixed=int((mask&(alpha>.625)&(alpha<1)).sum()),mixedMarked=int((mask&(alpha>.625)&(alpha<1)&hit).sum()),
  markedOutside=int((hit&rejected).sum()),readChanged=int(delta.sum()),inReveal=int((delta&mask).sum()),
  closedControl=int(diff('closedControl','closed').sum()),restore=int(diff('openAgain','open').sum()),
  cancel=int(diff('cancel','open').sum()))
for name,a in [('changed',mask),('marked',hit),('mixed',(alpha>.625)&(alpha<1)&mask)]:
    (ev/(name+'.bits')).write_bytes(np.packbits(a).tobytes())
(ev/'counts.json').write_text(json.dumps(result,indent=2))
print(result)
