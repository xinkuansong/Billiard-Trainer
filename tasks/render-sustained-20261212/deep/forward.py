"""C only. Probe stored position precision against the isolated W30 direct lighting stage."""
from inputs import *
import os,subprocess,shutil,struct,itertools
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
for k in ('PLAN.md','forward.py','inputs.py'):shutil.copyfile(here/k,ev/k)
prev=Path('output/local-test-runs/245706cf640e49adb31cd0e3018c0934')
def load(k):
    data=(prev/'evidence'/k).read_bytes()
    assert hashlib.sha256(data).hexdigest()==json.loads((prev/'run.json').read_bytes())['evidence_sha256'][k]
    return data.decode()
w=load('W30-W.surface')
head=w[w.index('float3 v62EmitterCenter'):w.index('#pragma body')]
body=w[w.index('bool shadowPossible=false;'):w.index('// v64ClothNap:')]
assert body.count('shadowPossible=shadowPossible ||')==16
code="""#include <metal_stdlib>
using namespace metal;
""" + head + """
kernel void irradiance(device const float4 *vtx [[buffer(0)]], device float4 *out [[buffer(1)]],
                       uint i [[thread_position_in_grid]]) {
    constant_dummy
    float3 p=vtx[4*i].xyz, n=normalize(vtx[4*i+1].xyz), v=normalize(vtx[4*i+2].xyz);
    float nv=max(0.001,dot(n,v));
    float r=vtx[4*i+2].w, alpha=max(0.01,r*r), a2=alpha*alpha;
    float3 E=0,unoccludedE=0,S=0;
""" + ''.join(f'float4 contactBall{j}=balls[{j}];\n' for j in range(16)) + body.replace('contactUniforms.contactBalls','balls') + """
    out[i]=float4(shadowPossible?1:0,diagnosticGlobalQuality?1:0,E.x,S.x);
}
"""
code=code.replace('device const float4 *vtx','constant float4 *vtx').replace('constant_dummy','constant float4 *balls=vtx+uint(vtx[4*i+3].x);')
(ev/'W.metal').write_text(code)
swift=load('check.swift').replace('["W","M","T","P"]','["W"]').replace('let n=data.count/32','let n=Int(CommandLine.arguments[3])!').replace('32*n','64*n+16*16*5').replace('length:4*n','length:16*n').replace('count:n*4','count:n*16')
(ev/'check.swift').write_text(swift)
def variants(p):
    yield p
    yield p.astype('<f2').astype(float)
    for bits in [(16,16,16),(23,18,23)]:
        span=2.**np.array(bits)
        u=(p-[0,.8,0])*[.25,8.,.5]+.5
        assert u.min()>=0 and u.max()<=1
        q=np.rint(u*(span-1)).astype(np.uint64)
        words=q[:,0]|(q[:,1]<<np.uint64(bits[0]))|(q[:,2]<<np.uint64(sum(bits[:2])))
        encoded=words.astype('<u8').view('u1').reshape(-1,8)[:,:sum(bits)//8]
        restored=np.zeros((len(p),8),'u1')
        restored[:,:encoded.shape[1]]=encoded
        packed=restored.view('<u8').ravel()
        v=np.stack([(packed>>np.uint64(sum(bits[:j])))&np.uint64(2**bits[j]-1) for j in range(3)],axis=1)
        assert np.array_equal(q,v)
        yield ((v/(span-1)-.5)*[4.,.125,2.]+[0,.8,0]).astype('<f4').astype(float)
    yield p.astype('<f4').astype(float)
data=list(scenes())
size=sum(len(x) for _,x,*_ in data)
x=np.zeros((size*5,16),'<f4')
zones=[]
b=[]
cursor=0
for j,(name,raw,k,bed,balls,y) in enumerate(data):
    rawBalls=buf(Path('output/render-lowdim-20261113/pixel-lowk-r3')/name/'balls.bin')
    assert len(rawBalls)==256
    b.append(rawBalls)
    cols=[]
    for p in variants(raw[:,:3]):
        s=slice(cursor,cursor+len(raw))
        x[s,:12]=raw
        x[s,:3]=p
        x[s,12]=4*len(x)+16*j
        assert x[cursor,12]==4*len(x)+16*j
        cols.append(s); cursor+=len(raw)
    zones.append(cols)
assert cursor==len(x)
with (work/'fixed.bin').open('wb') as f:
    x.tofile(f)
    for raw in b:f.write(raw)
subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'check.swift','-o',work/'check'],check=True)
with (ev/'validation.log').open('w') as log:
    subprocess.run([work/'check',ev,work,str(len(x))],env=dict(os.environ,MTL_DEBUG_LAYER='1'),stderr=log,check=True)
log=(ev/'validation.log').read_text().lower()
assert 'validation enabled' in log and 'error:' not in log
groups=[np.concatenate([x[z[i],:3] for z in zones]).astype(float) for i in range(5)]
out={'samples':size,'formats':{}}
for mode in ('safe','fast'):
    raw=np.fromfile(work/('W-'+mode+'.f32'),'<f4').reshape(-1,4)
    assert np.isfinite(raw).all() and len(raw)==len(x)
    arrays=[np.concatenate([raw[z[i]] for z in zones]) for i in range(5)]
    a=arrays[0]
    assert np.array_equal(a,arrays[-1]) and 0<a[:,0].sum()<size and a[:,2].max()>0
    out[mode]={'near':int(a[:,0].sum()),'fullControl':True}
    for i,label in enumerate(('half','fixed48','fixed64'),1):
        err=np.linalg.norm(groups[i]-groups[0],axis=1)*1e6
        out['formats'][label]=np.percentile(err,[50,95,100]).tolist()
        dif=abs(a-arrays[i])
        out[mode][label]=dict(flips=int(np.count_nonzero(dif[:,0])),cone=int(np.count_nonzero(dif[:,1])),
            redDiffuse=np.percentile(dif[:,2],[99,100]).tolist(),redSpec=np.percentile(dif[:,3],[99,100]).tolist(),
            large=int(np.count_nonzero(dif[:,2]>.0001)))
print(out)
(ev/'precision.json').write_text(json.dumps(out,indent=2))
