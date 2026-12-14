"""W73. Source-only preview uses 5 temporary files. Build only through the managed entry after allocation."""
from pathlib import Path
import importlib.util,os,sys,hashlib,json,subprocess,shutil,tempfile,struct,difflib,plistlib
if not __debug__:raise RuntimeError('assertions required')
root=Path.cwd()
sys.path.insert(0,str(root/'scripts'))
import mac_mini_queue as q
from source import inputs
h=Path(__file__).resolve().parent
audit=h.parent
ss=root/'tasks/render-sustained-20261212/clear21/integration/same05'
e4=ss.parent/'entry04'
bid='com.youbilliards.w73native'
ref=root/'output/local-test-runs/67bd817f619d433c9db97b7d20332e1e/evidence'
s='CuePhys/Core/Scene/AngleSceneView.swift'
view='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
vm='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
scene='CuePhys/Core/Scene/AngleTrainingScene.swift'
light='CuePhys/Core/Scene/MobileReferenceLighting.swift'
daily='CuePhys/Features/PositionPlay/ViewModels/DailyClearanceController.swift'
target=[s,view,light]
read=lambda p:json.loads(p.read_bytes())
save=lambda p,v:p.write_text(json.dumps(v,indent=1,ensure_ascii=False,sort_keys=True)+'\n')
digest=lambda t:hashlib.sha256(t.encode()).hexdigest()
def once(t,k,v):
    assert t.count(k)==1,(k,t.count(k))
    return t.replace(k,v)
def cut(t,left,right,v=''):
    i=t.index(left)
    return t[:i]+v+t[t.index(right,i):]
spec=importlib.util.spec_from_file_location('same05',ss/'prepare.py')
hook=importlib.util.module_from_spec(spec)
spec.loader.exec_module(hook)
old=read(ref/'frozen.json')
files=[ref/n for n in ['probe.patch','delta.json','before.json','args.json','frozen.json']]
assert all(q.digest(p)==read(ref.parent/'run.json')['evidence_sha256'][p.name]for p in files)
prepared=read(ss/'prepared.json')
assert prepared['host']==old['overlaySHA']==q.digest(ref/'probe.patch')
assert all(q.digest(ss/name)==sha for name,sha in prepared['sources'].items())
files += [ss/p for p in list(prepared['sources'])+['prepare.py','prepared.json']]
files += [e4/'Entry.swift',e4/'audit.py',ss.parent/'check.py',audit/'w55/device.py',audit/'DAILY-3D-WAVE73-20261214.md']
files += [h/n for n in ['prepare.py','Host.swift.in','source.py','device.py','reduce.py']]
before=read(ref/'before.json')
prod=old['production']|{k:before[k]['sha256']for k in [daily,'CuePhys/Core/Scene/CameraRig.swift','CuePhys/Core/Scene/RoomReflectionProbe.swift']}
assert all(q.digest(root/k)==v for k,v in prod.items())
s62=root/'output/performance-daily-wave62-20261214/device/first/state.json'
f62=audit/'w62/first.json'
assert q.digest(s62)==read(f62)['source']
files.extend([s62,f62])
sparse=read(s62)['positions62']
assert sorted(sparse)==['_1','_2','_8','_9','cueBall']
full=old['referenceBoard']
args=read(ref/'args.json')
flag='-dailyClearance.fixture=recommendationFullTable'
assert args.count(flag)==1 and '-native66'in args and '-renderFrameRate'in args
launch={k:[('-dailyClearance.fixture=selection'if k=='sparse'and a==flag else a)for a in args]+['-w73Arm=A','-r21quality='+k]for k in ['low','third','sparse']}
def patch(src):
    assert src.resolve()!=root and (src/s).resolve()!=(root/s).resolve()
    subprocess.run(['patch','-s','-p1','-f','-i',str(ref/'probe.patch')],cwd=src,check=True)
    for k in old['production']:assert q.digest(src/k)==read(ref/'delta.json')[k]['sha256']
    # Discard all W71 solve, stroke and scene hooks. W30 preparation defaults to disabled for R21.
    for k in (vm,scene):shutil.copyfile(root/k,src/k)
    body=once((src/s).read_text(),'com.youbilliards.w71native',bid)
    body,lit=hook.splice(body,(src/light).read_text(),bid)
    assert (src/scene).read_text().count('enableR21:')==0
    assert 'enableR21: Bool = false' in lit and 'Origin21.record(m' in lit
    (src/light).write_text(lit)
    body=cut(body,'    private var marks63','    private func safety71()', '    var button71:Bool?\n')
    body=cut(body,'    private func move(_ model:','    private func save(_ status:')
    body=cut(body,'private final class Storage63:', '#endif\n\n#if DEBUG\nimport CryptoKit\nenum Surface69')
    body=cut(body,'#if DEBUG\nextension AngleSceneView.Coordinator {\n    func begin47()', '#if DEBUG\nimport CryptoKit\n\nextension Native66')
    body=once(body,'        #if DEBUG\n        Native66.shared.bridges71.add(context.coordinator)\n        #endif\n','')
    body=once(body,'        let storage63=Storage63()\n','')
    body=once(body,'        let folder=FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0]\n        func liveKeys64()', '        func liveKeys64()')
    host=(h/'Host.swift.in').read_text()
    for name,layout in [('FULL',full),('SPARSE',sparse)]:
        host=once(host,'__'+name+'__','['+json.dumps(layout,sort_keys=True)[1:-1]+']')
    # Replace the default hook with one that also selects a legal target, verifies solve, and records return from 2D.
    body=cut(body,(ss/'Hook.swift.in').read_text(),'\n    }\n}\n\n#endif\n\n#if DEBUG\nimport CryptoKit\nenum Surface69',host)
    body=cut(body,'        let flags=a.filter { $0.hasPrefix("-w71Arm") }','    static func sha(_ s:String)', '''        let quality=a.filter{$0.hasPrefix("-r21quality")}
        let sparse=quality==["-r21quality=sparse"]
        guard Bundle.main.bundleIdentifier=="com.youbilliards.w73native",
              a.filter({$0.hasPrefix("-w73Arm")})==["-w73Arm=A"],
              sparse || quality==["-r21quality=low"] || quality==["-r21quality=third"],
              a.filter({$0.hasPrefix("-dailyClearance.fixture=")})==[sparse ? "-dailyClearance.fixture=selection" : "-dailyClearance.fixture=recommendationFullTable"],
              a.contains("-native66"),a.contains("-dailyClearance.resetState"),
              a.contains("-v50.inMemoryStore"),a.contains("-freeLayout.ephemeral"),a.contains("-v53.authenticatedProfileFixture"),
              !a.contains("-daily.directRenderingTrial"),!a.contains("-r21.enabled"),
              !a.contains("-rendering.referenceCloth"),!a.contains(ClothShadowProgram.disableArgument) else {return nil}
        return "A"
    }
''')
    body=once(body,'        save("entered")','''        save("entered")
        guard Surface69.arm=="A" else {save("scope");return}''')
    body=once(body,'        await pause(3500)','''        await pause(3500)
        guard safety71() else {save("device");return}''')
    assert all(k not in body for k in ('Storage63','bridges71','active71','w71Arm','move47','burst(','logging63','model.play()','event71(','direct.requestTableDraw'))
    assert body.count('try await quality21(')==1 and 'R21Entry.matches(' in body
    (src/s).write_text(body)
    body=once((src/view).read_text(),'isDailyClearance && !Native66.shared.started && ProcessInfo.processInfo.arguments.contains("-native66")','isDailyClearance && !Native66.shared.started && Surface69.arm=="A"')
    (src/view).write_text(body)
    return ''.join(''.join(difflib.unified_diff((root/k).read_text().splitlines(True),(src/k).read_text().splitlines(True),'a/'+k,'b/'+k))for k in target)
