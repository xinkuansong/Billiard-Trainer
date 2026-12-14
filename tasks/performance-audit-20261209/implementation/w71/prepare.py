"""W71: source-only preview by default. build requires the project's managed environment and a fresh window."""
from pathlib import Path
import sys,os,json,struct,shutil,difflib,hashlib,subprocess,tempfile,plistlib,re,importlib.util
sys.path.insert(0,'scripts')
import mac_mini_queue as q
assert __debug__
root=Path.cwd()
h=Path(__file__).resolve().parent
hub=h.parent
d=root/'output'
host=root/'tasks/render-sustained-20261212/clear21/integration'
verify=host/'verified.json'
w69=d/'performance-daily-wave69-20261214/device'
ref=Path((d/'performance-daily-wave66-20261214/run.txt').read_text().strip())/'evidence'
fixture=d/'performance-daily-wave54-20261213/core/gesture/direct.json'
bid='com.youbilliards.w71native'
s='CuePhys/Core/Scene/AngleSceneView.swift'
v='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
vm='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
light='CuePhys/Core/Scene/MobileReferenceLighting.swift'
scene='CuePhys/Core/Scene/AngleTrainingScene.swift'
target=[s,v,vm,light,scene]
def read(f):return json.loads(f.read_bytes())
def save(p,x):p.write_text(json.dumps(x,indent=1,sort_keys=True,ensure_ascii=False,allow_nan=False)+'\n')
def once(t,k,y):
    assert t.count(k)==1,(k,t.count(k))
    return t.replace(k,y)
def piece(t,a,b):
    i=t.index(a)
    return t[i:t.index(b,i)]
def digest(t):return hashlib.sha256(t.encode()).hexdigest()
gate=read(verify)
for k,vv in gate['sourceSHA'].items():assert q.digest(host/k)==vv,k
spec=importlib.util.spec_from_file_location('r21',host/'check.py')
adapter=importlib.util.module_from_spec(spec)
spec.loader.exec_module(adapter)
overlay=adapter.overlay()
assert digest(overlay)==gate['overlaySHA']
f69=read(hub/'w69/frozen.json')
assert gate['B']==gate['generatedSHA']==f69['B'] and gate['N']==f69['N']
for k,rec in gate['receipts'].items():
    assert q.digest(w69/k/'state.json')==rec['stateSHA']
    assert rec['surface']==gate['N' if k[0]=='A'else'B']
assert q.digest(fixture)==read(hub/'w55/fixed.json')['w54']
bits=[struct.unpack('<I',struct.pack('<f',e['delta']))[0] for e in read(fixture)['events'] if e['type']=='aim']
assert bits==read(hub/'w55/fixed.json')['bits'] and len(bits)==79
record='\n'.join(row[1:] for row in (hub/'w62/joint.patch').read_text().splitlines() if row.startswith('+'))
callbacks=piece(record,'extension AngleSceneView.Coordinator {\n    func begin47','\n}\n')+'\n}\n'
motion=piece(record,'    private func move(_ model:PositionPlayViewModel,_ c:AngleSceneView.Coordinator','    func run(_ model:PositionPlayViewModel,toggle:')
assert 'let input:[UInt32]='+str(bits)in motion and 'Double(i-1)/60'in motion
motion=once(motion,'        let arrival=CACurrentMediaTime()', '''        let arrival=CACurrentMediaTime()
        guard !invalid,safety71(),c.scnView?.window != nil else {invalid=true;return}
        input71=index''')
motion=once(motion,'        row["index"]=index','''        row["delta"]=delta.bitPattern
        row["index"]=index''')
selection=piece((hub/'w69/Surface69.swift.in').read_text(),'#if DEBUG','    static func candidate(').replace('com.youbilliards.w69native',bid).replace('-w69Arm','-w71Arm').replace('__N__',gate['N']).replace('__B__',gate['B'])+'}\n#endif\n'
r=read(w69/'A1/state.json')['samples'][0]
fixed=dict(order=['A1','B1','B2','A2'],N=gate['N'],B=gate['B'],geometry=gate['geometry'],fragment=gate['fragment'],
           inputBits=bits,referenceBoard=r['board'],lightingOverlaySHA=gate['overlaySHA'])
