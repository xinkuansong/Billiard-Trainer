"""Check conservative central region at final material output on one SceneKit scene."""
import probe
from probe import (shutil, digest, read, here, os, np, once, Path, build, check, wait,
                   subprocess, archive, stroke, frame, rebuild, ref, vfov)
from stage import w, matrix, c

def variants():
    v=probe.sources()
    for name in ['M','C']:
        g=once(v[name],'abs(contactWorld.x)<1.26f && abs(contactWorld.z)<.625f',
                       'abs(contactWorld.x)<1.18f && abs(contactWorld.z)<.55f')
        g=once(g,'cachedHold.w==.625f) {','cachedHold.w==.625f) {\n    _surface.emission.a=0.625f;')
        v[name]=g
    return v

def swift():
    s=probe.prepare()
    s=once(s,r'mods[.fragment] = "#pragma body\n_output.color=float4(_surface.emission.rgb,0.625f);"',
           r'mods[.fragment] = fragment + "\n_output.color.a=0.625f;"')
    a=s.index('    var fixtures = ')
    b=s.index('    var hashes = ',a)
    s=s[:a]+r'''    let consumer = try Fixture("W30")
    try place(consumer,true)
    let material = consumer.scene.mats[0]
    material.setValue(SCNMaterialProperty(contents:sheet),forKey:"heldLight")
    let inputs = try Dictionary(uniqueKeysWithValues:names.map{ ($0,try variant("W30",$0)) })
    let original = material.shaderModifiers ?? [:]
    func select(_ name:String) -> Fixture {
        var modifiers = original
        modifiers[.surface] = inputs[name]!
        modifiers[.fragment] = (name=="C" || name=="M") ?
            fragment + "\nif(_surface.emission.a==0.625f) { _output.color.rgb=_surface.emission.rgb; }" : fragment
        material.shaderModifiers = modifiers
        SCNTransaction.flush()
        return consumer
    }
    for tag in names {
        _ = try select(tag).target.batch(5)
    }
'''+s[b:]
    s=s.replace("let f = fixtures[tag]!","let f = select(tag)")
    s=once(s,'let rows = try f.target.batch(6)','let rows = try f.target.batch(6)')
    return s

def settings():
    # A reprojection guard is not implemented. Explicitly regenerate for EACH static input.
    origin=np.asarray(ref,'<u4').view('<f4').reshape(4,4).T
    a=frame(stroke[0])
    yield 'base',origin,a
    offset=origin.copy()
    offset[:3,3]+=[.031,.021,-.048]
    later=min(w,key=lambda r:abs(r['start']-c-1.47))
    yield 'holdout',offset,frame(later)

ev,work=(Path(os.environ['QIUJI_TEST_'+k]) for k in ['EVIDENCE','WORK'])
initial=Path('output/local-test-runs/769485fb6b6a497bbbcfa9c13805ce92')
for f in ('center.py','probe.py','stage.py','experiment.swift','PLAN.md','CENTER.md'):
    shutil.copyfile(here/f,ev/f)
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
assert digest(pkg/'assets/table.usdz')==read(archive.parent/'lamps/materials.json')['model']
(ev/'main.swift').write_text(swift())
build(ev,work)
for stage in ('check','time'):
    cases=list(settings())
    if stage=='time':
        wait(ev,'central')
        cases=cases[:1]
    for label,pose,fixture in cases:
        out=ev/(label+'-'+stage)
        out.mkdir()
        for name,h in read(initial/'run.json')['evidence_sha256'].items():
            if name.endswith('.bin') and name not in ['pose.bin','rack.bin']:
                f=initial/'evidence'/name
                assert digest(f)==h
                shutil.copyfile(f,out/name)
        for tag,source in variants().items():
            (out/('W30-'+tag+'.surface')).write_text(source)
        rebuild(fixture)['full'].astype('<f4').tofile(out/'rack.bin')
        np.r_[pose.T.flatten(),[vfov,0,0,0]].astype('<f4').tofile(out/'pose.bin')
        with (out/'run.log').open('w') as log:
            subprocess.run([work/'main',pkg,out,'1640','180',stage,work,'W30'],check=True,timeout=225,
                       env=dict(os.environ,MTL_DEBUG_LAYER=str(int(stage=='check'))),stdout=log,stderr=log)
        print(label,stage,flush=True)
        if not check(out,work):
            print("Rejected before further tests. No speed claim.",flush=True)
            break
    else:
        continue
    break
