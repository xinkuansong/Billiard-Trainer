"""Single mesh direct light with identical render targets. Fixed inputs and no presentation."""
from pathlib import Path
root=Path(__file__).resolve().parent
driver=(root/'C.py').read_text()
exec(driver[:driver.index("rows=np.loadtxt")])
prior=Path('output/local-test-runs/e1212e4851b142b5a94f4ac420139f42')
for name in ['Ctime.swift','Ctime.py']:shutil.copyfile(root/name,ev/name)
s=frozen('main.swift')
sw=frozen('draw.swift')
src=frozen('forward.metal')
s=s[:s.index('func gather(')]+s[s.index('func experiment() throws'):]
s=s[:s.index('    let pose=ProcessInfo')]+(ev/'Ctime.swift').read_text()+'\n'+s[s.index('do {try experiment()}'):]
s=s.replace('transient:false','transient:true').replace('d.usage = [.renderTarget,.shaderRead]\n        d.storageMode = transient','d.usage = .renderTarget\n        d.storageMode = transient').replace('.storeAndMultisampleResolve','.multisampleResolve')
s=s.replace('    func frame() throws','    var external:((MTLCommandBuffer,MTLRenderPassDescriptor)->Void)?\n    func frame() throws')
s=s.replace('        renderer.render(atTime:1','        if let external {external(command,p)} else {renderer.render(atTime:1').replace('passDescriptor:p)\n        let encoded','passDescriptor:p)}\n        let encoded')
assert s.count('if let external')==1 and 'passDescriptor:p)}' in s
setup=sw[sw.index('func read('):sw.index('let d=MTLCreate')]+sw[sw.index('let lib='):sw.index('let w=2360')]+sw[sw.index('let pd='):sw.index('let frame=')]+sw[sw.index('let buffers='):sw.index('let transforms=')]
setup=setup.replace('pd.depthAttachmentPixelFormat = .depth32Float;', 'pd.depthAttachmentPixelFormat = .depth32Float_stencil8;')
s=s.replace('// RESOURCES',setup)
(ev/'main.swift').write_text(s)
src=src.replace(',constant uint& path [[buffer(6)]]','').replace('constant uint& test [[buffer(3)]],','').replace(',constant uint& mode [[buffer(2)]]','')
src=src.replace('float4 clip=cam.vp*world;','constexpr uint path=2;float4 clip=cam.vp*world;').replace('if(test==4)rough=.8f;','')
src=src.replace('float3 ng=normalize(vert.ng)','constexpr uint mode=6;float3 ng=normalize(vert.ng)')
assert 'constexpr uint mode=6' in src and 'constant uint& mode' not in src
(ev/'forward.metal').write_text(src)
exec(driver[driver.index('def run(cmd'):driver.index("for name in ['main','draw']")])
run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'native'],'build.log')
baseline=json.loads(frozen('result.json'))
for stage in ['validate','time']:
    with (ev/(stage+'.log')).open('w') as log:
        subprocess.run([work/'native',pkg,ev,'2360','240',stage,work],env=dict(os.environ,MTL_DEBUG_LAYER='1' if stage=='validate' else '0'),stderr=log,check=True)
    if stage=='validate':
        log=(ev/'validate.log').read_text().lower()
        assert 'validation enabled' in log and 'error:' not in log
    result={}
    for key in (['base'] if stage=='validate' else baseline):
        a,b=[(work/(key+arm+'.rgba')).read_bytes() for arm in 'NM']
        x,y=[np.frombuffer(p,'<f2').reshape(-1,4)[:,:3].astype('f4') for p in (a,b)]
        delta=abs(x-y).max(1)
        assert np.isfinite(delta).all() and x.max()>.1 and y.max()>.1
        result[key]=dict(match=sha(a)==baseline[key]['linear-ref'],native=sha(a),metal=sha(b),over01=int((delta>.01).sum()),over05=int((delta>.05).sum()),peak=float(delta.max()))
        print(key,result[key],flush=True)
        assert delta.max()<.15 and (delta>.05).sum()<100
    (ev/(stage+'-images.json')).write_text(json.dumps(result,indent=2))
