"""Compile the two fixed quadrature grids. Run only inside local_test_lifecycle."""
from pathlib import Path
import hashlib, json, os, shutil, subprocess, sys
import numpy as np

if not __debug__: raise RuntimeError('checks disabled')
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'contour'))
from reference import checked,sha
indexed=sys.argv[1:]==['index']
assert not sys.argv[1:] or indexed
prev='245706cf640e49adb31cd0e3018c0934'
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
def read(k):return checked(prev,k)
def one(s,a,b):
    assert s.count(a)==1,a
    return s.replace(a,b)
def build(name):
    with (ev/(name+'-build.log')).open('w') as log:
        subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/(name+'.swift'),'-o',work/name],stderr=log,check=True)

assert sha((pkg/'assets/table.usdz').read_bytes())==json.loads((here.parent/'lamps/materials.json').read_bytes())['model']
if indexed:shutil.copyfile(here/'INDEX.md',ev/'INDEX.md')
for name in ('run.py','PLAN.md','analyze.py'):
    shutil.copyfile(here/name,ev/name)
for name in ('response.bin','fold.bin','plane.bin','camera.bin','balls.bin','W30-W.surface','W30-T.surface'):
    (ev/name).write_bytes(read(name))
for key in ('yaw','roll','spread','fade','edge','high','empty'):
    name='W30-'+key+'.json'
    (ev/name).write_bytes(read(name))
t=read('W30-T.surface').decode()
assert sha(t.encode())=='fbcb504833103679c2f74ec0dd59f040c7b8edb2474cb4ea0463a3808a5c4790'
start=t.index('for(int panel=0;panel<2;++panel) {\n // 64 samples')
mid=t.index('   float3 delta=lp-p;',start)
end=t.index('  }\n }\n}\nE=v62PanelDiffuse',mid)
f32=np.float32
coords=[]
for nx,nz in [(2,2),(8,4)]:
    a=[(float(f32(f32(2.54)*((2*x+1)/nx-1))),
        float(f32((k*2-1)*f32(.635)+f32(f32(.635)*((2*z+1)/nz-1)))))
        for k in range(2) for x in range(nx) for z in range(nz)]
    assert len(set(a))==2*nx*nz and set(a)=={(-x,-z) for x,z in a}
    coords.extend(a)
table=',\n'.join('float2(%s,%s)'%(x,z) for x,z in coords)
grid='''const float2 gridXZ[72]={
'''+table+'''
};
int sampleBase=shadowPossible?8:0;
int sampleCount=shadowPossible?64:8;
float cellArea=v62EmitterArea(0)/(shadowPossible?32.0:4.0);
float lightCellRadius=sqrt(cellArea/3.14159265);
for(int j=0;j<sampleCount;++j) {
   float2 xz=gridXZ[sampleBase+j];
   float3 lp=float3(xz.x,3.0,xz.y);
'''
if indexed:
    grid='''int zBits=shadowPossible?2:1;
int xMask=shadowPossible?7:1;
int zMask=shadowPossible?3:1;
int halfCount=shadowPossible?32:4;
float xPitch=shadowPossible?0.25:1.0;
float zPitch=shadowPossible?0.5:1.0;
float cellArea=v62EmitterArea(0)/float(halfCount);
float lightCellRadius=sqrt(cellArea/3.14159265);
for(int j=0;j<2*halfCount;++j) {
   float x=(float((j>>zBits)&xMask)+0.5)*xPitch-1.0;
   float z=(float(j&zMask)+0.5)*zPitch-1.0;
   float3 lp=float3(v62EmitterU(0).x*x,3.0,
       (j<halfCount?v62EmitterCenter(0).z:v62EmitterCenter(1).z)+v62EmitterV(0).z*z);
'''
body=t[mid:end].replace('v62EmitterNormal(panel)','v62EmitterNormal(0)').replace('v62EmitterGain(panel)','v62EmitterGain(0)')
l=t[:start]+grid+body+t[end+6:]
assert l.count('{')==l.count('}')
f=one(t if indexed else l,'float3 E=float3(0.0);float3 unoccludedE=float3(0.0);float3 S=float3(0.0);',
        'float clearFlux=0.0,liveFlux=0.0,specFlux=0.0;')
