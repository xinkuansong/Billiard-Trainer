"""Build isolated shader programs and the frozen Mac full-scene comparison."""
from pathlib import Path
import hashlib, json, os, shutil, subprocess
import numpy as np

if not __debug__: raise RuntimeError('assertions required')
here=Path(__file__).resolve().parent
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
src=Path('output/local-test-runs/b1f5d3089bfc4d63b45f891785206473')
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
manifest=json.loads((src/'run.json').read_bytes())['evidence_sha256']
def sha(b): return hashlib.sha256(b).hexdigest()
def read(name):
    data=(src/'evidence'/name).read_bytes()
    assert sha(data)==manifest[name],name
    return data
def one(s,a,b):
    assert s.count(a)==1,a
    return s.replace(a,b)
def write(name,data):
    (ev/name).write_text(json.dumps(data,indent=2,allow_nan=False)+'\n')

assert sha((pkg/'assets/table.usdz').read_bytes())==json.loads((here.parent/'lamps/materials.json').read_bytes())['model']
for name in ('run.py','PLAN.md','check.swift','contour.metal'):
    shutil.copyfile(here/name,ev/name)
for name in ('response.bin','fold.bin','plane.bin','camera.bin','balls.bin'):
    (ev/name).write_bytes(read(name))
for key in ('yaw','roll','spread','fade','edge','high','empty'):
    name='W30-'+key+'.json'
    (ev/name).write_bytes(read(name))
w=read('W30-J.surface').decode()
assert sha(w.encode())=='8c41d7918fad9bff1a6a4c8d85fd4084bfd73035fca38c216dfcd9307060d2d6'
m=one(w,'float3 c=v62EmitterCenter(panel)-p,u=v62EmitterU(panel),w=v62EmitterV(panel);',
      'float3 c=float3(0.0,3.0,0.0)-p,u=v62EmitterU(0),w=2.0*v62EmitterV(0);')
m=one(m,'for(int i=0;i<2;++i) total+=v62RectIrradiance(p,n,i)*v62EmitterGain(i);',
      'total=v62RectIrradiance(p,n,0);')
start=w.index('float v62RectIrradiance(')
end=w.index('// Research-only mask predicate')
t=w[:start]+(ev/'contour.metal').read_text()+w[end:]
x=(np.cos((np.arange(2000)+.5)*np.pi/2000)+1)*.5
y=np.arccos(x)/np.sqrt(1-x*x)
coef=np.polynomial.Chebyshev.fit(x,y,8,domain=[0,1]).convert(kind=np.polynomial.Polynomial).coef
expr=f'{coef[-1]:.12f}'
for v in coef[-2::-1]:
    expr=f'fma({expr},x,{v:.12f})'
p=one(t,'return atan2(s,d)*dot(v,n)/s;',f'''float x=min(1.0,abs(d));
    float factor={expr};
    if(d<0.0) factor=3.141592653589793/s-factor;
    return factor*dot(v,n);''')
for name,code in zip('WMTP',(w,m,t,p)):
    assert code[code.index('// Research-only mask predicate'):]==w[end:]
    (ev/('W30-'+name+'.surface')).write_text(code)
    funcs=code[code.index('float3 v62EmitterCenter('):code.index('// Research-only mask predicate')]
    (ev/(name+'.metal')).write_text('#include <metal_stdlib>\nusing namespace metal;\n'+funcs+'''
kernel void irradiance(device const float4 *v [[buffer(0)]], device float *out [[buffer(1)]],
                       uint i [[thread_position_in_grid]]) {
    out[i]=v62PanelDiffuse(v[2*i].xyz,v[2*i+1].xyz).x;
}
''')

def inputs():
    old=json.loads((here.parent/'products/audit.json').read_bytes())
    sets={}
    for name,h in old['inputs'].items():
        if not name.endswith('/samples.bin'): continue
        raw=Path(name).read_bytes()
        assert sha(raw)==h
        a=np.frombuffer(raw,'<f4').reshape(-1,12)[:,:8].copy()
        a[:,4:7]/=np.linalg.norm(a[:,4:7],axis=1)[:,None]
        sets[Path(name).parent.name]=a
    assert sum(map(len,sets.values()))==516599
    rng=np.random.default_rng(20261213)
    r=np.zeros((32768,8),dtype='<f4')
    r[:,:3]=rng.uniform([-1.6,.65,-.95],[1.6,.90,.95],(len(r),3))
    target=rng.choice([-1.,1.],(len(r),3))*[2.5399999618530273,0.,1.2699999809265137]
    target[:,1]=3
    target[::3,2]=0 # original internal seam
    ray=target-r[:,:3]
    v=np.cross(ray,rng.normal(size=ray.shape))
    v/=np.linalg.norm(v,axis=1)[:,None]
    v+=rng.choice([0,-1.e-6,1.e-6,-1.e-7,1.e-7],len(r))[:,None]*ray
    r[:,4:7]=v/np.linalg.norm(v,axis=1)[:,None]
    sets['horizon']=r
    data=np.concatenate(list(sets.values())).astype('<f4')
    assert np.isfinite(data).all()
    data.tofile(work/'fixed.bin')
    return sets,data