def manifest(src,text):
    return dict(id=bid,inputs={str(k.relative_to(root)):q.digest(k)for k in files},order=['low','third','sparse'],launch=launch,production=prod,
        target={k:q.digest(src/k) for k in target},overlaySHA=digest(text),full=full,sparse=sparse,
        **{k:old[k]for k in ['N','B','geometry','fragment']})
if sys.argv[1:]==['preview']:
    with tempfile.TemporaryDirectory()as t:
        src=Path(t)
        for k in old['production']:
            (src/k).parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(root/k,src/k)
        text=patch(src)
        for k in target:
            subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG',src/k],check=True)
        fixed=manifest(src,text)
        save(h/'frozen.json',fixed)
        (h/'host.patch').write_text(text)
        print(fixed['overlaySHA'])
    sys.exit()
assert len(sys.argv)==4 and sys.argv[1]=='--build'
out,uid=Path(sys.argv[2]).resolve(),sys.argv[3]
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
src=work/'source'
assert out==root/'output/performance-daily-wave73-20261214'and not(out/'run.txt').exists()
assert work.parent==ev.parent and work.name=='work'and ev.name=='evidence'
assert shutil.disk_usage(out).free>9*1024**3
(out/'run.txt').write_text(str(ev.parent)+'\n')
replacements=inputs(root,before)
save(ev/'exactSources.json',replacements)
now=before
save(ev/'before.json',now)
for k,row in now.items():
    f=src/k
    f.parent.mkdir(parents=True,exist_ok=True)
    q.copy_file(root/replacements.get(k,k),f)
    f.chmod(0o755 if row['executable']else 0o644)
assert q.working_files(src,q.ROOTS)==now
for f in h.iterdir():
    if f.is_file():shutil.copyfile(f,ev/f.name)
text=patch(src)
fixed=manifest(src,text)
assert fixed==read(h/'frozen.json') and text==(h/'host.patch').read_text()
(ev/'probe.patch').write_text(text)
local=(audit/'w55/device.py').read_text()
tool=local[local.index('    proj=src/'):local.index('def run(which):')].replace('球迹 W55 对照','球迹 W73 画面')
exec('if True:\n'+tool)
verify(work/'DerivedData/Build/Products/Debug-iphoneos/CuePhys.app')
