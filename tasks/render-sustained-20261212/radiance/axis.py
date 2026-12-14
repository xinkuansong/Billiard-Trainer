"""Accuracy only. Keep original coefficient bytes. Probe axial directions and sampler precision independently."""
import os,sys,subprocess,shutil
from sources import here,Path,sealed,json
sys.path.insert(0,str(here/'light'))
import surface15 as src
import numpy as np
ev=Path(os.environ['QIUJI_TEST_EVIDENCE']);work=Path(os.environ['QIUJI_TEST_WORK'])
job='9c22b9e811b544b9b8af72c359d72c84'
for f in ['value.bin','index.bin','row.bin','range.bin']:(ev/f).write_bytes(sealed(f,job))
shutil.copyfile(here/'axis.py',ev/'axis.py')
swift=sealed('field.swift',job).decode()
swift=swift[:swift.index('for j in 0..<8')]+swift[swift.index('for i in 0..<count {'):]
swift=swift.replace('output.appendingPathComponent("field.metal")','output.appendingPathComponent(CommandLine.arguments[4]+".metal")')
swift=swift.replace('for i in 0..<count {','for name in CommandLine.arguments.dropFirst(5) {\n    let i=Int(name)!')
swift=swift.replace('output.appendingPathComponent("y"+String(i))','output.appendingPathComponent(CommandLine.arguments[4]+"-"+String(i))')
swift=swift[:swift.index('let summary:')]
(ev/'axis.swift').write_text(swift)
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'swiftcache',ev/'axis.swift','-o',work/'probe'],stderr=log,check=True)
orig=sealed('field.metal',job).decode()
a=orig.index('    float f=atan2');b=orig.index('    for(uint a=0;a<96;',a)
recur=orig[:a]+'''    float m=length(v.xz);
    float2 s=m>1e-7f?v.xz/m:float2(1.f,0.f);
    float2 w=s;
    F[0]=1.f;
    for(uint a=1;a<16;a++){
        F[a]=w.x;F[15+a]=w.y;
        w=float2(w.x*s.x-w.y*s.y,w.x*s.y+w.y*s.x);
    }
    F[31]=w.x;
'''+orig[b:]
def wider(s):return s.replace('texture2d_array<half> grid','texture2d_array<float> grid')
def inputs():
    yield from src.inputs()
    for i,eye in enumerate([[0,.885,.32],[0,.93,-.47],[0,1.02,.22],[1e-5,.96,0],[-1e-5,.97,.37],[.12,.89,0],[-.55,.918,.25],[1.75,1.075,-.7]]):
        e=np.array(eye)
        yield 'fresh',str(i),e,src.stress(e,617883+i)
eyes=[];labels=[];failed=[];extra=[];base={}
for i,(g,k,eye,x)in enumerate(inputs()):
    eyes.append([*eye,src.points(eye)[1]]);labels.append([g,k,len(x)])
    x.astype('<f4').tofile(work/f'x{i}')
    ref=src.truth(x,src.L8)
    ref.tofile(work/f't{i}')
    if g=='fresh':
        extra.append(i);continue
    y=np.frombuffer(sealed('y'+str(i),job),'<f4')
    bad=np.abs(y-ref)>1e-4
    if bad.any():
        failed.append(i)
        uv=src.points(eye)[2](x[bad])
        base[i]=[int(bad.sum()),float(np.max(abs(uv[:,0]-32)))]
assert np.array(eyes[:44],dtype='<f4').tobytes()==sealed('eyes.bin',job)
np.array(eyes,dtype='<f4').tofile(ev/'eyes.bin')
out=dict(base=base,labels=labels,cases={})
for mode,code,subset in [('recurrence',recur,failed),('sampler',wider(orig),failed),('both',wider(recur),list(range(len(labels))))]:
    (ev/(mode+'.metal')).write_text(code)
    with (ev/(mode+'.log')).open('w') as log:
        subprocess.run([work/'probe',ev,work,str(len(eyes)),mode,*map(str,subset)],stderr=log,stdout=log,check=True,env=dict(os.environ,MTL_DEBUG_LAYER='1'))
    rec=out['cases'][mode]={}
    for i in subset:
        g,k,n=labels[i]
        y=np.fromfile(ev/(mode+'-'+str(i)),'<f4')
        ref=np.fromfile(work/f't{i}','<f8')
        assert len(y)==len(ref)==n and np.isfinite(y).all()
        err=abs(y-ref);j=err.argmax()
        rec[i]=dict(n=n,over=int((err>1e-4).sum()),peak=float(err[j]),idx=int(j))
    print(mode,[(i,rec[i]['over'],rec[i]['peak']) for i in subset if i in failed or rec[i]['over']],flush=True)
(ev/'result.json').write_text(json.dumps(out,indent=1,allow_nan=False)+'\n')
