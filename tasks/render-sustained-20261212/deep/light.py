"""A only. Fit fixed-light vector response, compile it into the sealed W30 replay."""
import os,shutil,subprocess,json,hashlib,sys
from pathlib import Path
import numpy as np
if not __debug__:raise RuntimeError('requires checks')
here=Path(__file__).resolve().parent
work=Path(os.environ['QIUJI_TEST_WORK'])
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
prev='245706cf640e49adb31cd0e3018c0934'
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
def sha(b):return hashlib.sha256(b).hexdigest()
def load(name):
    p=Path('output/local-test-runs')/prev
    m=json.loads((p/'run.json').read_bytes())
    b=(p/'evidence'/name).read_bytes()
    assert m['exit_code']==0 and sha(b)==m['evidence_sha256'][name]
    return b
assert sha((pkg/'assets/table.usdz').read_bytes())==json.loads((here.parent/'lamps/materials.json').read_bytes())['model']
for k in ['PLAN.md','light.py']:shutil.copyfile(here/k,ev/k)
for k in ['W30-W.surface','W30-T.surface','balls.bin','plane.bin','response.bin','fold.bin','camera.bin','W.metal']+['W30-'+k+'.json' for k in ['yaw','roll','spread','fade','edge','high','empty']]:
    (ev/k).write_bytes(load(k))
def field(x,z,y):
    p=np.stack(np.broadcast_arrays(x,y,z),axis=-1)
    total=np.zeros_like(p)
    for center in [-.6349999904632568,.6349999904632568]:
        c=np.array([0,3,center])-p
        u=np.array([2.5399999618530273,0,0])
        w=np.array([0,0,.6349999904632568])
        rays=[d/np.linalg.norm(d,axis=-1,keepdims=True) for d in [c-u-w,c-u+w,c+u+w,c+u-w]]
        for a,b in zip(rays,rays[1:]+rays[:1]):
            q=np.cross(a,b)
            norm=np.linalg.norm(q,axis=-1,keepdims=True)
            total+=.5*q*np.arctan2(norm,(a*b).sum(axis=-1,keepdims=True))/norm
    return total
def basis(t,u,d):
    return np.stack([t**(k-j)*u**j for k in range(d+1) for j in range(k+1)],axis=-1)
g=(1+np.cos((2*np.arange(25)+1)*np.pi/50))*.5
t,u=[a.ravel() for a in np.meshgrid(g,g)]
a,b=np.sqrt(t),np.sqrt(u)
def Y(y):return field(a*1.27,b*.635,y)/np.stack([a,np.ones_like(a),b],1)
V=basis(t,u,3)
D=basis(t,u,2)[:,1:]
L=np.hstack([np.kron(np.eye(3),V),np.vstack([-r[:,None]*D for r in Y(.8).T])])
c=np.linalg.lstsq(L,Y(.8).T.ravel(),rcond=None)[0]
P=c[:30].reshape(3,-1).T
Q=np.r_[1,c[30:]]
H=np.linalg.lstsq(basis(t,u,1),(Y(.8001)-Y(.7999))/.0002*(basis(t,u,2)@Q)[:,None],rcond=None)[0]
assert 1+np.minimum(Q,0).sum()>.95
def expr(A,d):
    def coef(i,j):
        v=A[(i+j)*(i+j+1)//2+j]
        fmt=lambda x:'%.9ef'%np.float32(x)
        return fmt(v) if A.ndim==1 else 'float3('+','.join(map(fmt,v))+')'
    r=None
    for j in reversed(range(d+1)):
        q=coef(d-j,j)
        for i in reversed(range(d-j)):q=f'({q}*t+{coef(i,j)})'
        r=q if r is None else f'({r}*u+{q})'
    return r
fn=f"""
float3 tableResponse(float3 p, float3 n) {{
    if(abs(p.y-0.8f)<0.00002f && abs(p.x)<=1.27f && abs(p.z)<=0.635f && n.y>=0.97f) {{
        float a=p.x/1.27f,b=p.z/0.635f,t=a*a,u=b*b;
        float3 response=({expr(P,3)}+(p.y-0.8f)*{expr(H,1)})*float3(a,1.f,b)/{expr(Q,2)};
        return float3(1.0,0.985,0.96)*(12.96944123374527/3.14159265)*dot(n,response);
    }}
    return v62PanelDiffuse(p,n);
}}
"""
def one(s,a,b):
    assert s.count(a)==1,a
    return s.replace(a,b)
sh=load('W30-W.surface').decode()
sh=one(sh,'// Research-only mask predicate',fn+'// Research-only mask predicate')
sh=one(sh,'E=v62PanelDiffuse(p,n)','E=tableResponse(p,n)')
(ev/'W30-A.surface').write_text(sh)
(ev/'A.metal').write_text(one(load('W.metal').decode(),'kernel void',fn+'kernel void').replace('out[i]=v62PanelDiffuse','out[i]=tableResponse'))
(ev/'check.swift').write_text(load('check.swift').decode().replace('["W","M","T","P"]','["W","A"]'))
def build(name):
    with (ev/(name+'-build.log')).open('w') as log:
        subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/(name+'.swift'),'-o',work/name],stderr=log,check=True)
