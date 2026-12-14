"""W69. Reapply exact W66 probe to a private source copy. Preview is offline, with no build or device access."""
from pathlib import Path
import base64,difflib,hashlib,json,os,plistlib,shutil,subprocess,sys,tempfile
sys.path.insert(0,'scripts')
import mac_mini_queue as q
h=Path(__file__).resolve().parent
root=Path.cwd()
d=root/'output'
ref=Path((d/'performance-daily-wave66-20261214/run.txt').read_text().strip())/'evidence'
r21=d/'local-test-runs/1efc32fbb17f49d9aac2a8a581c5ab4b/evidence'
turn=d/'local-test-runs/ef5443c79c4d408ea5dc80deb8044415/evidence'
bid='com.youbilliards.w69native'
s='CuePhys/Core/Scene/AngleSceneView.swift'
v='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
vm='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
light='CuePhys/Core/Scene/MobileReferenceLighting.swift'
target=[s,v,vm,light]
def read(p):return json.loads(p.read_bytes())
def save(p,x):p.write_text(json.dumps(x,indent=1,sort_keys=True,ensure_ascii=False)+'\n')
def once(t,k,y):
    assert t.count(k)==1,k
    return t.replace(k,y)
def baseline():
    hashes=read(r21/'math21.json')['shaderHashes']
    assert hashes['N']=='8c41d7918fad9bff1a6a4c8d85fd4084bfd73035fca38c216dfcd9307060d2d6'
    assert hashes['B']=='029ad2fb2a1e3866c1b30f747172a8bb9905183dd4d6d08cd34a8a92ffcc51c0'
    for k,m in [(r21,'roll'),(turn,'turn')]:
        assert read(k/'summary21.json')['screenOnly'] and read(k/'summary21.json')['mode']==m
        assert q.digest(k/'ResponseProbe.bin')==read(k/'inputs21.json')['ResponseProbe.bin']==read(k/'prepared21.json')[m]['ResponseProbe.bin']
        assert read(k/'ResponseProbe.bin')['shaders']==read(r21/'ResponseProbe.bin')['shaders']
        assert read(k/'Lamps/scene21.json')['sha']==hashes['N']
    programs=read(r21/'ResponseProbe.bin')['shaders']
    for name in ['N','B']:
        assert hashlib.sha256(programs[name].encode()).hexdigest()==hashes[name]
    keys=[h/'build.py',h/'Read69.swift.in',h/'Surface69.swift.in',h/'device.py',h/'analysis.py',h/'PLAN.md',
          ref/'args.json',ref/'probe.patch',ref/'delta.json',r21/'before.json',r21/'ResponseProbe.bin',
          h.parent/'w55/device.py',h.parent/'w66/measure.py',d/'performance-daily-wave66-20261214/device/shot/state.json']
    return dict(inputs={str(k.relative_to(root)):q.digest(k) for k in keys},N=hashes['N'],B=hashes['B'],order=['A1','B1','B2','A2'])
def patch(src):
    subprocess.run(['patch','-s','-p1','-f','-i',str(ref/'probe.patch')],cwd=src,check=True)
    for k in [s,v,vm]:assert q.digest(src/k)==read(ref/'delta.json')[k]['sha256']
    b=read(r21/'ResponseProbe.bin')['shaders']['B']
    helper=(h/'Surface69.swift.in').read_text().replace('__B64__',base64.b64encode(b.encode()).decode())
    helper=helper.replace('__N__',fixed['N']).replace('__B__',fixed['B'])
    f=src/light
    key='                m.lightingModel = .physicallyBased;m.shaderModifiers=mods'
    code="""                #if DEBUG
                if ballCount==16,scene.declaredRenderRecipe == .liveReference,!clothPrototype,
                   let current=mods[.surface],let next=Surface69.candidate(current) {
                    mods[.surface]=next
                }
                #endif
"""
    f.write_text(once(f.read_text(),key,code+key)+'\n'+helper)
    f=src/s
    body=f.read_text()
    key='    func mark(_ name:String) {'
    body=once(body,key,(h/'Read69.swift.in').read_text()+key)
    body=once(body,'proc.thermalState.rawValue<2 && UIApplication.shared.applicationState',
        'proc.thermalState.rawValue==0 && !proc.isLowPowerModeEnabled && UIDevice.current.batteryState == .unplugged && UIApplication.shared.applicationState')
    body=once(body,'let arm=66','let arm=Int(proc.processIdentifier)')
    sample=read(d/'performance-daily-wave66-20261214/device/shot/state.json')['samples'][0]
    key='        sample65("ready")'
    body=once(body,key,key+'''
        guard surface69(model.scene,"ready69") else {save("unqualified surface");return}
        let originalBoard:[String:[UInt64]]=__BOARD__
        let currentBoard=model.currentSnapshot().onTable.mapValues { [UInt64($0.x.bitPattern),UInt64($0.y.bitPattern)] }
        guard currentBoard==originalBoard,bits51(model.scene.cameraNode)==__POSE__,
              choice=="_1",liveKeys64().count==16,model.velocity==2,
              layer.drawableSize==CGSize(width:1640,height:2360),v.antialiasingMode == .multisampling4X,
              v.window?.screen.maximumFramesPerSecond==60 else {save("unqualified rack");return}''')
    body=once(once(body,'__BOARD__','['+json.dumps(sample['board'])[1:-1]+']'),'__POSE__',json.dumps(sample['pose']))
    key='        meta["final"]=probes.map {bits51($0.presentation)}'
    body=once(body,key,key+'\n        if !surface69(model.scene,"final69") {ok=false}')
    f.write_text(body)
    patchText=''.join(''.join(difflib.unified_diff((root/k).read_text().splitlines(True),(src/k).read_text().splitlines(True),'a/'+k,'b/'+k)) for k in target)
    assert '0.0f,8.f,0.f' not in helper and '__B64__' not in patchText
    return patchText
fixed=baseline()
if sys.argv[1:]==['preview']:
    with tempfile.TemporaryDirectory()as tmp:
        src=Path(tmp)
        for k in target:
            assert q.digest(root/k)==read(r21/'before.json')[k]['sha256']
            (src/k).parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(root/k,src/k)
        txt=patch(src)
        fixed['overlaySHA']=hashlib.sha256(txt.encode()).hexdigest()
        for k in (light,s):
            subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG',src/k],check=True)
    save(h/'frozen.json',fixed)
    print('offline preview',fixed['overlaySHA'])
    sys.exit()
assert len(sys.argv)==3
out,uid=Path(sys.argv[1]).resolve(),sys.argv[2]
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
src=work/'source'
assert out.name=='performance-daily-wave69-20261214' and not (out/'run.txt').exists()
assert work.parent==ev.parent and work.name=='work' and ev.name=='evidence'
assert shutil.disk_usage(out).free>9*1024**3
(out/'run.txt').write_text(str(ev.parent)+'\n')
now=q.working_files(root,q.ROOTS)
save(ev/'before.json',now)
prior=read(r21/'before.json')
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
tool=local[local.index('    proj=src/'):local.index('def run(which):')].replace('球迹 W55 对照','球迹 W69 原生')
fixed['target']=target
exec('if True:\n'+tool)
verify(work/'DerivedData/Build/Products/Debug-iphoneos/CuePhys.app')
