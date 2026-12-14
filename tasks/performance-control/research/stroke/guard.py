"""Material output subviewport, no scaling, native full-resolution consumer."""
from probe import here, archive, read, digest, build, check, wait, once
import os, subprocess, shutil
from pathlib import Path

job=Path('output/local-test-runs/af8da5162d8f4cd5a115c3e91f553edc')
manifest=read(job/'run.json')
def sealed(rel):
    p=job/'evidence'/rel
    assert digest(p)==manifest['evidence_sha256'][rel]
    return p
ev,work=(Path(os.environ['QIUJI_TEST_'+k]) for k in ['EVIDENCE','WORK'])
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
assert digest(pkg/'assets/table.usdz')==read(archive.parent/'lamps/materials.json')['model']
for f in ('crop.py','CROP.md','guard.py','GUARD.md','probe.py'):
    shutil.copyfile(here/f,ev/f)
s=sealed('main.swift').read_text()
s=once(s,'init(_ route:String) throws {','init(_ route:String, crop:Bool = false) throws {')
s=once(s,'target=try Target(s.renderer,width,height)','target=try Target(s.renderer,width,crop ? 1216 : height,transient:crop)')
s=once(s,'let producer = try Fixture("W30")','let producer = try Fixture("W30",crop:true)')
s=once(s,'CGRect(x:0,y:0,width:w,height:h),commandBuffer:command',
       'CGRect(x:0,y:h == 1216 ? -768:0,width:w,height:2360),commandBuffer:command')
s=once(s,'["sheetBytes":sheet.allocatedSize,','["producer":producer.target.bytes,"sheetBytes":sheet.allocatedSize,')
(ev/'main.swift').write_text(s)
build(ev,work)
for key in ['base-check','holdout-check','third-check','base-time']:
    stage=key.split('-')[1]
    if stage=='time':
        wait(ev,'crop')
    out=ev/key
    out.mkdir()
    for f in sealed(key+'/hashes.json').parent.iterdir():
        if f.suffix in ('.surface','.bin'):
            sealed(key+'/'+f.name)
            if f.name in ('W30-C.surface','W30-M.surface'):
                shader=once(f.read_text(),'float2(heldLight.get_width(),heldLight.get_height());',
                       'float2(1640.f,2360.f) - float2(0.f,768.f);')
                shader=once(shader,'float4 cachedHold=heldLight.read(uint2(uvHold));',
                    '''bool insideHold=all(uvHold>=float2(2.f,64.f)) && all(uvHold<float2(1638.f,1152.f));
float4 cachedHold=float4(0.f);
if(insideHold){cachedHold=heldLight.read(uint2(uvHold));}''')
                (out/f.name).write_text(shader)
            else:
                shutil.copyfile(f,out/f.name)
    with (out/'run.log').open('w') as log:
        subprocess.run([work/'main',pkg,out,'1640','180',stage,work,'W30'],check=True,timeout=225,
                       env=dict(os.environ,MTL_DEBUG_LAYER=str(int(stage=='check'))),stdout=log,stderr=log)
    print(key,read(out/'setup.json')['producer'],flush=True)
    exact=check(out,work)
    previous=read(sealed(key+'/compare.json'))
    ratio=read(out/'compare.json')['M']['changed']/previous['M']['changed']
    print('same W as previous',read(out/'hashes.json')['W']==read(sealed(key+'/hashes.json'))['W'],
          'retained marker fraction',ratio,flush=True)
    if not exact or ratio<.8 or read(out/'setup.json')['sheetBytes']>16*1024**2:
        print('Rejected before further tests. No speed claim.',flush=True)
        break
