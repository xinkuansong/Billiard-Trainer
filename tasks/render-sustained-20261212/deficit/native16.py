from setup16 import *
def variants(route):
    g=sealed(route+'-G.surface',table).decode()
    assert 'sum15' in g
    a=g.index('} else {\n',g.index('unoccludedE=float3(1.f);'))
    mask='shadowMask' if route=='W30' else 'nearLampMasks[panel16]'
    empty='!diagnosticGlobalQuality' if route=='W30' else 'all(nearLampMasks==uint2(0))'
    guard='shadowPossible && abs(p.x)<=1.6f && abs(p.z)<=.95f && abs(p.y-.8f)<=.15f && v.y>=0.f && a2>=.0625f'
    if route=='B3':guard+=' && !(clothLTCCloseView && _surface.roughness>=.4f)'
    result={'W':g}
    for name in 'HLV':
        h=(here/'near.metal').read_text()
        h=once(h,'// SHADOW16','' if name=='H' else once((here/'visibility.metal').read_text(),'MASK16',mask))
        accum={'H':'rawS16+=S16;', 'L':'rawS16+=S16;corrE16+=E16*(1.f-vis16);corrS16+=S16*(1.f-vis16);',
               'V':'corrE16+=E16*vis16;corrS16+=S16*vis16;'}[name]
        h=once(h,'// ACCUMULATE16',accum)
        for key in ['E','S']:
            h=once(h,'RESULT_'+key+'16',{'H':f'raw{key}16','L':f'max(float4(0.f),raw{key}16-corr{key}16)','V':f'corr{key}16'}[name])
        predicate=guard+(' && '+empty if name=='H' else '')
        result[name]=g[:a]+'} else if('+predicate+'){\n'+h+g[a:]
    return result
if __name__=='__main__':
    ev,work=folders(['near.metal','visibility.metal','native16.py'])
    pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
    assert digest((pkg/'assets/table.usdz').read_bytes())==json.loads((here.parent/'lamps/materials.json').read_bytes())['model']
    for f in ['slots.bin','camera.bin','balls.bin','fold.bin','plane.bin','response.bin','joint14.bin']:(ev/f).write_bytes(sealed(f,table))
    s=sealed('main.swift',table).decode()
    s=once(s,'let other=route=="B3" ? "R":"U"','let other="V"')
    s=s.replace('["W","G","K",other]','["W","H","L",other]').replace('["GKX","GXK","KGX","KXG","XGK","XKG"]','["HLX","HXL","LHX","LXH","XHL","XLH"]')
    (ev/'main.swift').write_text(s)
    build(ev,work)
    for route in ['W30','B3']:
        v=variants(route)
        for k,code in v.items():(ev/f'{route}-{k}.surface').write_text(code)
        wait(ev,route)
        with (ev/(route+'.log')).open('w') as log:
            subprocess.run([work/'main',pkg,ev,'2360','180','time',work,route],stdout=log,stderr=log,check=True,env=dict(os.environ,MTL_DEBUG_LAYER='0'))
        edits={}
        for k in 'HLV':
            for i in range(24):
                t=k+str(i)
                f=work/(t+'.bin')
                edits[t]=np.fromfile(f,'<u8').reshape(-1,3)
                f.unlink()
        np.savez_compressed(ev/(route+'-edits.npz'),**edits)
        print(route,{k:sum(len(edits[k+str(i)])for i in range(24)) for k in 'HLV'},flush=True)
