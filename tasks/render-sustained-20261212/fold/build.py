"""Factor a frozen full response table and build a paired attachment experiment."""
from pathlib import Path
import hashlib,json,os,shutil,subprocess
import numpy as np
import sys
flat=sys.argv[1:]==["flat"]
if not __debug__:raise RuntimeError('assertions required')
here=Path(__file__).resolve().parent
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
old=Path('output/local-test-runs/8243e7922fa146b49766ebb7c5f5c5dc/evidence')
print(ev,flush=True)
hashes=json.loads((old.parent/'run.json').read_bytes())['evidence_sha256']
def load(k):
    b=(old/k).read_bytes()
    assert hashlib.sha256(b).hexdigest()==hashes[k],k
    return b
def one(s,orig,new):
    assert s.count(orig)==1,orig
    return s.replace(orig,new)
for k in ['build.py','fold.metal','motion.swift','PLAN.md']:shutil.copyfile(here/k,ev/k)
assert hashlib.sha256((pkg/'assets/table.usdz').read_bytes()).hexdigest()==json.loads((here.parent/'lamps/materials.json').read_bytes())['model']
for k in ['plane.bin','response.bin','balls.bin','camera.bin','W30-joint.surface']:
    (ev/k).write_bytes(load(k))
for seq in ['yaw','roll','spread','fade','edge','high','empty']:
    k='W30-'+seq+'.json'
    (ev/k).write_bytes(load(k))
a=np.frombuffer(load('response.bin'),'<f2').reshape(2,17,17,32,33,4)
fold=a[:,:,:,:9].copy()
fold.tofile(ev/'fold.bin')
diff=[]
for i in range(32):
    sx=-1 if 8<i<24 else 1
    sz=-1 if i>16 else 1
    j=min(i,32-i)
    j=min(j,16-j)
    rebuilt=fold[:,:,::sz,j,::sx,:].astype('f4')*np.array([1,sx,sz,1],'f4')
    diff.append(np.abs(a[:,:,:,i].astype('f4')-rebuilt))
errors=np.stack(diff)
audit=dict(entries=a.size//4,changed=int(np.count_nonzero(errors)),peak=float(errors.max()),
           before=a.nbytes,after=fold.nbytes)
print(audit,flush=True)
(ev/'audit.json').write_text(json.dumps(audit))
assert errors.max()<=2e-6
if flat:shutil.copyfile(here/'flat.metal',ev/'flat.metal')
orig=load('W30-joint.surface').decode()
s=one(orig,'texture2d<float> clothResponse;', 'texture3d<float> clothFold;')
s=s[:s.index('// The preceding branch')]+(here/('flat.metal' if flat else 'fold.metal')).read_text()+s[s.index('S=float3(1.0,0.985,0.96)*(red/0.35);'):]
if flat:s=one(s,'texture3d<float> clothFold;', 'texture2d<float> clothFold;')
(ev/'W30-fold.surface').write_text(s)
s=load('main.swift').decode()
# HDR CompositePass resolves into the single-sample target. Do not leave
# the original 4x stencil attached to this no-stencil composite pipeline.
s=one(s,'        p.stencilAttachment.texture=depth; p.stencilAttachment.loadAction = .clear; p.stencilAttachment.storeAction = .dontCare; p.stencilAttachment.clearStencil=0','')
s=one(s,'_ height: Int) throws {','_ height: Int, transient:Bool=false) throws {')
s=one(s,'        msaa=try unwrap','''        d.usage = .renderTarget
        d.storageMode = transient ? .memoryless : .private
        let allocBefore=device.currentAllocatedSize
        msaa=try unwrap''')
s=one(s,'        staging=try unwrap','''        let delta=device.currentAllocatedSize-allocBefore
        try need(msaa.storageMode==d.storageMode && depth.storageMode==d.storageMode,"attachment mode")
        try write(["allocatedDelta":delta,"color":msaa.allocatedSize,"depthStencil":depth.allocatedSize,
            "mode":msaa.storageMode.rawValue,"resolved":color.allocatedSize],transient ? "transient.json":"private.json")
        staging=try unwrap''')
s=one(s,'msaa.allocatedSize > 0 && depth.allocatedSize > 0','(transient || (msaa.allocatedSize > 0 && depth.allocatedSize > 0))')
s=one(s,'    "clothResponse":load','    "clothFold":load(output.appendingPathComponent("fold.bin"),.rgba16Float,297,17,34),\n    "clothResponse":load')
s=one(s,'["base","joint","mark","lut"]','["joint","fold"]')
s=one(s,'where sources[1].contains(key)','where sources[1].contains(key) || sources[0].contains(key)')
s=s[:s.index('func gather(')]+(here/'motion.swift').read_text()+s[s.index('final class AngleTrainingScene {'):]
if flat:
    s=one(s,'297,17,34','297,578,1')
    s=one(s,'return ["M","X"].contains(k) ? transient:f.target','return transient')
    s=one(s,'["J","F","X","M","J"]','["J","F","J"]')
    s=one(s,'["J","F","M","X"]','["J","F"]')
    s=one(s,'["JJ","JFXM","FMJX","MXFJ","XJMF","JJ","XJMF","MXFJ","FMJX","JFXM","JJ"]',
            '["JJ","JF","FJ","FJ","JF","JJ","FJ","JF","JF","FJ","JJ"]')
(ev/'main.swift').write_text(s)
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'scene'],stderr=log,check=True)
for stage in ['validate','time']:
    env=dict(os.environ,MTL_DEBUG_LAYER='1' if stage=='validate' else '0')
    with (ev/(stage+'.log')).open('w') as log:
        subprocess.run([work/'scene',pkg,ev,'2360','360',stage,work],env=env,stderr=log,check=True)
    if stage=='validate':
        text=(ev/'validate.log').read_text().lower()
        assert 'validation enabled' in text and 'error:' not in text,text[-600:]
