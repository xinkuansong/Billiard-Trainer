"""One managed fixed-input pair. No XCTest, recording, production bundle or other user container."""
from pathlib import Path
import os,json,sys,shutil,subprocess,plistlib,time,hashlib,re
sys.path.insert(0,'scripts')
import mac_mini_queue as q
here=Path(__file__).resolve().parent
root=Path.cwd()
a=Path(sys.argv[1]).resolve()
b=Path(sys.argv[2]).resolve()
uid=sys.argv[3]
assert b.name=='performance-daily-wave55-20261213' and a.name=='performance-daily-wave54-20261213'
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
src=work/'source'
bid='com.youbilliards.w55checks'
def read(f):return json.loads(f.read_bytes())
def save(p,r):p.write_text(json.dumps(r,indent=1,sort_keys=True)+'\n')
def device(out,cmd,*extra,timeout=24):
    task=['xcrun','devicectl','device',*cmd.split(),'--device',uid,'--timeout',str(timeout),*extra]
    r=subprocess.run(task,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
    out.write_text(r.stdout)
    r.check_returncode()
    return r.stdout
def inventory(name):return device(ev/name,'info apps','--search','com.youbilliards')
def unlocked(name):
    result=device(ev/name,'info lockState')
    assert 'passcodeRequired: false' in result,'device locked'
def pull(folder,item,dst):
    device(folder/(dst.name+'.log'),'copy from','--domain-type','appDataContainer','--domain-identifier',bid,'--source','Documents/'+item,'--destination',str(dst),timeout=50)
def freeze():
    fixed=read(here/'fixed.json')
    original=read(Path((a/'trace/run.txt').read_text().strip())/'evidence/before.json')
    now=q.working_files(root,q.ROOTS)
    drift=sorted(k for k in original.keys()|now.keys() if original.get(k)!=now.get(k))
    save(ev/'drift.json',drift)
    assert drift==read(b/'drift-build.json'),'Review source drift before packaging'
    save(ev/'before.json',now)
    assert all(q.digest(root/k)==v for k,v in fixed['base'].items())
    assert fixed['patch']==q.digest(here/'replay-on-w47.patch')
    assert fixed['w54']==q.digest(a/'core/gesture/direct.json')
    for k,row in now.items():
        f=src/k
        f.parent.mkdir(parents=True,exist_ok=True)
        q.copy_file(root/k,f)
        f.chmod(0o755 if row['executable'] else 0o644)
    subprocess.run(['patch','-s','-p1','-f','-i',str(here/'replay-on-w47.patch')],cwd=src,check=True)
    assert all(q.digest(src/k)==v for k,v in fixed['target'].items())
    proj=src/'CuePhys.xcodeproj/project.pbxproj'
    info=src/'CuePhys/Resources/Info.plist'
    cfg=proj.read_text()
    old='PRODUCT_BUNDLE_IDENTIFIER = com.youbilliards.cuephys'
    key='CODE_SIGN_ENTITLEMENTS = "$(CUEPHYS_ENTITLEMENTS)";'
    assert cfg.count(old)==8 and cfg.count(key)==2
    proj.write_text(cfg.replace(old,'PRODUCT_BUNDLE_IDENTIFIER = '+bid).replace(key,'CODE_SIGN_ENTITLEMENTS = "";'))
    plist=plistlib.loads(info.read_bytes())
    plist['CFBundleDisplayName']='球迹 W55 对照'
    info.write_bytes(plistlib.dumps(plist,sort_keys=False))
    delta={k:v for k,v in q.working_files(src,q.ROOTS).items() if now.get(k)!=v}
    assert set(delta)==set(fixed['target'])|{str(f.relative_to(src))for f in (info,proj)}
    save(ev/'delta.json',delta)
    cmd=['make','-f',str(root/'scripts/Makefile'),'build','PROJECT_FLAG=-project '+str(proj.parent),'SCHEME=CuePhysUITour','BUILD_DIR='+str(work/'build'),'DERIVED_DATA='+str(work/'DerivedData'),'TEST_DESTINATION=platform=iOS,id='+uid]
    save(ev/'command.json',cmd)
    with (ev/'build.log').open('w')as log:
        subprocess.run(cmd,cwd=src,stdout=log,stderr=subprocess.STDOUT,check=True)
def verify(app):
    subprocess.run(['codesign','--verify','--deep',str(app)],check=True)
    for package in [app,*app.glob('PlugIns/*.appex')]:
        bundle=plistlib.loads((package/'Info.plist').read_bytes())['CFBundleIdentifier']
        assert bundle==bid if package==app else bundle.startswith(bid+'.')
        keys=plistlib.loads(subprocess.check_output(['codesign','-d','--entitlements',':-',str(package)],stderr=subprocess.DEVNULL))
        assert keys['application-identifier'].endswith('.'+bundle)
        assert not any(k in keys for k in ['com.apple.security.application-groups','com.apple.developer.associated-domains'])
        assert all(k.endswith('.'+bundle)for k in keys.get('keychain-access-groups',[]))
        raw=(package/'embedded.mobileprovision').read_bytes()
        assert uid in plistlib.loads(raw[raw.index(b'<?xml'):raw.index(b'</plist>')+8])['ProvisionedDevices']
    save(ev/'app.json',dict(id=bid,sha=q.digest(app/'CuePhys')))
def run(which):
    folder=ev/which
    folder.mkdir()
    args=read(a/'core/gesture/args.json')
    assert args.count('-w51Gesture')==1 and all(x in args for x in ('-v50.inMemoryStore','-v53.authenticatedProfileFixture','-daily.directRenderingTrial','-freeLayout.ephemeral'))
    args[args.index('-w51Gesture')]='-w55Fixed'
    if which=='D':args.append('-w55UseD')
    save(folder/'args.json',args)
    unlocked(which+'-lock.txt')
    device(folder/'launch.log','process launch','--terminate-existing','--json-output',str(folder/'launch.json'),bid,'--',*args,timeout=40)
    pid=read(folder/'launch.json')['result']['process']['processIdentifier']
    time.sleep(16)
    for i in range(13):
        f=folder/('read'+str(i)+'.json')
        pull(folder,'W51/direct.json',f)
        state=read(f)
        assert state['pid']==pid,'stale snapshot'
        if state['status']!='entered': break
        time.sleep(3)
    save(folder/'state.json',state)
    print(which,pid,state['status'],len(state.get('steps',[])),state.get('pages'),flush=True)
    assert state['status']=='fixed' and state['routeD']==(which=='D')
    pull(folder,which,folder/'result')
    assert {f.stem for f in (folder/'result').glob('*.png')}==set(state['checkpoints'])
def main():
    assert not (b/'run.txt').exists()
    (b/'run.txt').write_text(str(ev.parent)+'\n')
    for path in [*here.glob('*.py'),here/'fixed.json',here/'replay-on-w47.patch',here/'Replay.swift.in']:
        shutil.copy2(path,ev/path.name)
    detail=device(ev/'device.txt','info details')
    assert 'Transport Type: localNetwork' in detail and 'Pairing State: paired' in detail and 'iPad (A16)' in detail
    freeze()
    app=work/'DerivedData/Build/Products/Debug-iphoneos/CuePhys.app'
    verify(app)
    before=inventory('before.txt')
    assert bid not in before and 'com.youbilliards.cuephys ' in before and 'com.youbilliards.w46preview ' in before
    unlocked('lock.txt')
    try:
        device(ev/'install.log','install app',str(app),'--json-output',str(ev/'install.json'),timeout=185)
        assert bid in inventory('installed.txt').split()
        for which in ('W52C','D'):run(which)
    finally:
        if bid in inventory('cleanup-inventory.txt').split():
            device(ev/'remove.log','uninstall app',bid,timeout=60)
        assert inventory('after.txt')==before
if __name__=='__main__':main()
