"""Same stress pose, require nine intact alpha codes and a one-pixel interior margin."""
from pathlib import Path
import os,sys,shutil,json,subprocess as sp
import numpy as np
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parents[1]/'radiance'))
from sources import sealed,once,digest
ev,work=[Path(os.environ['QIUJI_TEST_'+k]) for k in ('EVIDENCE','WORK')]
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
assert digest((pkg/'assets/table.usdz').read_bytes())==json.loads((here.parents[1]/'lamps/materials.json').read_text())['model']
job='1645d4adfffa4f569cb4a71219ff09b6'
for name in ('slots','camera','balls','fold','plane','response','joint14','rack','pose'):
    (ev/(name+'.bin')).write_bytes(sealed(name+'.bin',job))
for name in ('main.swift','W30-W.surface','W30-tail.surface','W30-finish.surface'):
    (ev/name).write_bytes(sealed(name,job))
joined=once(sealed('W30-join.surface',job).decode(),'    cachedHold=heldLight.read(uint2(uvHold)-uint2(0u,64u));','''    uint2 atHold=uint2(uvHold)-uint2(0u,64u);
    if(atHold.y>=1u && atHold.y<1087u) {
        float4 centre=heldLight.read(atHold);
        bool safeHold=centre.w==.625f;
        for(int sy=-1;sy<=1;++sy) for(int sx=-1;sx<=1;++sx) {
            if(sx!=0 || sy!=0) safeHold=safeHold && heldLight.read(uint2(int2(atHold)+int2(sx,sy))).w==.625f;
        }
        if(safeHold) cachedHold=centre;
    }''')
(ev/'W30-join.surface').write_text(joined)
shutil.copyfile(here/'guard.py',ev/'guard.py')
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
for name,expression in [('readDelta',delta),('alphaOK',~rejected)]:
    (ev/(name+'.bits')).write_bytes(np.packbits(expression).tobytes())
