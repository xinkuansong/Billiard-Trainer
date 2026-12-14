"""Build the isolated union using frozen W61 and render-18 inputs. No edits to app sources."""
import os,sys,shutil,json,hashlib,base64,subprocess,struct,difflib
from pathlib import Path
sys.path.insert(0,'scripts')
import mac_mini_queue as q
h=Path(__file__).resolve().parent
old=h.parent/'w61/linked'
root=Path.cwd()
work=Path(os.environ['QIUJI_TEST_WORK'])
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
src=work/'source'
b=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
assert not (b/'run.txt').exists()
(b/'run.txt').write_text(str(ev.parent)+'\n')
read=lambda p:json.loads(p.read_bytes())
save=lambda p,d:p.write_text(json.dumps(d,indent=1,ensure_ascii=False)+'\n')
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
runs=root/'output/local-test-runs'
def frozen(id,name):
    folder=runs/id
    f=folder/'evidence'/name
    assert sha(f)==read(folder/'run.json')['evidence_sha256'][name]
    return f
def edit(t,x,y):
    assert t.count(x)==1,(x,t.count(x))
    return t.replace(x,y)
def span(t,x,y):return t[t.index(x):t.index(y,t.index(x))]
w61=read(old/'fixed.json')
assert sha(old/'candidate.patch')==w61['clean'] and sha(old/'replay-on-w47.patch')==w61['patch']
assert all(sha(Path(k))==v for k,v in w61['base'].items())
f=Path('output/performance-daily-wave54-20261213/core/gesture/direct.json')
assert sha(f)==w61['w54']
r=read(f);events=[e for e in r['events']if e['type']=='aim']
assert len(events)==79
deltas=[struct.unpack('<I',struct.pack('<f',e['delta']))[0]for e in events]
assert deltas==read(h.parent/'w55/fixed.json')['bits']
save(ev/'input.json',dict(seed=r['before']['aim'],bits=deltas,aim=[e['aim']for e in events]))
m='a2dee4f2aade494ba71d24d7d8d5d6e0'
x='1081e811e40c4f6495958ab0fc96b0ab'
y='3e1a1e5fcb6241e49405ffd974d4f13b'
ref=frozen(m,'LampBench.swift').read_text()
ident=read(frozen(m,'source18.json'))
p={n:frozen(y,'W30-'+n+'.surface').read_text()for n in ('W','D','pre')}
p['Q']=frozen(x,'W30-Q.surface').read_text()
assert all(hashlib.sha256(p[n].encode()).hexdigest()==ident[n]for n in ('W','D','pre'))
assert p['W']==frozen(x,'W30-W.surface').read_text()
p['mark']=edit(edit(p['D'],'float4 cached17=0;','bool hit18=false;float4 cached17=0;'),'abs(cached17.y);','abs(cached17.y);hit18=true;')+'\nif(hit18){_surface.emission.rgb=shadowPossible?float3(1.f,0.f,1.f):float3(1.f,0.f,0.f);}\n'
payload=json.dumps(p,sort_keys=True).encode()
assert hashlib.sha256(payload).hexdigest() and hashlib.sha256(json.dumps({k:v for k,v in p.items()if k!='Q'},sort_keys=True).encode()).hexdigest()in ref
original=ref.split('digest(a)=="')[1].split('"')[0]
save(ev/'shaders.json',dict(A=original,**{k:hashlib.sha256(v.encode()).hexdigest() for k,v in p.items()}))
for z in (h/'build.py',h/'Probe.swift.in',old/'candidate.patch',old/'replay-on-w47.patch'):shutil.copyfile(z,ev/z.name)
swift=(h/'Probe.swift.in').read_text()
for k,value in dict(MATERIALS=span(ref,'    func materials','    @MainActor func benchmark'),LIGHTS=span(ref,'    func lights','    func enter'),WRITER=span(ref,'        let sub=SCNScene()','        let old18='),W30=original,DATA=base64.b64encode(payload).decode(),SEED=str(r['before']['aim'])).items():
    swift=edit(swift,'__'+k+'__',value)
