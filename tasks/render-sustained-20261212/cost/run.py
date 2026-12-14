"""Cost isolation on the exact prior dedicated draw. Run via local_test_lifecycle."""
from pathlib import Path
import sys,time,random
from variants import routes
here=Path(__file__).resolve().parent
root=here.parent/'third'
driver=(root/'C.py').read_text()
exec(driver[driver.index("here=root.parent"):driver.index("rows=np.loadtxt")])
here=root.parent/'cost'
prior=Path('output/local-test-runs/2abf29c5926d49dda7a91b733d30e4a4')
for name in ['run.py','variants.py','probe.swift','PLAN.md']:shutil.copyfile(here/name,ev/name)
variants=routes(frozen('forward.metal'))
for k,source in variants.items():(ev/(k+'.metal')).write_text(source)
names=list(variants)
other=[k for k in names if k not in ['zones','f15']]+['empty','discard']
rng=random.Random(351213)
orders=[]
for i in range(4):
    rng.shuffle(other)
    sequence=['f15','f15']
    for start in range(0,len(other),7):
        sequence+=other[start:start+7]+['f15']
    orders.extend([sequence,sequence[::-1]])
(ev/'orders.json').write_text(json.dumps(orders))
s=frozen('main.swift')
s=s[:s.index('        var rows=[[String:Any]](),hashes=')]+(ev/'probe.swift').read_text()+'\n'+s[s.index('do {try experiment()}'):]
def change(a,b):
    global s
    assert s.count(a)==1,a
    s=s.replace(a,b)
change('let lib=try d.makeLibrary(source:String(contentsOf:ev.appendingPathComponent("forward.metal")','''let order=try JSONDecoder().decode([[String]].self,from:Data(contentsOf:ev.appendingPathComponent("orders.json")))
var pipes=[String:MTLRenderPipelineState]()
for name in '''+json.dumps(names)+''' {
let lib=try d.makeLibrary(source:String(contentsOf:ev.appendingPathComponent(name+".metal")''')
change('let pipe=try d.makeRenderPipelineState(descriptor:pd)','pipes[name]=try d.makeRenderPipelineState(descriptor:pd)\n}')
change('let raw=try read("camera"), balls=try read("balls")','let raw=try read("camera")')
change('["base","turn","low","high"]','["base","turn","low","high","rack"]')
change('    for pose in cases {','''    for pose in cases {
        let balls=ballsAt(pose=="rack" ? 8:0).withUnsafeBytes{Data($0)}
        var current="f15"''')
change('            let e=cb.makeRenderCommandEncoder(descriptor:desc)!','''            if current=="discard" {desc.colorAttachments[0].resolveTexture=nil;desc.colorAttachments[0].storeAction = .dontCare}
            let e=cb.makeRenderCommandEncoder(descriptor:desc)!
            if current=="empty" {e.endEncoding();return}
            let pipe=pipes[current=="discard" ? "f15":current]!''')
(ev/'main.swift').write_text(s)
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'native'],stderr=log,check=True)
def utilization():
    rows=subprocess.check_output(['ps','-A','-o','pcpu=,comm='],text=True).splitlines()
    vals=[(float(x.split()[0]),x.split(None,1)[1]) for x in rows]
    return [sum(v for v,_ in vals),sum('swift-frontend' in p and v>10 for v,p in vals)]
history=[]
images={}
for stage in ['validate','time']:
    if stage=='time':
        for _ in range(50):
            history.append(utilization())
            (ev/'cpu.json').write_text(json.dumps(history))
            if len(history)>=3 and all(n==0 and v<450 for v,n in history[-3:]):break
            time.sleep(3)
        else:raise RuntimeError('No quiet window')
    with (ev/(stage+'.log')).open('w') as log:
        subprocess.run([work/'native',pkg,ev,'2360','480',stage,work],check=True,stderr=log,env=dict(os.environ,MTL_DEBUG_LAYER='1' if stage=='validate' else '0'))
    if stage=='validate':
        log=(ev/'validate.log').read_text().lower()
        assert 'validation enabled' in log and 'error:' not in log
    else:
        history.append(utilization());(ev/'cpu.json').write_text(json.dumps(history))
    for pose in (['base'] if stage=='validate' else ['base','turn','low','high','rack']):
        item=json.loads((ev/(pose+'-'+stage+'.json')).read_bytes())
        if pose!='rack':assert item['images']['f15']==json.loads(frozen('time-images.json'))[pose]['metal'],pose
        def pixels(k):
            data=(work/(pose+'-'+k+'.rgba')).read_bytes()
            assert sha(data)==item['images'][k]
            arr=np.frombuffer(data,'<f2').reshape(1640,2360,4)[:,:,:3].astype('f4')
            assert np.isfinite(arr).all()
            return arr
        diff=abs(pixels('f15')-pixels('scalar')).max(2)
        z=pixels('zones')
        assert ((z>=0)&(z<=1)).all() and (z[:,:,0]>=z[:,:,1]).all() and (z[:,:,1]>=z[:,:,2]).all()
        zones=(z*4).astype('u1')
        assert np.array_equal(z,zones*.25)
        np.savez_compressed(ev/(pose+'-zones.npz'),counts=zones)
        images[pose]=dict(samples=zones.sum((0,1)).tolist(),peak=float(diff.max()),changed=int((diff>0).sum()),above001=int((diff>.001).sum()),same=[k for k,h in item['images'].items() if h==item['images']['f15']])
        print(pose,images[pose],flush=True)
(ev/'images.json').write_text(json.dumps(images,indent=2))
