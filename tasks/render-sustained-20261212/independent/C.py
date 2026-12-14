"""Replay W27 geometry and texture bindings under W30 direct light. No SceneKit."""
from pathlib import Path
import os, numpy as np, hashlib, subprocess, json, shutil
from PIL import Image
here=Path(__file__).resolve().parent
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
if not __debug__:raise RuntimeError('assertions required')
for k in ('C.metal','C.py','C.swift','PLAN.md'):shutil.copyfile(here/k,ev/k)
def sha(x):return hashlib.sha256(x).hexdigest()
prev=Path('output/local-test-runs/245706cf640e49adb31cd0e3018c0934')
def sealed(k):
    data=(prev/'evidence'/k).read_bytes()
    assert sha(data)==json.loads((prev/'run.json').read_bytes())['evidence_sha256'][k]
    return data
exec((here.parent/'w27/map_capture.py').read_text().split('passes=[')[0])
geom=b''
for k,stride in zip(range(400,405),(12,12,8,16,4)):
    data=block(f'MTLBuffer-{k}-0'.encode())[:stride*(58830 if k==404 else 39102)]
    geom+=data
    (work/str(k)).write_bytes(data)
assert sha(geom)=='b0bd05041f37b18c9df057d30ba975d063c4977684333d50acabaf2f40208001'
for k in (675,747):
    data=block(f'MTLBuffer-{k}-1'.encode())
    cam=data[3328:3584]+data[4160:4288]
    assert sha(cam)=='992f14220087a4b4c88c1d52bead001a35707130081f925709e695759e3f2255'
v,inv,p,vp,m,mv=np.frombuffer(cam,'<f4').reshape(6,4,4).transpose(0,2,1).astype(float)
assert max(abs(v@m-mv).max(),abs(p@v-vp).max())<1e-6
pt=m@np.r_[np.frombuffer(geom,'<f4',3),1.]
clip=vp@pt
xy=(clip[:2]/clip[3]*[1,-1]+1)*[1180,820]
assert np.max(abs(xy-[63.34406,629.92059]))<.001
(work/'camera').write_bytes(cam)
balls=sealed('balls.bin')
assert np.frombuffer(balls,'<f4').reshape(16,4)[0,3]>0
(work/'balls').write_bytes(balls)
for k in (142,139,136):
    for j in range(1 if k==136 else 12):
        key=f'MTLTexture-{k}-0-mipmap{j}-slice0'
        path=trace/key
        data=read(path) if path.is_file() else block(key.encode())
        assert data[:8]==b'erutpac\0'
        size=(128*64 if k==136 else (2048>>j)**2)*4
        (work/f'{k}-{j}').write_bytes(data[256:256+size])
w=sealed('W30-W.surface').decode()
head=w[w.index('float3 v62EmitterCenter'):w.index('#pragma body')]
body=w[w.index('float contactVisibility = 1.0;'):w.index('_surface.diffuse.rgb=float3(0.0);')]
body=body.replace('float3 n=normalize((scn_frame.inverseViewTransform*float4(_surface.normal,0.0)).xyz);','')
body=body.replace('normalize((scn_frame.inverseViewTransform*float4(_surface.geometryNormal,0.0)).xyz)','ng')
for a,b in [('scn_frame.inverseViewTransform[3].xyz','eye'),('_surface.roughness','rough'),('_surface.diffuse.rgb','pigment'),('_surface.ambientOcclusion','ao'),('_surface.multiply.rgb','tint'),('_surface.emission.rgb','float3 rgb')]:
    body=body.replace(a,b)
assert '_surface' not in body and 'scn_frame' not in body
(ev/'forward.metal').write_text((here/'C.metal').read_text().replace('// SOURCE',head).replace('// BODY',body))
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'C.swift','-o',work/'draw'],stderr=log,check=True)
with (ev/'validate.log').open('w') as log:
    subprocess.run([work/'draw',ev,work],env=dict(os.environ,MTL_DEBUG_LAYER='1'),stderr=log,check=True)
assert 'validation enabled' in (ev/'validate.log').read_text().lower()
out=dict(geometry=sha(geom),camera=sha(cam),p=pt.tolist(),xy=xy.tolist(),balls=sha(balls),frames={},data={f.name:sha(f.read_bytes()) for f in work.glob('1*-*') if f.is_file()})
for key in ['base','flat','rough','off','roll','yaw','restore']:
    raw=(work/(key+'.rgba')).read_bytes()
    pix=np.frombuffer(raw,'<f2').reshape(1640,2360,4).astype('f4')
    assert np.isfinite(pix).all()
    if key=='base':
        base=pix
        rgb=np.clip(base[:,:,:3],0,1)
        Image.fromarray(np.rint(255*np.where(rgb<=.0031308,12.92*rgb,1.055*rgb**(1/2.4)-.055)).astype('u1')).resize((944,656),Image.Resampling.LANCZOS).save(ev/'C.png')
    diff=abs(pix-base)
    count=int((diff[:,:,:3].max(2)>0).sum())
    assert (count==0)==(key in ('base','restore'))
    out['frames'][key]=dict(sha=sha(raw),changed=count,coverage=int((pix[:,:,3]>0).sum()),alpha=int((diff[:,:,3]>0).sum()),peak=float(diff[:,:,:3].max()))
(ev/'C.json').write_text(json.dumps(out,indent=2)+'\n')
print(out['frames'])
