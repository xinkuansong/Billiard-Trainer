"""Separate texture storage and interpolation on the one unresolved case."""
from sources import here,Path,sealed,json
import os,shutil,sys,subprocess
import numpy as np
ev=Path(os.environ['QIUJI_TEST_EVIDENCE']);work=Path(os.environ['QIUJI_TEST_WORK'])
sys.path.insert(0,str(here/'light'))
import surface15 as src
prior='711fa3b7875140018bdf672761b26499'
for name in ['eyes.bin','range.bin','index.bin','row.bin','value.bin']:
    (ev/name).write_bytes(sealed(name,prior))
shutil.copyfile(here/'precision.py',ev/'precision.py')
swift=sealed('axis.swift',prior).decode().replace('pixelFormat:.rgba16Float','pixelFormat:CommandLine.arguments[4]=="manual" ? .rgba16Float:.rgba32Float')
(ev/'precision.swift').write_text(swift)
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'swiftcache',ev/'precision.swift','-o',work/'probe'],stderr=log,check=True)
old=sealed('both.metal',prior).decode()
f32=old.replace('texture2d_array<half,access::write>','texture2d_array<float,access::write>').replace('grid.write(half4(a),','grid.write(a,')
def manual(s):
    return s.replace('texture2d_array<float> grid','texture2d_array<float,access::read> grid').replace(
       'for(uint k=0;k<5;k++) t+=dot(float4(grid.sample(s,uv,k,level(0.f))),a[k]);','''float2 b=clamp(screen15(p.xz,eye)*float2(64,32),float2(0),float2(64,32));
    uint2 c=min(uint2(b),uint2(63,31));float2 z15=b-float2(c);
    for(uint k=0;k<5;k++){
        float4 q0=mix(grid.read(c,k),grid.read(c+uint2(1,0),k),z15.x);
        float4 q1=mix(grid.read(c+uint2(0,1),k),grid.read(c+uint2(1,1),k),z15.x);
        t+=dot(mix(q0,q1,z15.y),a[k]);
    }''')
labels=json.loads(sealed('result.json',prior))['labels']
def inputs():
    yield from src.inputs()
    for i,eye in enumerate(np.fromfile(ev/'eyes.bin','<f4').reshape(-1,4)[44:,:3]):
        original=[[0,.885,.32],[0,.93,-.47],[0,1.02,.22],[1e-5,.96,0],[-1e-5,.97,.37],[.12,.89,0],[-.55,.918,.25],[1.75,1.075,-.7]][i]
        assert np.array_equal(eye,np.array(original,'f'))
        e=np.array(original)
        yield 'fresh',str(i),e,src.stress(e,617883+i)
for i,(g,k,eye,x) in enumerate(inputs()):
    assert labels[i]==[g,k,len(x)]
    x.astype('<f4').tofile(work/f'x{i}')
    src.truth(x,src.L8).tofile(work/f't{i}')
out={}
for mode,shader in [('manual',manual(old)),('full',f32),('exact',manual(f32))]:
    (ev/(mode+'.metal')).write_text(shader)
    if mode=='exact' and out['full']['28']['over']==0:continue
    rec=out[mode]={}
    with (ev/(mode+'.log')).open('w') as log:
        for subset in [[28],[i for i in range(len(labels))if i!=28]]:
            subprocess.run([work/'probe',ev,work,str(len(labels)),mode,*map(str,subset)],stderr=log,stdout=log,check=True,env=dict(os.environ,MTL_DEBUG_LAYER='1'))
            for i in subset:
                y=np.fromfile(ev/(mode+'-'+str(i)),'<f4')
                expected=np.fromfile(work/f't{i}','<f8')
                assert len(y)==len(expected) and np.isfinite(y).all()
                err=abs(y-expected)
                rec[str(i)]=dict(n=len(y),over=int((err>1e-4).sum()),peak=float(err.max()))
            if rec['28']['over'] or mode=='exact':break
    print(mode,len(rec),sum(x['over'] for x in rec.values()),max(x['peak'] for x in rec.values()),flush=True)
(ev/'result.json').write_text(json.dumps(out,indent=1,allow_nan=False)+'\n')
