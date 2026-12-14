"""Change only how clip position is formed. Read actual native and dedicated pre-resolve samples."""
from pathlib import Path
root=Path(__file__).resolve().parent
here=root.parent/'independent'
exec((here/'C.py').read_text().replace("here=Path(__file__).resolve().parent","here=root.parent/'independent'").split("w=sealed('W30-W.surface')")[0])
prior=Path('output/local-test-runs/5b65ed22ee3f42ff874eb07614fe576a')
def frozen(k):
    b=(prior/'evidence'/k).read_bytes()
    assert sha(b)==json.loads((prior/'run.json').read_text())['evidence_sha256'][k]
    return b.decode()
for name in ['C.py','sample.swift','transform.swift','PLAN.md']:
    shutil.copyfile(root/name,ev/('third-'+name))
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
assert sha((pkg/'assets/table.usdz').read_bytes())==json.loads((root.parent/'lamps/materials.json').read_bytes())['model']
for f in ('camera.bin','balls.bin','plane.bin','response.bin','fold.bin','W30-W.surface'):
    (ev/f).write_bytes(sealed(f))
rows=np.loadtxt(frozen('large.csv').splitlines(),delimiter=',')
xy=rows[:,:2].astype('<u4')
coords=np.vstack([xy+[i,j] for i,j in [(0,0),(-1,0),(1,0),(0,-1),(0,1)]]).astype('<u4')
coords.tofile(work/'coords.bin')
def once(s,a,b):
    assert s.count(a)==1,a
    return s.replace(a,b)
gather=(root/'sample.swift').read_text()
s=frozen('main.swift')
s=once(s,'func experiment() throws {',(root/'transform.swift').read_text()+gather+'''
func experiment() throws {
    let path=URL(fileURLWithPath:CommandLine.arguments[6])
    let probe=SCNNode(),hook=Transforms()
    probe.rendererDelegate=hook
    probe.renderingOrder=10
''')
s=once(s,'n.geometry=sub;count+=1','n.geometry=sub;count+=1;n.addChildNode(probe)')
s=once(s,'Target(s.renderer,width,height,transient:true)','Target(s.renderer,width,height,transient:false)')
s=once(s,'d.usage = .renderTarget\n        d.storageMode = transient','d.usage = [.renderTarget,.shaderRead]\n        d.storageMode = transient')
s=once(s,'storeAction = .multisampleResolve','storeAction = .storeAndMultisampleResolve')
s=once(s,'try need(bytes.count==width*height*8','''try gather(t.msaa,path,name+"-ref")
        precondition(hook.matrices.count==5)
        try hook.matrices.withUnsafeBytes{try Data($0).write(to:path.appendingPathComponent("matrices"))}
        try m.shaderModifiers![.geometry]!.write(to:path.appendingPathComponent("lift"),atomically:true,encoding:.utf8)
        try need(bytes.count==width*height*8''')
(ev/'main.swift').write_text(s)
sw=frozen('draw.swift')+'\n'+gather
sw=once(sw,'desc.usage=[.renderTarget]','desc.usage=color ? [.renderTarget,.shaderRead]:.renderTarget')
sw=once(sw,'storeAction = .multisampleResolve','storeAction = .storeAndMultisampleResolve')
sw=sw[:sw.index('for (j,key)')]+'''let transforms=try read("matrices")
for pass:UInt32 in 0...3 {
 for (j,key) in ["linear","coverage","normal","rough","back"].enumerated(){
''' + sw[sw.index(' var camera='):]
sw=once(sw,'[UInt32(0),6,9,10,8]','[UInt32(6),0,9,7,10]')
sw=once(sw,'e.setFragmentBytes(&mode','''var route=pass
 transforms.withUnsafeBytes{e.setVertexBytes($0.baseAddress!,length:320,index:5)}
 e.setVertexBytes(&route,length:4,index:6)
 e.setFragmentBytes(&mode''')
sw=once(sw,'try result.write(to:work.appendingPathComponent(key+".rgba"))','''try gather(a.texture!,work,key+String(pass))
 try result.write(to:work.appendingPathComponent(key+String(pass)+".rgba"))
 }''')
(ev/'draw.swift').write_text(sw)
src=once(frozen('forward.metal'),'constant Cam& cam [[buffer(4)]])','constant Cam& cam [[buffer(4)]],constant float4x4 *live [[buffer(5)]],constant uint& path [[buffer(6)]])')
src=once(src,'return {cam.vp*world,world.xyz', '''float4 clip=cam.vp*world;
 if(path!=0){
    float4 localPos=float4(float3(pos[i]),1);
    float4 w0=live[0]*localPos;
    if(w0.y>=0.79473769664764404f-1e-5f && w0.y<.8f-1e-5f)localPos.xyz+=LIFT;
    if(path==1)clip=live[3]*localPos;
    if(path==2)clip=live[2]*(live[1]*localPos);
    if(path==3)clip=cam.proj*(cam.mv*localPos);
 }
 return {clip,world.xyz''')
def run(cmd,file):
    with (ev/file).open('a') as log:
        subprocess.run(cmd,stderr=log,check=True,env=dict(os.environ,MTL_DEBUG_LAYER='1'))
for name in ['main','draw']:
    run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/(name+'.swift'),'-o',work/name],'build.log')
run([work/'main',pkg,ev,'2360','120','validate',work],'validate.log')
lift=(work/'lift').read_text()
print(lift,flush=True)
offset=re.search(r'\+= (float3\([^)]+\))',lift)[1]
(ev/'forward.metal').write_text(once(src,'LIFT',offset))
shutil.copyfile(work/'matrices',ev/'matrices.bin')
run([work/'draw',ev,work],'validate.log')
log=(ev/'validate.log').read_text().lower()
assert log.count('validation enabled')==2 and 'error:' not in log
def pix(key):
    return np.fromfile(work/(key+'.rgba'),'<f2').reshape(1640,2360,4)[:,:,:3].astype('f4')
def samples(k):
    val=np.fromfile(work/(k+'.ms'),'<f2').reshape(len(coords),4,4)[:,:,:3].astype('f4')
    diff=abs(val.mean(1)-pix(k)[coords[:,1],coords[:,0]])
    assert diff.max()<=.001,(k,diff.max())
    return val
keys=['linear','normal','rough']
ms={k:samples(k) for k in [a+b for a in keys for b in ['-ref','0','1','2','3']]+['back'+str(i) for i in range(4)]}
np.savez_compressed(ev/'sparse.npz',xy=coords,**ms)
out={}
y=pix('coverage-ref')[:,:,0]
ref=pix('linear-ref')
for i in '0123':
    x=pix('coverage'+i)[:,:,0];full=(x==1)&(y==1)
    delta=abs(pix('linear'+i)-ref).max(2)
    loss=delta[full]
    at=delta[xy[:,1],xy[:,0]]
    if i=='0':print('baseline drift',abs(at-rows[:,2]).max())
    out[i]=dict(coverage=int((x!=y).sum()),common=int(full.sum()),over05=int((loss>.05).sum()),over01=int((loss>.01).sum()),
        qs=np.quantile(loss,[.5,.99,1]).tolist(),large=np.argwhere(full&(delta>.05))[:,::-1][:40].tolist(),previous=at.tolist())
    for k in keys:
        a=ms[k+i][:11];b=ms[k+'-ref'][:11]
        out[i][k]=abs(a-b).max(2).tolist()
    print(i,{k:v for k,v in out[i].items() if k in ['coverage','over05','qs','over01']})
(ev/'result.json').write_text(json.dumps(out,indent=2,allow_nan=False)+'\n')