sets=[]
for name,h in json.loads((here.parent/'products/audit.json').read_bytes())['inputs'].items():
    if name.endswith('/samples.bin'):
        raw=Path(name).read_bytes()
        assert sha(raw)==h
        v=np.frombuffer(raw,'<f4').reshape(-1,12)[:,:8].copy()
        v[:,4:7]/=np.linalg.norm(v[:,4:7],axis=1)[:,None]
        sets.append(v)
assert sum(map(len,sets))==516599
rng=np.random.default_rng(123)
r=np.zeros((16384,8),'<f4')
r[:,:3]=rng.choice([-1.,1.],(len(r),3))*[1.27,2e-5,.635]+[0,.8,0]+rng.uniform(-2e-6,2e-6,(len(r),3))
r[:,5]=.97+rng.uniform(-1e-6,1e-6,len(r))
r[:,4]=np.sqrt(1-r[:,5]**2)
data=np.concatenate(sets+[r])
data.tofile(work/'fixed.bin')
build('check')
subprocess.run([work/'check',ev,work],check=True)
p=data[:,:3];n=data[:,4:7]
mask=(abs(p[:,1]-.8)<2e-5)&(abs(p[:,0])<=1.27)&(abs(p[:,2])<=.635)&(n[:,1]>=.97)
result=dict(original=sha(data.tobytes()),eligible=int(mask[:516599].sum()),boundary=int(mask[516599:].sum()),Q=Q.tolist())
for math in ('safe','fast'):
    w,a=[np.fromfile(work/(k+'-'+math+'.f32'),'<f4') for k in 'WA']
    delta=abs(w-a)
    assert len(w)==len(a)==len(mask) and np.isfinite(delta).all()
    result[math]=dict(peak=float(delta.max()),p99=float(np.percentile(delta,99)),changed=int((delta!=0).sum()),fallbackDifferences=int(np.count_nonzero(delta[~mask])))
(ev/'numeric.json').write_text(json.dumps(result,indent=2))
print(result,flush=True)
assert all(result[k]['peak']<.0001 and result[k]['changed']>1000 and result[k]['fallbackDifferences']==0 for k in ['safe','fast'])
s=load('main.swift').decode().replace('["W","M","T","P"]','["W","T","A"]').replace('["W","M","T","P","W"]','["W","T","A","W"]')
s=one(s,'["WW","WMPT","MTWP","TPMW","PWTM","WW","PWTM","TPMW","MTWP","WMPT","WW"]','["WW","WTA","TAW","AWT","WW","TWA","WAT","ATW","WW"]')
s=one(s,'try raw.write(to:output.appendingPathComponent(key+"-"+String(i)+"-mismatch.bgra"))','print("archive drift",key,i)')
assert '["W","T","A","W"]' in s
(ev/'main.swift').write_text(s)
build('main')
for stage in ('validate','time'):
    with (ev/(stage+'.log')).open('w') as log:
        subprocess.run([work/'main',pkg,ev,'2360','240',stage,work],env=dict(os.environ,MTL_DEBUG_LAYER='1' if stage=='validate' else '0'),stderr=log,check=True)
    if stage=='validate':
        log=(ev/'validate.log').read_text().lower()
        assert 'validation enabled' in log and 'error:' not in log
