"""Can one preheated, read-only shader cover the first separate seed and first consumption?"""
import os,json,sys,shutil,subprocess as sp,difflib
from pathlib import Path
import numpy as np
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parents[1]/'radiance'))
from sources import sealed,digest,once
ev,work=[Path(os.environ['QIUJI_TEST_'+k]) for k in ('EVIDENCE','WORK')]
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
assert digest((pkg/'assets/table.usdz').read_bytes())==json.loads((here.parents[1]/'lamps/materials.json').read_text())['model']
job='92c897b687964a99a7abe0aed5617340'
s=sealed('main.swift','4f9c3a1898244c7ca9af1f27c8c92991').decode()
s=s[:s.index('    let producer = try Fixture')]+(here/'shared.swift.in').read_text()+s[s.index('\n}\n\ndo {try experiment()'):]
s=once(s,'MTLOrigin(x:0,y:768,z:0)','MTLOrigin(x:0,y:832,z:0)')
s=once(s,'MTLSize(width:1640,height:1216,depth:1)','MTLSize(width:1640,height:1088,depth:1)')
(ev/'main.swift').write_text(s)
for k in ('shared.swift.in','shared.py'):shutil.copyfile(here/k,ev/k)
src=sealed('W30-W.surface',job).decode()
tail=sealed('W30-tail.surface',job).decode()
w=json.loads(sealed('ResponseProbe.bin','34e5d576c81344f6bca19c33c77286c2'))['shaders']
n,c=[w[k].splitlines(keepends=True) for k in ('N','C')]
joined=src
for kind,i,j,k,l in difflib.SequenceMatcher(None,n,c,autojunk=False).get_opcodes():
    if kind=='equal':continue
    assert kind=='insert'
    mark=''.join(n[i:i+2])
    joined=once(joined,mark,''.join(c[k:l])+mark)
joined=once(joined,'heldLight.get_height()==1216u','heldLight.get_height()==1088u')
joined=once(joined,'heldLight.read(uint2(uvHold))','heldLight.read(uint2(uvHold)-uint2(0u,64u))')
assert digest(joined.encode())==json.loads((here.parent/'strip/compact70.json').read_text())['surface']
joined=once(joined,'texture2d<float> heldLight;', 'texture2d<float> heldLight;\nfloat3 holdMode;')
joined=once(joined,'if(insideHold &&','if(holdMode.x>1.5f && insideHold &&')
finish=tail+'''
if(holdMode.x>.5f && holdMode.x<1.5f){_output.color.a=.625f;}
if(holdMode.x>1.5f && _surface.emission.a==.625f){
    _output.color.rgb=holdMode.x>2.5f?float3(4.f,0.f,4.f):_surface.emission.rgb;
}
'''
for k,v in [('join',joined),('finish',finish),('W',src),('tail',tail)]:(ev/('W30-'+k+'.surface')).write_text(v)
for name in ('slots','camera','balls','fold','plane','response','joint14','rack','pose'):
    (ev/(name+'.bin')).write_bytes(sealed(name+'.bin',job))
with (ev/'build.log').open('w') as log:
    sp.run(['xcrun','swiftc','-suppress-warnings','-module-cache-path',work/'cache',ev/'main.swift','-o',work/'main'],stderr=log,check=True)
with (ev/'experiment.log').open('w') as log:
    sp.run([work/'main',pkg,ev,'1640','90','check',work,'W30'],stdout=log,stderr=sp.STDOUT,env=dict(os.environ,MTL_DEBUG_LAYER='1'),timeout=105,check=True)
def pixels(tag):return np.memmap(work/(tag+'.raw'),dtype='<u2',mode='r',shape=(2360,1640,4))
result={}
sheet=pixels('build')[832:1920,:,3]==np.float16(.625).view('u2')
result['markedAlpha']=int(sheet.sum())
for k in ('preheat','normal','read','mark','cancel','restore'):
    a,b=pixels(k),pixels('original')
    yy,xx=np.nonzero((a!=b).any(2))
    delta=abs(a[yy,xx].view('<f2').astype('f')-b[yy,xx].view('<f2'))
    inside=(yy>=832)&(yy<1920)
    n=int(sheet[yy[inside]-832,xx[inside]].sum())
    result[k]=dict(changed=len(xx),outside=len(xx)-n,alpha=int(np.count_nonzero(delta[:,3])),peak=float(delta.max(initial=0)),
        over255=int((delta.max(1)>1/255).sum()))
(ev/'counts.json').write_text(json.dumps(result,indent=2))
print(result)
print([(t['tag'],round(t['cpuEncodeMS'],3),round(t['gpuMS'],3)) for t in json.loads((ev/'shared.json').read_text())['frames']])