f=one(f,'float a2=alpha*alpha;', '''float a2=alpha*alpha;
float viewDiv=nv+sqrt(a2+(1.0-a2)*nv*nv);''')
f=one(f,'float G=2.0*nv/(nv+sqrt(a2+(1.0-a2)*nv*nv))*2.0*nl/(nl+sqrt(a2+(1.0-a2)*nl*nl));',
        'float lightDiv=nl+sqrt(a2+(1.0-a2)*nl*nl);')
f=one(f,'float3 weighted=float3(1,0.985,0.96)*','float weighted=')
f=one(f,'unoccludedE+=weighted; E+=weighted*visibility; S+=weighted*visibility*D*G*F/(4.0*nv*nl);',
        'clearFlux+=weighted; liveFlux+=weighted*visibility; specFlux+=weighted*visibility*D*F/lightDiv;')
f=one(f,'E=v62PanelDiffuse(p,n)*(E/max(unoccludedE,float3(0.000001)));','''float3 spectrum=float3(1,0.985,0.96);
float3 E=v62PanelDiffuse(p,n)*((liveFlux*spectrum)/max(clearFlux*spectrum,float3(0.000001)));
float3 S=spectrum*(specFlux/viewDiv);''')
arms='BS' if indexed else 'LF'
for k,code in zip(arms,(l,f)):
    assert code[code.index('   float3 delta=lp-p;'):code.index('   float nl=')]==t[mid:t.index('   float nl=')]
    (ev/('W30-'+k+'.surface')).write_text(code)
# Compare the exact ordered positions and cell areas from both actual snippets.
emit=t[t.index('float3 v62EmitterCenter'):t.index('inline float rimEdge')]
for key,snip,close in [('W',t[start:mid],3),('L',grid,1)]:
    kernel='''#include <metal_stdlib>
using namespace metal;
'''+emit+'''
kernel void irradiance(device const float4 *v [[buffer(0)]], device float *out [[buffer(1)]],
                        uint i [[thread_position_in_grid]]) {
    bool shadowPossible=i>=32;
    int target=int(i/4)-(shadowPossible?8:0),idx=0;
    out[i]=-99.0;
'''+snip+'''
    if(idx==target) out[i]=float4(lp,cellArea)[i%4];
    ++idx;
'''+('}'*(close+1))
    (ev/(key+'.metal')).write_text(kernel)
(ev/'check.swift').write_text(one(read('check.swift').decode(),'["W","M","T","P"]','["W","L"]'))
(work/'fixed.bin').write_bytes(bytes(72*4*32))
build('check')
subprocess.run([work/'check',ev,work],check=True)
audit={}
for mode in ('safe','fast'):
    a,b=[np.fromfile(work/f'{k}-{mode}.f32','<f4').reshape(-1,4) for k in 'WL']
    assert np.isfinite(a).all() and np.all(a[:,1]==3) and np.all(a[:,3]>0)
    assert np.allclose(a[:8,3]*4,6.451599806) and np.allclose(a[8:,3]*32,6.451599806)
    assert np.array_equal(b[:,[0,2]],np.array(coords))
    if indexed:assert a.tobytes()==b.tobytes()
    audit[mode]=dict(max_diff=float(abs(a-b).max()),different=int((a!=b).sum()),base=sha(a.tobytes()),grid=sha(b.tobytes()))
    assert audit[mode]['max_diff']<=1.2e-7
print('positions and area',audit,flush=True)
(ev/'grid.json').write_text(json.dumps(dict(audit=audit,coords=coords),indent=2))
s=read('main.swift').decode()
assert s.count('"M"')==4 and s.count('"P"')==4
s=s.replace('"M"','"L"').replace('"P"','"F"')
for o in ('WMPT','MTWP','TPMW','PWTM'):
    assert s.count(o)==2
    s=s.replace(o,o.replace('M','L').replace('P','F'))
if indexed:
    for o in ('WLFT','LTWF','TFLW','FWTL'):
        s=s.replace(o,o.replace('L','B').replace('F','S'))
    s=s.replace('"L"','"B"').replace('"F"','"S"')
(ev/'main.swift').write_text(s)
build('main')
for stage in ('validate','time'):
    with (ev/(stage+'.log')).open('w') as log:
        subprocess.run([work/'main',pkg,ev,'2360','360',stage,work],
            env=dict(os.environ,MTL_DEBUG_LAYER='1' if stage=='validate' else '0'),stderr=log,check=True)
    if stage=='validate':
        log=(ev/'validate.log').read_text().lower()
        assert 'validation enabled' in log and 'error:' not in log,log[-600:]
