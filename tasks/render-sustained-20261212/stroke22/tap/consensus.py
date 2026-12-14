"""Exact half-bit unanimity via two independent atomic minima and an absorbing reject marker."""
from pathlib import Path
import os,sys,shutil,json,subprocess as sp
import numpy as np
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parents[1]/'radiance'))
from sources import sealed,digest,once
ev,work=[Path(os.environ['QIUJI_TEST_'+k]) for k in ('EVIDENCE','WORK')]
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
assert digest((pkg/'assets/table.usdz').read_bytes())==json.loads((here.parents[1]/'lamps/materials.json').read_text())['model']
job='92c897b687964a99a7abe0aed5617340'
def old(name):return sealed(name,job).decode()
s=old('main.swift')
s=s[:s.index('    let td=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba16Float,width:1640')]+'''    let td=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.r32Uint,width:3280,height:1088,mipmapped:false)
    td.usage=[.shaderAtomic,.shaderWrite,.shaderRead];td.storageMode = .shared
    let claim=try unwrap(device.makeTexture(descriptor:td),"flags")
    let extent=MTLRegionMake2D(0,0,3280,1088)
    var claims=[UInt32](repeating:UInt32.max,count:3280*1088)
    claims.withUnsafeBytes{claim.replace(region:extent,mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:13120)}
'''+s[s.index('    func flags(_ name:'):]
s=once(s,'bytesPerRow:412','bytesPerRow:13120')
s=once(s,'            mat.setValue(SCNMaterialProperty(contents:light),forKey:"tapLight")','')
s=once(s,'"table":light.allocatedSize','"table":0')
s=once(s,'    try draw("overlap",1)','    try draw("overlap",4)')
s=once(s,'    program(true)','''    mat.minimumLanguageVersion=NSNumber(value:MTLLanguageVersion.version3_1.rawValue)
    SCNTransaction.flush()
    try draw("language",-1)
    program(true)''')
s=once(s,'    program(false)\n    try draw("restore",-1)','''    program(false)
    try draw("restore",-1)''')
(ev/'main.swift').write_text(s)
joined=once(old('W30-join.surface'),'texture2d<float,access::read_write> tapLight;','')
joined=once(joined,'if(tapControl.x>1.5f) {','if(tapControl.x>1.5f && tapControl.x<3.5f) {')
joined=joined[:joined.index('    uint2 word=')]+'''    uint2 cell=addr*uint2(2,1);
    uint blue=tapState.read(cell+uint2(1,0)).x;
    if((blue>>16)==0x4000u) {
        uint rg=tapState.read(cell).x;
        half2 both=as_type<half2>(rg);
        snapshot=float4(float2(both),float(as_type<half>(ushort(blue))),.625f);
    }
'''+joined[joined.index('\n}',joined.index('    uint2 word=')):]
finish=old('W30-finish.surface')
finish=once(finish,'tapControl.x>1.5f && _surface','tapControl.x>1.5f && tapControl.x<3.5f && _surface')
finish=once(finish,'if(tapControl.x>.5f && tapControl.x<1.5f)','if((tapControl.x>.5f && tapControl.x<1.5f) || tapControl.x>3.5f)')
finish=finish[:finish.index('    uint2 word=')]+'''    uint2 cell=addr*uint2(2,1);
    uint2 bcell=cell+uint2(1,0);
    half3 h=half3(_output.color.rgb);
    if(all(isfinite(h))){
        uint rg=as_type<uint>(h.xy);
        if(tapControl.x>3.5f)rg^=1u; // mismatch injection in a separate stress frame only
        uint blue=0x40000000u|uint(as_type<ushort>(h.z));
        uint oldRG=tapState.atomic_fetch_min(cell,uint4(rg)).x;
        uint oldB=tapState.atomic_fetch_min(bcell,uint4(blue)).x;
        if((oldRG!=0xffffffffu && oldRG!=rg) || (oldB!=0xffffffffu && oldB!=blue))
            tapState.atomic_fetch_min(bcell,uint4(0u));
    }else{tapState.atomic_fetch_min(bcell,uint4(0u));}
}
}
'''
for k,v in [('join',joined),('finish',finish),('W',old('W30-W.surface')),('tail',old('W30-tail.surface'))]:
    (ev/('W30-'+k+'.surface')).write_text(v)
for name in ('slots','camera','balls','fold','plane','response','joint14','rack','pose'):
    (ev/(name+'.bin')).write_bytes(sealed(name+'.bin',job))
shutil.copyfile(here/'consensus.py',ev/'consensus.py')
with (ev/'build.log').open('w') as log:
    sp.run(['xcrun','swiftc','-suppress-warnings','-module-cache-path',work/'cache',ev/'main.swift','-o',work/'main'],stderr=log,check=True)
with (ev/'experiment.log').open('w') as out:
    p=sp.run([work/'main',pkg,ev,'1640','90','check',work,'W30'],stdout=out,stderr=sp.STDOUT,env=dict(os.environ,MTL_DEBUG_LAYER='1'),timeout=105)
print((ev/'experiment.log').read_text()[-1100:])
p.check_returncode()
def pixels(tag):return np.memmap(work/(tag+'.raw'),dtype='<u2',mode='r',shape=(2360,1640,4))
def status(name):
    b=np.fromfile(ev/(name+'.mask'),dtype='<u4').reshape(1088,1640,2)[:,:,1]
    ok=(b>>16)==0x4000
    assert np.all(ok|(b==0)|(b==0xffffffff))
    return ok,b==0
ok,conflict=status('filled')
reject,poison=status('poisoned')
result=dict(valid=int(ok.sum()),conflict=int(conflict.sum()),rejectRemaining=int(reject.sum()),poison=int(poison.sum()),
            noWrite=digest((ev/'filled.mask').read_bytes())==digest((ev/'read.mask').read_bytes()),diff={})
for k,o in [('same','original'),('language','original'),('normal','original'),('seed','original'),
            ('first','original'),('first','seed'),('mark','seed'),('disable','normal'),('reject','normal'),('restore','original')]:
    a,b=pixels(k),pixels(o)
    yy,xx=np.nonzero((a!=b).any(2))
    ix=(yy>=832)&(yy<1920)
    inside=ok[yy[ix]-832,xx[ix]]
    delta=abs(a[yy,xx].view('<f2').astype('f')-b[yy,xx].view('<f2'))
    result['diff'][k+'-'+o]=dict(changed=len(xx),inside=int(inside.sum()),alpha=int(np.count_nonzero(delta[:,3])),
        hole=int(((xx>=800)&(xx<840)&(yy>=1160)&(yy<1200)).sum()),peak=float(delta.max(initial=0)),
        over255=int((delta.max(1)>1/255).sum()))
(ev/'counts.json').write_text(json.dumps(result,indent=2))
print(result)
