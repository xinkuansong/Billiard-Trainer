"""Diagnostic only. Native and dedicated linear material outputs under the same W27 eye."""
from pathlib import Path
here=Path(__file__).resolve().parent
exec((here/'C.py').read_text().split("with (ev/'build.log')")[0])
for name in ('Cref.py','Cref.swift'):shutil.copyfile(here/name,ev/name)
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
assert sha((pkg/'assets/table.usdz').read_bytes())==json.loads((here.parent/'lamps/materials.json').read_bytes())['model']
for f in ('camera.bin','balls.bin','plane.bin','response.bin','fold.bin','W30-W.surface'):
    (ev/f).write_bytes(sealed(f))
assert np.allclose(np.frombuffer(sealed('camera.bin'),'<f4')[:16],inv.T.ravel(),atol=1.e-6)
s=sealed('main.swift').decode().replace('["W","M","T","P"].map','["W"].map')
s=s[:s.index('func experiment() throws')]+(here/'Cref.swift').read_text()+'\n'+s[s.index('do {try experiment()}'):]
s=s.replace('.bgra8Unorm_srgb','.rgba16Float').replace('width*4+255','width*8+255').replace('count:w*4)','count:w*8)')
(ev/'main.swift').write_text(s)
sw=(here/'C.swift').read_text().replace('["base","flat","rough","off","roll","yaw","restore"]','["linear","coverage","rough","normal","flip","other","flat"]')
(ev/'draw.swift').write_text(sw)
src=(ev/'forward.metal').read_text().replace('mode==1','mode==6').replace('mode==2 ? .8f:', '').replace('float3 n=mode','if(mode==4) nt.y=-nt.y;\n float3 n=mode')
src=src.replace('float3 pigment=', '''if(mode==1)return float4(1);
 if(mode==2)return float4(float3(rough),1);
 if(mode==3 || mode==4)return float4(.5f+.5f*n,1);
 if(mode==5)return float4(.5f+.5f*normalize(t*nt.x*.65f+b*nt.y*.65f+ng*nt.z),1);
 float3 pigment=''')
(ev/'forward.metal').write_text(src)
with (ev/'build.log').open('w') as log:
    for name in ['main','draw']:
        subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/(name+'.swift'),'-o',work/name],stderr=log,check=True)
with (ev/'validate.log').open('w') as log:
    for cmd in [[work/'main',pkg,ev,'2360','120','validate',work],[work/'draw',ev,work]]:
        subprocess.run(cmd,env=dict(os.environ,MTL_DEBUG_LAYER='1'),stderr=log,check=True)
log=(ev/'validate.log').read_text().lower()
assert log.count('validation enabled')==2 and 'error:' not in log
def get(k):
    a=np.fromfile(work/(k+'.rgba'),'<f2').reshape(1640,2360,4)[:,:,:3].astype('f4')
    assert np.isfinite(a).all()
    return a
x=get('coverage')[:,:,0];y=get('coverage-ref')[:,:,0]
assert x.max()==y.max()==1 and x.min()==y.min()==0
common=(x==1)&(y==1)
out=dict(covered=[int((m>0).sum()) for m in [x,y]],different=int((x!=y).sum()),interior=int(common.sum()))
for k,ref in [('rough','rough-ref'),('normal','normal-ref'),('flip','normal-ref'),('other','normal-ref'),('linear','linear-ref'),('flat','linear-ref'),('native-ref','linear-ref')]:
    a=get(k)[common];b=get(ref)[common]
    delta=abs(a-b).max(1)
    out[k]=dict(q=np.quantile(delta,[.5,.9,.99,1]).tolist(),mean=float(delta.mean()),corr=[float(np.corrcoef(r,t)[0,1]) for r,t in zip(a.T,b.T)],avg=[m.mean(0,dtype=float).tolist() for m in [a,b]])
    print(k,out[k]['q'],out[k]['corr'])
(ev/'Cref.json').write_text(json.dumps(out,indent=2,allow_nan=False)+'\n')
