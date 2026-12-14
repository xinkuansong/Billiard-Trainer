"""Check pre-quantization diffuse, specular and branch flags on archived pixel inputs."""
import json, os, sys, subprocess, shutil
from pathlib import Path
import numpy as np

if not __debug__: raise RuntimeError('checks disabled')
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'contour'))
from reference import checked,sha
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
run='e8456009243940769697f884824492dc'
for name in ['linear.py','LINEAR.md']:shutil.copyfile(here/name,ev/name)
archive=json.loads((here.parent/'products/audit.json').read_bytes())['inputs']
def read(p):
    b=Path(p).read_bytes()
    assert sha(b)==archive[str(p)]
    return b
samples=[]
lights=[]
sections={}
n=0
for key in archive:
    if not key.endswith('/samples.bin'): continue
    pixels=np.frombuffer(read(key),'<f4').reshape(-1,12).copy()
    assert np.all(pixels[:,3]==0) and np.isfinite(pixels).all()
    pixels[:,3]=len(samples)
    sections[Path(key).parent.name]=(n,n+len(pixels))
    samples.append(pixels)
    slots=read(Path(key).with_name('balls.bin'))
    assert len(slots)==256
    lights.append(slots)
    n+=len(pixels)
assert len(samples)==5 and n==516599
data=np.concatenate(samples)
data.tofile(work/'fixed.bin')
(work/'slots.bin').write_bytes(b''.join(lights))
for arm in 'WTS':
    s=checked(run,'W30-'+arm+'.surface').decode()
    fn=s[s.index('float3 v62EmitterCenter'):s.index('#pragma body')]
    body=s[s.index('float3 p=contactWorld;'):s.index('// v64ClothNap:')]
    body=body.replace('contactWorld','pos.xyz').replace('normalize((scn_frame.inverseViewTransform*float4(_surface.normal,0.0)).xyz)','normalize(input[3*i+1].xyz)').replace('normalize(scn_frame.inverseViewTransform[3].xyz-p)','normalize(input[3*i+2].xyz)').replace('_surface.roughness','input[3*i+2].w')
    assert '_surface' not in body and 'scn_frame' not in body
    aliases=''.join(f'float4 contactBall{j}=contactUniforms.contactBalls[{j}];\n' for j in range(16))
    code='''#include <metal_stdlib>
using namespace metal;
struct Payload { float4 contactBalls[16]; };
'''+fn+'''
kernel void irradiance(device const float4 *input [[buffer(0)]], device float4 *out [[buffer(1)]],
                       constant Payload *slots [[buffer(2)]], uint i [[thread_position_in_grid]]) {
    float4 pos=input[3*i];
    constant Payload &contactUniforms=slots[int(pos.w)];
'''+aliases+body+'''
    out[2*i]=float4(E,float(shadowPossible));
    out[2*i+1]=float4(S,float(diagnosticGlobalQuality));
}
'''
    (ev/(arm+'.metal')).write_text(code)
swift=checked(run,'check.swift').decode()
assert '["W","L"]' in swift
swift=swift.replace('["W","L"]','["W","T","S"]').replace('data.count/32','data.count/48').replace('data.count==32*n','data.count==48*n')
swift=swift.replace('length:4*n','length:32*n').replace('count:n*4','count:n*32')
swift=swift.replace('for fast in','''let slots=try Data(contentsOf:work.appendingPathComponent("slots.bin"))
let balls=slots.withUnsafeBytes { dev.makeBuffer(bytes:$0.baseAddress!,length:$0.count,options:.storageModeShared)! }
for fast in''').replace('enc.setBuffer(input,','enc.setBuffer(balls,offset:0,index:2)\n        enc.setBuffer(input,')
(ev/'linear.swift').write_text(swift)
subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'linear.swift','-o',work/'linear'],check=True)
subprocess.run([work/'linear',ev,work],check=True)
res=dict(run=ev.parent.name,source=run,sections=sections,input=sha(data.tobytes()),slots=sha(b''.join(lights)))
for mode in ('safe','fast'):
    outputs={k:np.fromfile(work/(k+'-'+mode+'.f32'),'<f4').reshape(n,2,4) for k in 'WTS'}
    m=res[mode]={}
    flags=outputs['W'][:,:,3]
    assert np.isin(flags,[0,1]).all() and np.all(flags[:,0]>=flags[:,1])
    assert np.all((flags.sum(0)>0)&(flags.sum(0)<n))
    for k,x in outputs.items():
        assert np.array_equal(flags,x[:,:,3])
        assert np.isfinite(x).all() and x.min()>=0 and np.all(x[:,:,:3].max((0,2))>0)
    m['near'],m['shadow_test']=map(int,flags.sum(0))
    for a,b in ('WS','TS'):
        err=np.abs(outputs[a][:,:,:3]-outputs[b][:,:,:3]).max(2)
        stats=m[a+b]={}
        for key,(lo,hi) in dict(sections,all=(0,n)).items():
            r=err[lo:hi]
            stats[key]=dict(peak=r.max(0).tolist(),p99=np.percentile(r,99,axis=0).tolist(),over=(r>1.e-4).sum(0).tolist())
        print(mode,a+b,stats['all'])
(ev/'linear.json').write_text(json.dumps(res,allow_nan=False,indent=2)+'\n')
assert all(max(res[m][k]['all']['peak'])<=1.e-4 for m in ('safe','fast') for k in ('WS','TS'))
