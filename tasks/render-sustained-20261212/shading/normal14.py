"""Direct-term comparison with the native texture component branch. No timing."""
from pathlib import Path
folder=Path(__file__).resolve().parent
root=folder.parent/'third'
width=(root/'Cwidth.py').read_text()
__file__=str(root/"Cwidth.py")  # Legacy driver resolves third-batch code from its own location.
exec(width[width.index('driver='):width.index('exec(tail)')])
for name in ('PLAN.md','normal14.py','options14.json'):
    shutil.copyfile(folder/name,ev/('s14-'+name))
# Every mip preserves original RG and roughness channel byte-for-byte.
for i in range(12):
    n,r=[np.fromfile(work/f'{t}-{i}',dtype='u1').reshape(-1,4) for t in (142,139)]
    tex=n.copy()
    tex[:,2]=r[:,0]
    tex[:,3]=255
    tex.tofile(work/f'144-{i}')
    assert np.array_equal(n[:,:2],tex[:,:2]) and np.array_equal(r[:,0],tex[:,2])
sw=once(sw,'[142,139,136]','[144,136]')
sw=once(sw,'for (i,t) in textures.enumerated(){e.setFragmentTexture(t,index:i)}',
    'e.setFragmentTexture(textures[0],index:0);e.setFragmentTexture(textures[1],index:2)')
(ev/'draw.swift').write_text(sw)
src=once(src,'texture2d<float> roughness [[texture(1)]],','')
src=src[:src.index(' float3 nt=normal.sample')]+'''
 constexpr sampler aniso5(coord::normalized,address::repeat,filter::linear,mip_filter::linear,max_anisotropy(16));
 float3 fiber=normal.sample(aniso5,vert.uv).rgb;
 float2 slopes=fiber.rg*2.f-1.f;
 float3 nt=float3(slopes,sqrt(1.f-saturate(dot(slopes,slopes))));
 float rough=fiber.b;
'''+src[src.index(' nt.y=-nt.y;'):]
tail=once(tail,"print(case,result['coverage'],result['linear'],flush=True)","print(case,result['coverage'],result['linear']['q'],flush=True)")
exec(tail)
old=json.loads((root/'Cwidth.json').read_bytes())
for k,r in out.items():
    print(k,'same native',all(r[t]==old[k][t] for t in ['linear-ref','rough-ref','normal-ref','coverage-ref']))