def patch(src):
    subprocess.run(['patch','-s','-p1','-f','-i',str(ref/'probe.patch')],cwd=src,check=True)
    for k in [s,v,vm]:assert q.digest(src/k)==read(ref/'delta.json')[k]['sha256']
    text=overlay+'\n'+(host/'R21Cloth.swift').read_text()+'\n'+(host/'R21Material.swift').read_text()
    assert 'base64Encoded:' not in text
    (src/light).write_text(text)
    text=(src/scene).read_text()
    for key in ['MobileReferenceLighting.apply(to: self)','MobileReferenceLighting.refreshClothLighting(in: self, ballCount: expanded.capacity)']:
        text=once(text,key,key[:-1]+', enableR21: Surface69.arm=="B")')
    (src/scene).write_text(text)
    body=(src/s).read_text()
    key='        context.coordinator.scnView = scnView'
    body=once(body,key,key+'\n        #if DEBUG\n        Native66.shared.bridges71.add(context.coordinator)\n        #endif')
    key='    func mark(_ name:String) {'
    body=once(body,key,(h/'Hooks.swift.in').read_text()+(hub/'w69/Read69.swift.in').read_text()+motion+key)
    body=once(body,'let arm=66','let arm=Int(proc.processIdentifier)')
    body=once(body,'proc.thermalState.rawValue<2 && UIApplication.shared.applicationState','safety71() && UIApplication.shared.applicationState')
    body=once(body,'if rig.playerView != .thirdPerson {','if rig.playerView != .firstPerson {')
    body=once(body,'model.requestPlayerView(.thirdPerson,resetThirdPerson:rig.p01AnchoredTransitions)','model.requestPlayerView(.firstPerson)')
    key='        guard permitted65(), rig.playerView == .thirdPerson, model.isFeasible,'
    body=once(body,key,'''        let originalBoard:[String:[UInt64]]=__BOARD__
        let live=model.currentSnapshot().onTable.mapValues { [UInt64($0.x.bitPattern),UInt64($0.y.bitPattern)] }
        guard choice=="_1",originalBoard==live,model.velocity==2,liveKeys64().count==16,
              layer.drawableSize==CGSize(width:1640,height:2360),v.antialiasingMode == .multisampling4X,
              v.window?.screen.maximumFramesPerSecond==60,surface69(model.scene,"start69") else {save("identity");return}
        guard permitted65(), rig.playerView == .firstPerson, model.isFeasible,'''.replace('__BOARD__','['+json.dumps(r['board'])[1:-1]+']'))
    body=once(body,piece(body,'        frames.watch65(probes)','\n    }\n}\n\nprivate final class Storage63:'),(h/'Drag.swift.in').read_text())
    body+='\n'+selection+'\n#if DEBUG\n'+callbacks+'\n#endif\n'
    assert 'model.play()' not in body and 'activeDirectTable' not in body and 'seed61(' not in body
    (src/s).write_text(body)
    u=(src/v).read_text()
    key='        return vm.isBreakMode ? dailyControlsDisabled : !strikeEnabled'
    u=once(u,key,'''        let disabled71=vm.isBreakMode ? dailyControlsDisabled : !strikeEnabled
        if isDailyClearance { Native66.shared.button71=disabled71 }
        return disabled71''')
    (src/v).write_text(u)
    u=(src/vm).read_text()
    # Read-only event taps. No changes to cadence, ownership, cancellation, order or generation.
    def tap(k,y):
        nonlocal u
        u=once(u,k,k+'\n'+y)
    tap('        predictGeneration += 1\n        isComputing = true\n        // Never let a preview (possibly one sample behind) become a playable shot.',
        '        Native66.shared.event71(self,"request",predictGeneration,fields:["flight":predictInFlight,"scheduled":livePreviewWork != nil])')
    tap('        let queuedAt = CACurrentMediaTime()','        Native66.shared.event71(self,"queue",gen,fields:["queued":queuedAt])')
    tap('                let completed = resolvedPred.map { SolvedShot(before: before, shot: shot, prediction: $0) }',
        '                Native66.shared.event71(self,"return",gen,fields:["start":solveStart,"end":solveEnd,"delivery":delivery,"cancel":cancellation.isCancelled,"currentGeneration":self.predictGeneration],result:completed)')
    tap('                    self.livePreviewShot = preview','                    Native66.shared.event71(self,"preview",gen)')
    tap('                        self.drawTrajectory(preview)','                        Native66.shared.event71(self,"route",gen)')
    tap('                self.applySolvedShot(completed, bankCatalog: [], bankIndex: 0)','                Native66.shared.event71(self,"apply",gen)')
    (src/vm).write_text(u)
    return ''.join(''.join(difflib.unified_diff((root/k).read_text().splitlines(True),(src/k).read_text().splitlines(True),'a/'+k,'b/'+k))for k in target)
