"""Explain the failed HDR equality check. No speed comparisons."""
from probe import (here, os, Path, shutil, subprocess, np, json, digest, read, once,
                   prepare, build, sources, archive, stroke, frame, rebuild, ref, vfov)
from stage import matrix

ev,work = (Path(os.environ['QIUJI_TEST_'+k]) for k in ['EVIDENCE','WORK'])
initial = Path('output/local-test-runs/769485fb6b6a497bbbcfa9c13805ce92')
for f in ('isolate.py','probe.py','stage.py','experiment.swift','PLAN.md'):
    shutil.copyfile(here/f,ev/f)
for name,h in read(initial/'run.json')['evidence_sha256'].items():
    if name.endswith('.bin') or name in ['W30-C.surface','W30-W.surface','main.swift']:
        f = initial/'evidence'/name
        assert digest(f)==h
        if name.endswith('.bin'):
            shutil.copyfile(f,ev/name)
        else:
            assert (sources()['W' if name=='W30-W.surface' else 'C'] if name.endswith('surface') else prepare())==f.read_text()
pkg = Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
assert digest(pkg/'assets/table.usdz')==read(archive.parent/'lamps/materials.json')['model']

variants = sources()
end = '_surface.diffuse.rgb=float3(0.0);'
variants['H'] = once(variants['W'],end,'_surface.emission.rgb=float3(half3(_surface.emission.rgb));\n'+end)
variants['Q'] = once(variants['C'],'_surface.emission.rgb=cachedHold.rgb;',
                     '_surface.emission.rgb=cachedHold.rgb; _surface.emission.a=0.625f;')
for tag,src in variants.items():
    (ev/('W30-'+tag+'.surface')).write_text(src)
swift = prepare()
swift = once(swift,'    let names = ["W","N","C","M"]',r'''    let alternate = try Fixture("W30")
    alternate.scene.camera.wantsHDR = false
    install(alternate.scene,source)
    let other = alternate.scene.mats[0]
    var outputMods = other.shaderModifiers!
    outputMods[.fragment] = fragment + "\n_output.color.a=0.625f;"
    other.shaderModifiers = outputMods
    try place(alternate,false)
    _ = try alternate.target.batch(3)
    let names = ["W","N","C","M","H","Q"]''')
swift = once(swift,'tag == "C" || tag == "M"','tag == "C" || tag == "M" || tag == "Q"')
swift = once(swift,'SCNMaterialProperty(contents:sheet)','SCNMaterialProperty(contents:tag == "Q" ? alternate.target.color : sheet)')
swift = once(swift,'        try place(f,true)',r'''        if tag == "Q" {
            let m = f.scene.mats[0]
            var changed = m.shaderModifiers!
            changed[.fragment] = fragment + "\nif(_surface.emission.a==0.625f) { _output.color.rgb=_surface.emission.rgb; }"
            m.shaderModifiers = changed
        }
        try place(f,true)''')
(ev/'main.swift').write_text(swift)
build(ev,work)
with (ev/'check.log').open('w') as log:
    subprocess.run([work/'main',pkg,ev,'1640','180','check',work,'W30'],check=True,timeout=225,
                   env=dict(os.environ,MTL_DEBUG_LAYER='1'),stdout=log,stderr=log)
images = {}
for name,h in read(ev/'hashes.json').items():
    p = work/(name+'.raw')
    assert digest(p)==h
    images[name]=np.memmap(p,'<f2','r').reshape(2360,1640,4)
baseline=images['W']
assert np.array_equal(baseline,images['N'])
# Check whether large changes lie near ball silhouettes in this camera.
cam = matrix(ref)[0]
xyz = matrix(stroke[0]['poses'][:16])[:,:3,3]
centers=(xyz-cam[:3,3]) @ cam[:3,:3]
f = 1180/np.tan(np.radians(vfov)/2)
def distance_to_edge(y,x):
    rays=np.column_stack([(x+.5-820)/f,(1180-y-.5)/f,-np.ones(len(x))])
    rays/=np.linalg.norm(rays,axis=1,keepdims=True)
    distances=[]
    for center in centers:
        along=np.sum(center*rays,axis=1)
        d=np.linalg.norm(center-rays*along[:,None],axis=1)
        distances.append(abs(d-.028575)*f/along)
    return np.min(distances,axis=0)
def compare(trial,ref):
    d=np.max(np.abs(images[trial].astype('f')-images[ref]),axis=2)
    assert np.isfinite(d).all()
    y,x=np.where(d>1/255)
    out=dict(changed=int((d>0).sum()),large=len(y),peak=float(d.max()),p99=float(np.quantile(d,.99)))
    if 0<len(y)<50000:
        ds=distance_to_edge(y,x)
        out.update(nearBallEdge=int((ds<2).sum()), edgeMedian=float(np.median(ds)))
        np.savez_compressed(ev/(trial+ref+'.npz'),y=y,x=x,first=images[ref][y,x],second=images[trial][y,x])
    return out
audit = {pair:compare(*pair) for pair in ('CW','HW','CH','QW','MW')}
print(audit,flush=True)
(ev/'compare.json').write_text(json.dumps(audit,indent=2))
assert audit['CW']['changed']==read(initial/'evidence/compare.json')['C']['changed']
