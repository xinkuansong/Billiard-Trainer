"""One signed build and one trace. Only in-memory Daily fixture on a separate installation."""
from pathlib import Path
import json,os,sys,subprocess,shutil,difflib,plistlib
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'w55'))
import device as d
from device import read,save,ev,work,root,q,src,uid,device,inventory
t=Path(sys.argv[4]).resolve()
old=Path((d.b/'run.txt').read_text().strip())/'evidence'
d.bid=bid='com.youbilliards.w56checks'
def edit(s,a,b):
    assert s.count(a)==1,a
    return s.replace(a,b)
def changes():
    v='CuePhys/Features/PositionPlay/Views/FreePlayView.swift'
    m='CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift'
    p='CuePhys/Core/Components/PoolBallFace.swift'
    s='CuePhys/Core/Scene/AngleSceneView.swift'
    assert q.digest(src/p)==read(old/'before.json')[p]['sha256']
    page,vm,face,scene=[(src/k).read_text() for k in [v,m,p,s]]
    page=edit(page,'struct FreePlayView: View {','''@MainActor final class Palette56: ObservableObject {
    static let shared = Palette56()
    @Published var mode = 0
    var seen = [Set<String>(),Set<String>(),Set<String>()]
}
struct FreePlayView: View {
    @ObservedObject private var palette56 = Palette56.shared''')
    page=edit(page,'            PoolBallFace(key: key, diameter: diameter)','''            PoolBallFace(key: key, diameter: diameter, mode56: isDailyClearance ? palette56.mode : 0)''')
    face=edit(face,'    let diameter: CGFloat','    let diameter: CGFloat\n    var mode56: Int = 0')
    face=edit(face,'        let style = PoolBallStyle.style(for: key)','''        let _ = Palette56.shared.seen[mode56].insert(key)
        let style = PoolBallStyle.style(for: key)''')
    face=edit(face,'.blendMode(.screen)','.blendMode(mode56 == 1 ? .normal : .screen)')
    start=face.index('            Ellipse()')
    end=face.index('\n\n            Circle().strokeBorder',start)
    original=face[start:end]
    shadow=edit(original,'                .offset(x:', '''                .frame(width: diameter,height: diameter)
                .drawingGroup(opaque: false, colorMode: .nonLinear)
                .offset(x:''')
    face=face[:start]+'            if mode56 == 2 {\n'+shadow+'\n            } else {\n'+original+'\n            }'+face[end:]
    vm+='''
extension PositionPlayViewModel {
    // Restore the original direction only between independent timing windows.
    func resetFixture56(_ v:SCNVector3) {
        freeAimDir=v
        followManualCameraAim()
        recompute(debounceInterval:0)
    }
}
'''
    events=[x for x in read(d.a/'core/gesture/direct.json')['events'] if x['type']=='aim'][:6]
    times=[x['t']-events[0]['t'] for x in events]
    body=edit((here/'Onset.swift.in').read_text(),'OFFSETS56',json.dumps(times))
    scene=scene[:scene.index('    private func replay55(')]+body+scene[scene.index('\n    static let shared=Follow51()'):]
    patch=''
    for k,new in ((v,page),(p,face),(m,vm),(s,scene)):
        path=src/k
        patch+=''.join(difflib.unified_diff(path.read_text().splitlines(True),new.splitlines(True),'a/'+k,'b/'+k))
        path.write_text(new)
    (ev/'onset.patch').write_text(patch)
    subprocess.run(['xcrun','swiftc','-frontend','-parse','-D','DEBUG',*[str(src/k)for k in (v,p,m,s)]],check=True)
    return {v,p,m,s}
