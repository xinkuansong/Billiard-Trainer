from pathlib import Path
import sys,os,shutil,json,subprocess
import numpy as np
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'deficit'))
from setup16 import digest,sealed,build,wait,once
base='73c2cde6faca4563b9e75304fb88cb70'
def shader(route):
    get=lambda k:sealed(route+'-'+k+'.surface',base).decode()
    w,d,p=map(get,['W','D','pre'])
    choice=w[w.index('bool shadowPossible=false;'):w.index('bool diagnosticConeEligible=')]
    import re
    choice=re.sub(r'contactBall(\d+)',r'contactUniforms.contactBalls[\1]',choice)
    p=once(p,'// The two lights',choice+'\nif(!shadowPossible){\n// The two lights')
    p=once(p,'float far17=S.x;','}else{')
    p=once(p,'_surface.emission.rgb=float3('+('v62' if route=='W30' else 'temporal'), '}\n_surface.emission.rgb=float3('+('v62' if route=='W30' else 'temporal'))
    p=once(p,'-5.f,far17,S.x);','-5.f,shadowPossible ? -S.x:S.x,0.f);')
    d=once(d,'cached17.w==.625f && cached17.x> -4.9f && cached17.y>0 && cached17.z>0','cached17.x> -4.9f && (shadowPossible ? cached17.y<0.f:cached17.y>0.f)')
    d=once(d,'(shadowPossible?cached17.z:cached17.y)','abs(cached17.y)')
    d=once(d,'float4 cached17=base17.read(uint2(pos17));',"""float4 cached17=0;
if(clip17.w>0.f && all(isfinite(pos17)) && all(pos17>=0.f) && all(pos17<float2(base17.get_width(),base17.get_height()))) {
    cached17=base17.read(uint2(pos17));
}""")
    return dict(W=w,D=d,pre=p)
def source():
    s=sealed('main.swift',base).decode()
    s=once(s,'func experiment() throws {',(here/'sheet.swift').read_text()+'\nfunc experiment() throws {')
    s=once(s,'var base17:Target?', 'var base17:Sheet18?')
    s=once(s,'for f in [producer,scenes["W"]!,scenes["D"]!] {f.scene.eye','for f in [producer.scene,scenes["W"]!.scene,scenes["D"]!.scene] {f.eye')
    s=once(s,'let producer=try Fixture(route)','let producer=try Sheet18(route)')
    s=once(s,'producer.target.color','producer.color')
    s=once(s,'producer.target:nil','producer:nil')
    s=once(s,'q.colorAttachments[0].texture=b.msaa; q.colorAttachments[0].resolveTexture=b.color','q.colorAttachments[0].texture=b.color')
    s=once(s,'q.colorAttachments[0].storeAction = .multisampleResolve','q.colorAttachments[0].storeAction = .store')
    s=once(s,'upload(producer.scene,Array(repeating:V.zero,count:16),false)','')
    s=once(s,'        try place(f,i)','''        try place(f,i)
        if tag=="D" && rebuild {upload(producer.scene,Array(states[i*16..<(i+1)*16]),false)}''')
    start=s.index('    let samples=[0,10,20,30,45,59]')
    stop=s.index('    for round in 0..<8 {',start)
    check=sealed('check.swift','c5b187be38c94f79aa94017468beb1c6').decode()
    check=check[:check.index('    for k in 0...1 {')]
    s=s[:start]+'    if check17 {\n'+check+(here/'verify.swift').read_text()+'\n'+s[stop:]
    return s
def launch(src,shaders,files,opts):
    ev=Path(os.environ['QIUJI_TEST_EVIDENCE']);work=Path(os.environ['QIUJI_TEST_WORK'])
    for f in files+['stage.py','verify.swift','sheet.swift','PLAN.md']:shutil.copyfile(here/f,ev/f)
    pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
    assert digest((pkg/'assets/table.usdz').read_bytes())==json.loads((here.parent/'lamps/materials.json').read_bytes())['model']
    for f in ['camera.bin','balls.bin','fold.bin','plane.bin','response.bin','joint14.bin','slots.bin','poses.bin']:(ev/f).write_bytes(sealed(f,base))
    (ev/'main.swift').write_text(src)
    build(ev,work)
    for route in opts or ['W30','B3']:
        for tag,s in shaders(route).items():(ev/(route+'-'+tag+'.surface')).write_text(s)
        for mode in ['check','time']:
            if mode=='time':wait(ev,route)
            log=ev/(route+mode+'.log')
            with log.open('w') as f:
                subprocess.run([work/'main',pkg,ev,'2360','210',mode,work,route],stdout=f,stderr=f,check=True,env=dict(os.environ,MTL_DEBUG_LAYER=str(int(mode=='check'))))
            if mode=='check':
                assert 'Validation Enabled' in log.read_text() and 'error:' not in log.read_text().lower()
                v=json.loads((ev/(route+'-remaining.json')).read_bytes())
                print(route,[(k,max(r['maxCode'] for r in v['rows'] if r['mode']==k),sum(r['gt1'] for r in v['rows'] if r['mode']==k)) for k in ['correct','stale']],flush=True)
                assert v['hashes']['restored']==v['hashes']['0']
                assert not any(r['maxCode']>1 for r in v['rows'] if r['mode']=='correct')
            print(route,mode,flush=True)
if __name__=='__main__':launch(source(),shader,[],sys.argv[1:])
