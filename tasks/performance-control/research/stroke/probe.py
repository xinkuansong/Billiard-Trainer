"""Run in the local test lifecycle. No app code, device or simulator access."""
import json
import os
from pathlib import Path
import shutil
import statistics
import subprocess
import sys
import numpy as np

from stage import here, vfov, ref, frame, stroke, rebuild, digest, read, archive
sys.path.insert(0,str(archive.parent/'cloth'))
from make import driver, sealed, table, once, wait, build


def sources():
    base = sealed('W30-W.surface',table).decode()
    assert read(archive/'w65.json')['referenceSHA256'] == __import__('hashlib').sha256(base.encode()).hexdigest()
    first = base.index('float3 p=contactWorld;')
    last = base.index('_surface.diffuse.rgb=float3(0.0);',first)
    start = once(base[:first],'texture2d<float> bakedRailAO;','texture2d<float> bakedRailAO;\ntexture2d<float> heldLight;')
    guard = '''float4 cHold=scn_frame.projectionTransform*float4(_surface.position.xyz,1.f);
float2 uvHold=(cHold.xy/cHold.w*float2(.5f,-.5f)+.5f)*float2(heldLight.get_width(),heldLight.get_height());
float4 cachedHold=heldLight.read(uint2(uvHold));
if(abs(contactWorld.y-.8f)<.00002f && abs(contactWorld.x)<1.26f && abs(contactWorld.z)<.625f && cachedHold.w==.625f) {
    _surface.emission.rgb=RESPONSE;
} else {
'''
    result = dict(W=base,N=base)
    for key,response in [('C','cachedHold.rgb'),('M','float3(1,0,1)')]:
        result[key] = start+guard.replace('RESPONSE',response)+base[first:last]+'\n}\n'+base[last:]
    return result


def prepare():
    swift = driver()
    swift = once(swift, 'height = 1640\nprecondition(width==2360', 'height = 2360\nprecondition(width==1640')
    i = swift.index('func experiment() throws {')
    j = swift.index('do {try experiment()}',i)
    return swift[:i]+(here/'experiment.swift').read_text()+'\n'+swift[j:]


def check(ev,work):
    images = {}
    for tag,h in read(ev/'hashes.json').items():
        p = work/(tag+'.raw')
        assert digest(p)==h
        images[tag] = np.memmap(p,'<f2','r').reshape(2360,1640,4)
    a = images['W']
    assert np.array_equal(a,images['N'])
    counts = {}
    for tag in ('M','C'):
        d = np.max(np.abs(a.astype('f')-images[tag]),axis=2)
        assert np.isfinite(d).all()
        y,x = np.unravel_index(d.argmax(),d.shape)
        counts[tag] = dict(changed=int((d>0).sum()), over1of255=int((d>1/255).sum()),
                peak=float(d.max()),xy=[int(x),int(y)],a=a[y,x].tolist(),b=images[tag][y,x].tolist())
        if tag=='C':
            idx = np.flatnonzero(d>0)
            if 0<len(idx)<500000:
                np.savez_compressed(ev/'changes.npz',indices=idx,original=a.reshape(-1,4)[idx],trial=images[tag].reshape(-1,4)[idx])
    (ev/'compare.json').write_text(json.dumps(counts,indent=2))
    print(counts,flush=True)
    assert counts['M']['changed']>100000
    return counts['C']['changed']==0


def run():
    ev,work = (Path(os.environ['QIUJI_TEST_'+key]) for key in ['EVIDENCE','WORK'])
    for f in ('stage.py','stage.json','probe.py','experiment.swift','PLAN.md'):
        shutil.copyfile(here/f, ev/f)
    pkg = Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
    assert digest(pkg/'assets/table.usdz')==read(archive.parent/'lamps/materials.json')['model']
    for f in ['slots.bin','camera.bin','balls.bin','fold.bin','plane.bin','response.bin','joint14.bin']:
        (ev/f).write_bytes(sealed(f,table))
    for key,source in sources().items():
        (ev/('W30-'+key+'.surface')).write_text(source)
    (ev/'main.swift').write_text(prepare())
    rebuild(frame(stroke[0]))['full'].astype('<f4').tofile(ev/'rack.bin')
    np.r_[np.array(ref,'<u4').view('<f4'),[vfov,0,0,0]].astype('<f4').tofile(ev/'pose.bin')
    build(ev,work)
    for mode in ('check','time'):
        if mode=='time':
            wait(ev,'control-stroke')
        with (ev/(mode+'.log')).open('w') as log:
            subprocess.run([work/'main',pkg,ev,'1640','180',mode,work,'W30'],stdout=log,stderr=log,
                timeout=225,check=True,env=dict(os.environ,MTL_DEBUG_LAYER=str(int(mode=='check'))))
        ok = check(ev,work)
        for f in ('compare.json','setup.json','hashes.json'):
            shutil.copyfile(ev/f,ev/(mode+'-'+f))
        if not ok:
            print('Rejected on full-frame color. No performance claim.',flush=True)
            return
    print('Exact image in this fixture. Audit paired costs and first frame separately.')


if __name__=='__main__':
    run()
