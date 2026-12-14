"""No timing. Per-fragment dual evaluation, before colour composition, after MSAA resolve."""
from pathlib import Path
exec((Path(__file__).with_name('run.py')).read_text().split("for name in ('run.py'")[0])
prior=Path('output/local-test-runs/245f9574011f4135bcb7f4ea96fc4b7d')
shutil.copyfile(here/'probe.py',ev/'probe.py')
(ev/'build.metal').write_text(frozen('build.metal'))
names=list("TUVK")
for k in names:
    a=frozen(k+'.metal')
    a=once(a,'float3 E,S;\nif(!diagnosticGlobalQuality','float3 E,S;float val=0;\nbool use=(!diagnosticGlobalQuality')
    a=once(a,'length(eye-p)>=.5f) {','length(eye-p)>=.5f);\nbool whole=simd_all(use);if(use) {')
    a=once(a,'S=float3(1,.985f,.96f)*red;\n}else{','val=red;\n}{')
    a=a[:a.index('// v64ClothNap:')]+'''return float4(use?abs(val-S.x)*1.e5f:0.f,float(use),float(whole),2.f);
}'''
    (ev/(k+'.metal')).write_text(a)
(ev/'orders.json').write_text(json.dumps([names]))
poses=['base','low','high','rack','turn']+['yaw'+str(i) for i in range(9)]+['restore']
s=frozen('main.swift')
s=once(s,'for name in ["W", "P2", "T", "U", "V", "J", "K", "L"] {','for name in '+json.dumps(names)+' {')
s=once(s,'mode=="validate" ? ["base"]:["base","turn","low","high","rack"]',json.dumps(poses))
s=once(s,'s.eye.simdTransform=pose=="low"', 's.eye.simdTransform=pose.hasPrefix("yaw") ? State("yaw",Int(pose.dropFirst(3))!).camera : pose=="low"')
(ev/'main.swift').write_text(s)
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'native'],stderr=log,check=True)
with (ev/'validate.log').open('w') as log:
    subprocess.run([work/'native',pkg,ev,'2360','480','validate',work],check=True,stderr=log,env=dict(os.environ,MTL_DEBUG_LAYER='1'))
log=(ev/'validate.log').read_text().lower()
assert 'validation enabled' in log and 'error:' not in log
out={}
for p in poses:
    im=json.loads((ev/(p+'-validate.json')).read_bytes())['images']
    out[p]={}
    for k in names:
        b=(work/(p+'-'+k+'.rgba')).read_bytes()
        assert sha(b)==im[k]
        a=np.frombuffer(b,'<f2').reshape(1640,2360,4).astype('f')
        assert np.isfinite(a).all()
        err,eligible,whole,alpha=a.transpose(2,0,1)
        full=alpha==2
        m=full&(eligible==1)
        assert m.any() and np.all(whole<=eligible)
        e=err[m].astype(float)*1e-5
        xy=np.unravel_index(np.where(m,err,-1).argmax(),err.shape)
        out[p][k]=dict(full=int(full.sum()),eligible=int(m.sum()),whole=int((m&(whole==1)).sum()),p99=np.quantile(e,.99),peak=e.max(),over=int((e>1.e-4).sum()),xy=[int(xy[1]),int(xy[0])],allResolvedPeak=float(err.max())*1e-5)
    (ev/'probes.json').write_text(json.dumps(out,indent=1))
assert out['restore']==out['base']
assert json.loads((ev/'base-validate.json').read_bytes())['images']==json.loads((ev/'restore-validate.json').read_bytes())['images']