def build(name):
    with (ev/(name+'-build.log')).open('w') as log:
        subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/(name+'.swift'),'-o',work/name],stderr=log,check=True)
if os.environ.get('CONTOUR_REPLAY')=='1':
    from reference import checked,compare
    first='cec2f3f6c5c542038c698014dfc3749f'
    for name in ('check.swift','contour.metal','PLAN.md',*[k+'.metal' for k in 'WMTP'],
                 *['W30-'+k+'.surface' for k in 'WMTP']):
        assert (ev/name).read_bytes()==checked(first,name)
    for name in ('reference.py','REPLAY.md'):
        shutil.copyfile(here/name,ev/name)
    info=compare()
    assert sha(checked(first,'yaw-3-mismatch.bgra'))==info['reconstructed']
    write('reference.json',info)
    (ev/'numeric.json').write_bytes(checked(first,'numeric.json'))
else:
    sets,data=inputs()
    build('check')
    subprocess.run([work/'check',ev,work],check=True)
    numeric=dict(inputs=sha(data.tobytes()),coefficients=coef.tolist(),np=np.__version__)
    for math in ('safe','fast'):
        arrays={k:np.fromfile(work/f'{k}-{math}.f32','<f4').astype(float) for k in 'WMTP'}
        assert all(len(a)==len(data) and np.isfinite(a).all() and a.min()>=0 and a.max()>1 for a in arrays.values())
        numeric[math]={}
        for k in 'MTP':
            err=np.abs(arrays[k]-arrays['W'])
            result={}
            lo=0
            for name,part in sets.items():
                b=err[lo:lo+len(part)]
                i=lo+b.argmax()
                result[name]=dict(n=len(b),peak=float(b.max()),p99=float(np.percentile(b,99)),over=int((b>1e-4).sum()),
                        input=data[i].tolist(),base=float(arrays['W'][i]),candidate=float(arrays[k][i]))
                lo+=len(part)
            print(math,k,'peak',err.max(),'over',int((err>1e-4).sum()),flush=True)
            numeric[math][k]=result
    write('numeric.json',numeric)
s=read('main.swift').decode()
s=one(s,'axisIndex.enabled = k=="E"','axisIndex.enabled = false')
assert s.count('["J","E"]')==3
s=s.replace('["J","E"]','["W","M","T","P"]')
s=one(s,'["J","E","J"]','["W","M","T","P","W"]')
s=one(s,'if k=="J" {','if k=="W" {')
s=one(s,'["JJ","JE","EJ","EJ","JE","JJ","EJ","JE","JE","EJ","JJ"]',
        '["WW","WMPT","MTWP","TPMW","PWTM","WW","PWTM","TPMW","MTWP","WMPT","WW"]')
a=s.index('                            if key=="yaw" && i==0 {')
b=s.index('                        }\n                    }\n                }\n                refs[k]',a)
s=s[:a]+s[b:]
s=one(s,'key+"-"+String(i)+"-"+mode+".delta"','key+"-"+k+"-"+String(i)+"-"+mode+".delta"')
s=one(s,'if archive {try need(h==checks[i]["a"] as? String,"archived J mismatch "+key)}','''if archive && h != checks[i]["a"] as? String {
                                try raw.write(to:output.appendingPathComponent(key+"-"+String(i)+"-mismatch.bgra"))
                                print("archived W mismatch",key,i,h)
                            }''')
(ev/'main.swift').write_text(s)
build('main')
for stage in ('validate','time'):
    with (ev/(stage+'.log')).open('w') as log:
        subprocess.run([work/'main',pkg,ev,'2360','360',stage,work],
            env=dict(os.environ,MTL_DEBUG_LAYER='1' if stage=='validate' else '0'),stderr=log,check=True)
    if stage=='validate':
        log=(ev/'validate.log').read_text().lower()
        assert 'validation enabled' in log and 'error:' not in log,log[-600:]