files=[ref/'probe.patch',ref/'delta.json',ref/'args.json',ref/'before.json',hub/'w55/device.py',hub/'w62/joint.patch',hub/'w55/fixed.json',fixture,
       hub/'w69/Read69.swift.in',hub/'w69/Surface69.swift.in',verify,*[host/k for k in gate['sourceSHA']],
       h/'Hooks.swift.in',h/'Drag.swift.in',h/'prepare.py',h/'device.py',h/'reduce.py',hub/'DAILY-3D-WAVE71-20261214.md']
fixed['inputs']={str(k.relative_to(root)):q.digest(k) for k in files}
fixed['production']={k:q.digest(root/k) for k in target}
prior=read(ref/'before.json')
assert all(v==prior[k]['sha256']for k,v in fixed['production'].items())
if sys.argv[1:]==['preview']:
    with tempfile.TemporaryDirectory() as tmp:
        src=Path(tmp)
        for k in target:
            (src/k).parent.mkdir(exist_ok=True,parents=True)
            shutil.copyfile(root/k,src/k)
        fixed['overlaySHA']=digest(patch(src))
        for k in target:
            subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG',src/k],check=True)
    save(h/'frozen.json',fixed)
    print('preview',fixed['overlaySHA'],gate['generatedSHA'],len(bits))
    sys.exit()
assert len(sys.argv)==4 and sys.argv[1]=='--build'
out,uid=Path(sys.argv[2]).resolve(),sys.argv[3]
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
src=work/'source'
assert out.name=='performance-daily-wave71-20261214' and not (out/'run.txt').exists()
assert work.parent==ev.parent and work.name=='work' and ev.name=='evidence'
assert shutil.disk_usage(out).free>9*1024**3
(out/'run.txt').write_text(str(ev.parent)+'\n')
now=q.working_files(root,q.ROOTS)
save(ev/'before.json',now)
prior=read(ref/'before.json')
drift=[k for k in now.keys()|prior.keys()if now.get(k)!=prior.get(k)]
assert all(k.startswith('CuePhysUITests/') for k in drift),drift
for k,row in now.items():
    f=src/k
    f.parent.mkdir(parents=True,exist_ok=True)
    q.copy_file(root/k,f)
    f.chmod(0o755 if row['executable']else 0o644)
assert q.working_files(src,q.ROOTS)==now
for f in h.iterdir():
    if f.is_file():shutil.copyfile(f,ev/f.name)
txt=patch(src)
fixed['overlaySHA']=hashlib.sha256(txt.encode()).hexdigest()
assert fixed==read(h/'frozen.json')
(ev/'probe.patch').write_text(txt)
save(ev/'args.json',read(ref/'args.json'))
local=(h.parent/'w55/device.py').read_text()
tool=local[local.index('    proj=src/'):local.index('def run(which):')].replace('球迹 W55 对照','球迹 W71 调瞄')
fixed['target']=target
exec('if True:\n'+tool)
verify(work/'DerivedData/Build/Products/Debug-iphoneos/CuePhys.app')
