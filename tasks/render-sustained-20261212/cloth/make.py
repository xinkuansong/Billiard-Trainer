from pathlib import Path
import sys,json,itertools,os,subprocess,shutil
import numpy as np
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'deficit'))
from setup16 import table,sealed,once,digest,wait,build,old
domain='abs(p.y-.8f)<.00002f && abs(p.x)<1.26f && abs(p.z)<.625f && n.y>=.94f && v.y>=0.f && a2>=.0625f'
def pack(route):
    g=sealed(route+'-G.surface',table).decode()
    start=g.index('if(!shadowPossible && n.y>=')
    stop=g.index('// v64ClothNap:',start)
    tail=g[stop:]
    b3=route=='B3'
    diffuse='temporalFieldDiffuse(p,n,temporalField0,temporalField1)' if b3 else 'v62PanelDiffuse(p,n)'
    body=g[g.index('// The two lights have identical',start):g.index('unoccludedE=float3(1.f);',start)]
    near=(here.parent/'deficit/near.metal').read_text()
    near=once(near,'// ACCUMULATE16','rawS16+=S16;').replace('RESULT_E16','rawE16').replace('RESULT_S16','rawS16')
    make=g[:g.index('float contactVisibility = 1.0;')]+g[g.index('float3 p=contactWorld;'):g.index('bool shadowPossible=false;')]
    make+='if('+domain.replace('1.26f','1.27f').replace('.625f','.635f').replace('.00002f','.00004f').replace('.94f','.93f')+') {\n'+body+'\nfloat far17=S.x;\n'+near
    make+='\n_surface.emission.rgb=float3('+diffuse+'.x-5.f,far17,S.x);\n}else{_surface.emission.rgb=float3(-20.f,0.f,0.f);}\n_surface.diffuse.rgb=0;_surface.metalness=1;_surface.multiply.rgb=1;'
    empty='all(nearLampMasks==uint2(0)) && !clothLTCCloseView' if b3 else '!diagnosticGlobalQuality'
    result=dict(W=g)
    for arm in 'FDS':
        pred='!shadowPossible' if arm=='F' else '(!shadowPossible || ('+empty+'))'
        first=once(g[:start],'texture2d<float> bakedRailAO;','texture2d<float> bakedRailAO;\ntexture2d<float> base17;')
        reuse='''float4 clip17=scn_frame.projectionTransform*float4(_surface.position.xyz,1.f);
float2 pos17=(clip17.xy/clip17.w*float2(.5f,-.5f)+.5f)*float2(base17.get_width(),base17.get_height());
float4 cached17=base17.read(uint2(pos17));
'''
        cond='if('+pred+' && '+domain+' && cached17.w==.625f && cached17.x> -4.9f && cached17.y>0 && cached17.z>0){\n'
        reuse+=('float3 clothStaticIrradiance=0;\n' if b3 and arm!='S' else '')+cond
        reuse+='S=float3(1,.985f,.96f)*(shadowPossible?cached17.z:cached17.y);\n'
        if arm=='S':
            end=g.index('// S: fixed-light field' if b3 else 'E=v62PanelDiffuse(p,n)*',start)
            reuse+='E=unoccludedE=float3(1.f);\n}else{\n'+g[start:end]+'}\n'+g[end:]
        else:
            original=g[start:stop].replace('float3 clothStaticIrradiance=','clothStaticIrradiance=')
            reuse+='E=float3(1,.985f,.96f)*(cached17.x+5.f);\n}else{\n'+original+'}\n'+tail
        result[arm]=first+reuse
    return result,make
def variants(route):return pack(route)[0]
def driver():
    s=sealed('main.swift',table).decode()
    s=once(s,'let other=route=="B3" ? "R":"U"','let other="S"')
    s=s.replace('["W","G","K",other]','["W","F","D",other]').replace('["GKX","GXK","KGX","KXG","XGK","XKG"]','["FDX","FXD","DFX","DXF","XFD","XDF"]')
    s=once(s,'    var scenes=[String:Fixture]()',(here/'init.swift').read_text()+'\n    var scenes=[String:Fixture]()')
    s=once(s,'        install(f.scene,shader)','''        if name != "W" {f.scene.mats[0].setValue(SCNMaterialProperty(contents:sheet),forKey:"base17")}
        install(f.scene,shader)''')
    s=once(s,'let eye=State("edge",0).camera','let eye=eye17')
    s=once(s,'f.scene.eye.simdTransform=simd_mul(simd_float4x4(q),eye)','f.scene.eye.simdTransform=eye')
    s=once(s,'        let q=simd_quatf(angle:(Float(i%12)-5.5)*0.033,axis:SIMD3<Float>(0,1,0))','')
    s=once(s,'    for i in 0..<24 {\n        try autoreleasepool {\n            var original=Data()', '''    let smoke=CommandLine.arguments[5]=="check"
    for i in (smoke ? [0,11,12,23]:Array(0..<24)) {
        try autoreleasepool {
            var original=Data()''')
    s=once(s,'    let orders=["FDX"', '    if smoke {return}\n    let orders=["FDX"')
    return s
if __name__=='__main__':
    ev=Path(os.environ['QIUJI_TEST_EVIDENCE']);work=Path(os.environ['QIUJI_TEST_WORK'])
    for name in ['make.py','init.swift','PLAN.md']:shutil.copyfile(here/name,ev/name)
    pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
    assert digest((pkg/'assets/table.usdz').read_bytes())==json.loads((here.parent/'lamps/materials.json').read_bytes())['model']
    for f in ['slots.bin','camera.bin','balls.bin','fold.bin','plane.bin','response.bin','joint14.bin']:(ev/f).write_bytes(sealed(f,table))
    (ev/'main.swift').write_text(driver())
    build(ev,work)
    for route in sys.argv[1:] or ['W30','B3']:
        v,m=pack(route)
        for k,code in dict(**v,pre=m).items():(ev/f'{route}-{k}.surface').write_text(code)
        for stage in ('check','time'):
            if stage=='time':wait(ev,route)
            with (ev/(route+stage+'.log')).open('w') as log:
                subprocess.run([work/'main',pkg,ev,'2360','180',stage,work,route],stdout=log,stderr=log,check=True,env=dict(os.environ,MTL_DEBUG_LAYER=str(int(stage=='check'))))
            edits={}
            for k in 'FDS':
                for i in ([0,11,12,23] if stage=='check' else range(24)):
                    t=k+str(i)
                    f=work/(t+'.bin')
                    edits[t]=np.fromfile(f,'<u8').reshape(-1,3)
                    f.unlink()
            np.savez_compressed(ev/(route+'-'+('edits' if stage=='time' else stage)+'.npz'),**edits)
            for k in 'FDS':
                z=np.concatenate([e for name,e in edits.items() if name[0]==k])
                u,v=[z[:,j].copy().view('<f2').reshape(-1,4).astype(float) for j in (1,2)]
                diff=np.abs(u-v).max(1)
                print(route,stage,k,len(diff),np.percentile(diff,[50,95,99.9,100]) if len(diff) else [],flush=True)
                if stage=='check':assert len(diff)>300 and (diff>.003).sum()<128
