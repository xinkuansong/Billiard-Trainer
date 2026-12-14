"""Only the isolated, archived draw. Start with scripts/local_test_lifecycle.py."""
from pathlib import Path
import os,json,hashlib,random,time,shutil,subprocess
from make import variants,once
here=Path(__file__).resolve().parent
root=here.parent/'third'
driver=(root/'C.py').read_text()
exec(driver[driver.index("here=root.parent"):driver.index("rows=np.loadtxt")])
here=root.parent/'moments'
prior=Path('output/local-test-runs/00ba55a52fb64fadb219d887cdfe7212')
for name in ('run.py','build.metal','lookup.metal','setup.swift','draw.swift','make.py','PLAN.md'):
    shutil.copyfile(here/name,ev/name)
arms=dict(W=frozen('W.metal'),P2=frozen('P2.metal'),**variants(frozen('P2.metal')))
for k,source in arms.items():(ev/(k+'.metal')).write_text(source)
names=list(arms)
rng=random.Random(371213)
orders=[]
for i in range(6):
    rest=names[1:];rng.shuffle(rest)
    order=['W','W']+rest[:4]+['W']+rest[4:]+['W']
    orders.extend([order,order[::-1]])
(ev/'orders.json').write_text(json.dumps(orders))
s=frozen('main.swift')
s=once(s,'for name in ["W", "F", "P2", "P4", "B", "T", "A", "G"] {','for name in '+json.dumps(names)+' {')
def add(before,extra):
    return once(s,before,extra+'\n'+before)
s=add('let raw=try read("camera")',(here/'setup.swift').read_text())
s=add('func draw(_ cb:MTLCommandBuffer','var builtReadOnly=false')
s=add('let e=cb.makeRenderCommandEncoder(descriptor:desc)!',(here/'draw.swift').read_text())
s=add('for (i,t) in textures.enumerated()','if let tex=map {e.setFragmentTexture(tex,index:3)}')
s=add('let inputHash=sha(balls)','try need(hashes["readOnly"]==hashes["R"],"read-only control")')
(ev/'main.swift').write_text(s)
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'native'],stderr=log,check=True)
def utilization():
    rows=subprocess.check_output(['ps','-A','-o','pcpu=,comm='],text=True).splitlines()
    vals=[(float(x.split()[0]),x.split(None,1)[1]) for x in rows]
    return [sum(v for v,_ in vals),sum('swift-frontend' in p and v>10 for v,p in vals)]
history=[];out={}
for stage in ['validate','time']:
    if stage=='time':
        for _ in range(120):
            history.append(utilization())
            (ev/'cpu.json').write_text(json.dumps(history))
            if len(history)>=3 and all(n==0 and v<750 for v,n in history[-3:]):break
            time.sleep(1)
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
        assert item['images']['W']==json.loads(frozen(pose+'-time.json'))['images']['W']
        def pixels(k):
            data=(work/(pose+'-'+k+'.rgba')).read_bytes()
            assert sha(data)==item['images'][k]
            arr=np.frombuffer(data,'<f2').reshape(1640,2360,4).astype('f4')
            assert np.isfinite(arr).all()
            return arr
        ref=pixels('W');out[pose]={}
        for k in names[1:]:
            y=pixels(k)
            assert np.array_equal(ref[:,:,3],y[:,:,3])
            dif=np.max(abs(ref-y),2)
            ij=np.unravel_index(dif.argmax(),dif.shape)
            out[pose][k]=dict(changed=int((dif>0).sum()),peak=float(dif.max()),over001=int((dif>.001).sum()),
                mean=float(dif.mean()),xy=[int(ij[1]),int(ij[0])],old=ref[ij].tolist(),new=y[ij].tolist())
        (ev/'images.json').write_text(json.dumps(out,indent=2))