before=q.working_files(root,q.ROOTS)
save(ev/'before.json',before)
for k,row in before.items():
    path=src/k
    path.parent.mkdir(parents=True,exist_ok=True)
    q.copy_file(root/k,path)
    path.chmod(0o755 if row['executable']else 0o644)
subprocess.run(['git','apply','--no-index',ev/'replay-on-w47.patch'],cwd=src,check=True)
assert all(sha(src/k)==v for k,v in w61['target'].items())
s=src/'CuePhys/Core/Scene/AngleSceneView.swift'
t=s.read_text()
t=edit(t,'        let start=CACurrentMediaTime()\n        renderer.render(atTime:start','        Sheet62.shared.render(cmd)\n        let start=CACurrentMediaTime()\n        renderer.render(atTime:start')
t=edit(t,'Self.routeD ? "linked" : "native"','ProcessInfo.processInfo.arguments.contains("-fixed62") ? "third" : "first"')
t=edit(t,span(t,'    private func replay55','    static let shared=Follow51()'),'')
t=edit(t,span(t,'        let sign:Float=n==2','        await withCheckedContinuation'),'        let input:[UInt32]='+str(deltas)+'\n')
t=edit(t,'for i in 1...30 {','for i in 1...input.count {')
t=edit(t,'let offset:Double=i==1 ? 0 : (i==2 ? 0.032 : 0.160+Double(i-3)/60)','let offset=Double(i-1)/60')
t=edit(t,'let delta:Float=sign * (i<=2 ? 0.625 : 0.125)','let delta=Float(bitPattern:input[i-1])')
t=edit(t,'if i==30 {done.resume()}','if i==input.count {done.resume()}')
t=edit(t,'        _ = model.requestPlayerView(.firstPerson)\n        await settle(model)\n        guard let c=bridge','''        let target62:CameraRig.PlayerView=ProcessInfo.processInfo.arguments.contains("-fixed62") ? .thirdPerson : .firstPerson
        _ = model.requestPlayerView(target62)
        await settle(model)
        guard let c=bridge''')
t=edit(t,'model.scene.cameraRig?.playerView == .firstPerson else {save("missing host");return}','model.scene.cameraRig?.playerView == target62 else {save("missing host");return}')
t=edit(t,span(t,'        if ProcessInfo.processInfo.arguments.contains("-w55Fixed") {\n','    private weak var liveModel:'),'''        do {
            try await trial62(model,c,v)
            save("complete")
        } catch { save("error "+(error as NSError).domain) }
    }
''')
t=t.replace('com.youbilliards.w51checks','com.youbilliards.w62joint')
s.write_text(t+'\n#if DEBUG\n'+swift+'\n#endif\n')
subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG',s],check=True)
patch=''.join(''.join(difflib.unified_diff(Path(k).read_text().splitlines(True),(src/k).read_text().splitlines(True),'a/'+k,'b/'+k))for k in w61['base'])
(ev/'joint.patch').write_text(patch)
save(ev/'manifest.json',dict(source=w61['base'],linked=w61['clean'],shell=w61['patch'],combined=sha(ev/'joint.patch'),fixed=y,turn=x,writer=m,inputs=sha(f)))
args=read(Path('output/performance-daily-wave61-20261214/surface/args.json'))
args.remove('-w51Gesture')
assert set(['-daily.directRenderingTrial','-freeLayout.ephemeral','-v50.inMemoryStore']).issubset(args)
save(ev/'args.json',args)
local=(h.parent/'w55/device.py').read_text()
tool=local[local.index('    proj=src/'):local.index('def run(which):')]
tool=edit(tool,'fixed[\'target\']','w61[\'target\']').replace('now.get(k)','before.get(k)').replace('球迹 W55 对照','球迹 W62 联合')
bid='com.youbilliards.w62joint'
import plistlib
exec('if True:\n'+tool)
verify(work/'DerivedData/Build/Products/Debug-iphoneos/CuePhys.app')
print('built verified',bid)