def build():
    base=read(old/'before.json')
    fixed=read(old/'fixed.json')
    original=q.working_files(root,q.ROOTS)
    drift={k:original.get(k) for k in original.keys()|base.keys() if original.get(k)!=base.get(k)}
    save(ev/'drift.json',drift)
    assert drift==read(t/'changes.json'),list(drift)
    assert fixed['w54']==q.digest(d.a/'core/gesture/direct.json')
    assert q.digest(old/'replay-on-w47.patch')==fixed['patch']
    assert all(q.digest(root/k)==v for k,v in fixed['base'].items())
    save(ev/'before.json',original)
    for k,row in original.items():
        dest=src/k
        dest.parent.mkdir(parents=True,exist_ok=True)
        q.copy_file(root/k,dest)
        dest.chmod(0o755 if row['executable'] else 0o644)
    subprocess.run(['patch','-s','-f','-p1','-i',str(old/'replay-on-w47.patch')],cwd=src,check=True)
    assert all(q.digest(src/k)==v for k,v in fixed['target'].items())
    extra=changes()
    proj=src/'CuePhys.xcodeproj/project.pbxproj'
    info=src/'CuePhys/Resources/Info.plist'
    cfg=proj.read_text()
    key='CODE_SIGN_ENTITLEMENTS = "$(CUEPHYS_ENTITLEMENTS)";'
    oldid='PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.cuephys'
    assert cfg.count(oldid)==8 and cfg.count(key)==2
    proj.write_text(cfg.replace(oldid,'PRODUCT_BUNDLE_IDENTIFIER = '+bid).replace(key,'CODE_SIGN_ENTITLEMENTS = "";'))
    plist=plistlib.loads(info.read_bytes())
    plist['CFBundleDisplayName']='球迹 W56 合成'
    info.write_bytes(plistlib.dumps(plist,sort_keys=False))
    delta={k:v for k,v in q.working_files(src,q.ROOTS).items() if original.get(k)!=v}
    assert set(delta)==set(fixed['target'])|extra|{str(x.relative_to(src))for x in (info,proj)}
    save(ev/'delta.json',delta)
    cmd=[v.replace(str(old.parent/'work'),str(work))for v in read(old/'command.json')]
    assert cmd[0]=='make' and cmd[-1].endswith(uid) and not any(str(old.parent) in v for v in cmd)
    save(ev/'command.json',cmd)
    with (ev/'build.log').open('w')as log:
        subprocess.run(cmd,cwd=src,stdout=log,stderr=subprocess.STDOUT,check=True)
def run():
    app=work/'DerivedData/Build/Products/Debug-iphoneos/CuePhys.app'
    d.verify(app)
    print('Signed, verifying device',flush=True)
    details=device(ev/'device.txt','info details')
    assert 'Pairing State: paired' in details and 'Transport Type: localNetwork' in details and 'iPad (A16)' in details
    before=inventory('before.txt')
    assert bid not in before and 'com.youbilliards.cuephys 'in before and 'com.youbilliards.w46preview 'in before
    args=read(old/'D/args.json')
    assert all(x in args for x in ['-v50.inMemoryStore','-v53.authenticatedProfileFixture','-w55Fixed','-w55UseD','-daily.directRenderingTrial','-freeLayout.ephemeral'])
    save(ev/'args.json',args)
    d.unlocked('lock.txt')
    try:
        device(ev/'install.log','install app',str(app),'--json-output',str(ev/'install.json'),timeout=185)
        assert bid in inventory('installed.txt').split()
        cmd=['xcrun','xctrace','record','--device',uid,'--template','Metal System Trace','--instrument','Points of Interest','--time-limit','35s','--output',str(ev/'first.trace'),'--launch','--',bid,*args]
        save(ev/'record.json',cmd)
        print('Starting single trace',flush=True)
        with (ev/'record.log').open('w') as log:
            trace=subprocess.run(cmd,stdout=log,stderr=subprocess.STDOUT,timeout=145)
        d.pull(ev,'W51/direct.json',ev/'state.json')
        state=read(ev/'state.json')
        print(state['pid'],state['status'],len(state['samples']),len(state['frames']),flush=True)
        if state.get('shots'): d.pull(ev,'D',ev/'result')
        trace.check_returncode()
        assert state['status']=='done' and 'Output file saved' in (ev/'record.log').read_text()
    finally:
        if bid in inventory('cleanup-inventory.txt').split():
            device(ev/'remove.log','uninstall app',bid,timeout=60)
        assert inventory('after.txt')==before
if __name__=='__main__':
    assert t.name=='performance-daily-wave56-20261214' and not (t/'run.txt').exists()
    (t/'run.txt').write_text(str(ev.parent)+'\n')
    for f in (Path(__file__),here/'Onset.swift.in',Path(d.__file__),t/'changes.json'):shutil.copy2(f,ev/f.name)
    build()
    run()
