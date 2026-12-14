from setup16 import *
dense='bbb9c82bf8b64aa0a03680e405955a7f'
def variants(route):
    g=sealed(route+'-G.surface',table).decode()
    s=once(g,'texture2d<float> bakedRailAO;','texture2d<float> bakedRailAO;\ntexture2d<float> grid16tex;')
    end=s.index('} else {\n',s.index('unoccludedE=float3(1.f);'))
    start=s.index('// The two lights have identical')
    h=s[:start]+(here/'grid.metal').read_text()+s[start:end]+'}\n'+s[end:]
    return dict(W=g,P=g,F=h,M=h)
if __name__=='__main__':
    ev,work=folders(['grid.metal','grid.swift','grid.py'])
    for k in ['coeff','quarter','columns','bounds']:(ev/(k+'.bin')).write_bytes(sealed(k+'.bin',dense))
    src=sealed('field.metal',dense).decode()
    j=src.index('kernel void balance97')
    src=src[:j]+src[j:].replace('texture2d_array<float,access::write>','texture2d<float,access::write>').replace('grid.write(a,xy,k)','grid.write(a,xy+uint2(0,49*k))')
    (ev/'field.metal').write_text(src)
    pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
    assert digest((pkg/'assets/table.usdz').read_bytes())==json.loads((here.parent/'lamps/materials.json').read_bytes())['model']
    for f in ['slots.bin','camera.bin','balls.bin','fold.bin','plane.bin','response.bin','joint14.bin']:(ev/f).write_bytes(sealed(f,table))
    s=sealed('main.swift',table).decode()
    s=once(s,'let other=route=="B3" ? "R":"U"','let other="M"')
    s=s.replace('["W","G","K",other]','["W","P","F",other]').replace('["GKX","GXK","KGX","KXG","XGK","XKG"]','["PFX","PXF","FPX","FXP","XPF","XFP"]')
    s=once(s,'final class Target {','final class Target {\n    var encode16:((MTLCommandBuffer)->Void)?')
    s=once(s,'        command.label=frameLabel','        command.label=frameLabel\n        encode16?(command)')
    s=once(s,'func experiment() throws {',(here/'grid.swift').read_text()+'func experiment() throws {\n    let grid16=try Grid16()')
    s=once(s,'        install(f.scene,shader)',"""        if name != "W" {
            f.target.encode16={ [unowned f] cmd in grid16.encode(cmd,f.scene.eye.simdWorldPosition,name != "F") }
        }
        if name=="F" || name=="M" {
            f.scene.mats[0].setValue(SCNMaterialProperty(contents:grid16.texture),forKey:"grid16tex")
        }
        install(f.scene,shader)""")
    (ev/'main.swift').write_text(s)
    build(ev,work)
    for route in ['W30','B3']:
        v=variants(route)
        for k,code in v.items():(ev/f'{route}-{k}.surface').write_text(code)
        wait(ev,route)
        with (ev/(route+'.log')).open('w') as log:
            subprocess.run([work/'main',pkg,ev,'2360','180','time',work,route],stdout=log,stderr=log,check=True,env=dict(os.environ,MTL_DEBUG_LAYER='0'))
        edits={}
        for k in 'PFM':
            for i in range(24):
                t=k+str(i)
                f=work/(t+'.bin')
                edits[t]=np.fromfile(f,'<u8').reshape(-1,3)
                f.unlink()
        np.savez_compressed(ev/(route+'-edits.npz'),**edits)
        print(route,{k:sum(len(edits[k+str(i)])for i in range(24)) for k in 'PFM'},flush=True)
