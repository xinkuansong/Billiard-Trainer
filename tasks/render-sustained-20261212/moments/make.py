from pathlib import Path
here=Path(__file__).resolve().parent
def once(s,a,b):
    assert s.count(a)==1,a
    return s.replace(a,b)
def variants(source):
    f=once(source,'bakedRailAO [[texture(2)]])','bakedRailAO [[texture(2)]],texture2d_array<float> table [[texture(3)]])')
    a,b=f.index('// Lanes correspond'),f.index('// v64ClothNap:')
    old=once(once(f[a:b],'float3 E=','E='),'float3 S=','S=')
    def arm(k):
        r=(here/'lookup.metal').read_text().replace('CLOSE_GATE','shadowPossible &&' if k=='N' else '')
        r=r.replace('RECONSTRUCT','f*(1+lin+quad)' if k=='Q' else 'f/(den*den)')
        if k=='wide':r=r.replace('.999f','.995f').replace('<=.02f','<=.025f').replace('>=.30f','>=.25f')
        return f[:a]+r+old+'}\n'+f[b:]
    return {k:arm(k) for k in ['Q','R','H','N','readOnly','wide']}
