"""Drive one native gesture only after the UI test runner starts. Profile the diagnostic bundle only."""
import json, os, sys, subprocess, time, plistlib, shutil
from pathlib import Path
ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
work=Path(os.environ['QIUJI_TEST_WORK']).resolve()
uid,bid=sys.argv[1:]
assert bid=='com.youbilliards.w54checks'
runner=bid+'.uitests.xctrunner'
prod=work/'DerivedData/Build/Products/Debug-iphoneos'
def run(name,cmd,required=True):
    p=subprocess.run(cmd,text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
    (ev/name).write_text(p.stdout)
    if required:p.check_returncode()
    return p.stdout
def device(name,cmd,t=20,must=True):
    return run(name,['xcrun','devicectl','device',*cmd,'--device',uid,'--timeout',str(t)],must)
def apps(name):return device(name,['info','apps','--search','com.youbilliards'])
for target,ident in [('CuePhys',bid),('CuePhysUITests-Runner',runner)]:
    app=prod/(target+'.app')
    info=plistlib.loads((app/'Info.plist').read_bytes())
    assert info['CFBundleIdentifier']==ident,info['CFBundleIdentifier']
    run(target+'.signature',['codesign','--verify','--deep',str(app)])
    run(target+'.uuid',['xcrun','dwarfdump','--uuid',str(app/info['CFBundleExecutable'])])
    for package in [app,*app.glob('PlugIns/*.appex')]:
        bundle=plistlib.loads((package/'Info.plist').read_bytes())['CFBundleIdentifier']
        assert bundle==ident or bundle.startswith(ident+'.')
        keys=plistlib.loads(subprocess.check_output(['codesign','-d','--entitlements',':-',str(package)],stderr=subprocess.DEVNULL))
        assert keys['application-identifier'].endswith('.'+bundle)
        assert not any(k in keys for k in ['com.apple.security.application-groups','com.apple.developer.associated-domains'])
        assert all(k.endswith('.'+bundle) for k in keys.get('keychain-access-groups',[]))
        raw=(package/'embedded.mobileprovision').read_bytes()
        assert uid in plistlib.loads(raw[raw.index(b'<?xml'):raw.index(b'</plist>')+8])['ProvisionedDevices']
details=device('connection.txt',['info','details'])
assert 'Transport Type: localNetwork' in details and 'Pairing State: paired' in details
before=apps('before.txt')
assert bid not in before and runner not in before and 'com.youbilliards.cuephys ' in before and 'com.youbilliards.w46preview ' in before
for n in range(2):
    if 'passcodeRequired: false' in device(f'lock{n}.txt',['info','lockState'],10,False):break
    if not n: print('Waiting for device unlock',flush=True)
    time.sleep(3)
else:raise RuntimeError('locked')
system_phase=os.environ.get('PROFILE')=='system'
if system_phase:
    device('install-app.log',['install','app',str(prod/'CuePhys.app')],185)
    assert bid in apps('installed-app.txt').split()
    assert 'passcodeRequired: false' in device('lock-installed.txt',['info','lockState'])
cmd=json.loads((ev/'common.json').read_bytes())
cmd+=['TEST_ACTION=test-without-building','TEST_LOG='+str(ev/'device.log'),'TEST_JUNIT='+str(ev/'device.xml'),'TEST_RESULT_BUNDLE='+str(ev/'device.xcresult')]
screen=ev.parent.name in ('stills','feedback','core')
if screen:
    prodRoot=prod.parent
    cfg=next(prodRoot.glob('CuePhysUITour_*.xctestrun'))
    config=plistlib.loads(cfg.read_bytes())
    assert config['CuePhysUITests']['PreferredScreenCaptureFormat']=='screenRecording'
    (ev/'original.xctestrun').write_bytes(cfg.read_bytes())
    config['CuePhysUITests']['PreferredScreenCaptureFormat']='screenshots'
    path=prodRoot/('W54-'+ev.parent.name+'.xctestrun')
    path.write_bytes(plistlib.dumps(config))
    (ev/'screen.xctestrun').write_bytes(path.read_bytes())
    cmd=['xcrun','xcodebuild','test-without-building','-xctestrun',str(path),'-destination','platform=iOS,id='+uid,
          '-parallel-testing-enabled','NO','-only-testing:CuePhysUITests/V52DailyClearanceUITests/testW51PhysicalPan',
          '-resultBundlePath',str(ev/'device.xcresult')]
(ev/'devicecmd.json').write_text(json.dumps(cmd))
try:
    with (ev/('device.log' if screen else 'make-device.log')).open('w') as log:
        test=subprocess.Popen(cmd,cwd=work/'source',stdout=log,stderr=subprocess.STDOUT)
        target=ev/'device.log'
        trace=None
        arm='W54 wait traced app' if system_phase else 'W54 trace arm'
        deadline=time.monotonic()+210
        while test.poll() is None and time.monotonic()<deadline:
            if target.exists() and arm in target.read_text(errors='replace'):
                break
            time.sleep(0.10)
        if test.poll() is None and target.exists() and arm in target.read_text(errors='replace') and os.environ.get('PROFILE')=='1':
            print('Runner at stage, finding the isolated PID',flush=True)
            dest=ev/'armed.json'
            device('ready-pull.txt',['copy','from','--domain-type','appDataContainer','--domain-identifier',bid,'--source','Documents/W51/direct.json','--destination',str(dest)],7,False)
            if dest.exists():
                raw=json.loads(dest.read_bytes())
                print('arming',raw['pid'],raw['status'],raw.get('environment'),flush=True)
                if raw['status']=='ready' and raw['direct'] and raw['environment']['thermal']<2:
                    rec=['xcrun','xctrace','record','--device',uid,'--template','Metal System Trace','--instrument','Points of Interest','--time-limit','20s','--output',str(ev/'first.trace'),'--attach',str(raw['pid'])]
                    (ev/'record.json').write_text(json.dumps(rec))
                    with (ev/'record.log').open('w') as recLog:
                        trace=subprocess.Popen(rec,stdout=recLog,stderr=subprocess.STDOUT)
        if system_phase and test.poll() is None and target.exists() and arm in target.read_text(errors='replace'):
            args=json.loads((ev/'args.json').read_bytes())
            assert '-w51Gesture' in args and '-daily.directRenderingTrial' in args and '-v50.inMemoryStore' in args
            rec=['xcrun','xctrace','record','--device',uid,'--template','Metal System Trace','--instrument','Points of Interest','--time-limit','28s','--output',str(ev/'first.trace'),'--launch','--',bid,*args]
            (ev/'record.json').write_text(json.dumps(rec))
            print('Starting isolated app from Metal System Trace',flush=True)
            with (ev/'record.log').open('w')as recLog:
                trace=subprocess.Popen(rec,stdout=recLog,stderr=subprocess.STDOUT)
        test.wait(timeout=115)
        if trace is not None:
            print('Trace exit',trace.wait(timeout=120),flush=True)
    print('test exit',test.returncode,flush=True)
    installed=apps('installed.txt')
    if bid in installed.split():
        for mode in ['direct']:
            device(mode+'-pull.txt',['copy','from','--domain-type','appDataContainer','--domain-identifier',bid,'--source','Documents/W51/'+mode+'.json','--destination',str(ev/(mode+'.json'))],40,False)
            if (ev/(mode+'.json')).exists():
                rec=json.loads((ev/(mode+'.json')).read_bytes())
                print(mode,rec['status'],rec['pid'],len(rec.get('events',[])),rec.get('current'),rec.get('rest'),flush=True)
    if test.returncode:raise subprocess.CalledProcessError(test.returncode,cmd)
finally:
    if (ev/'device.xcresult').exists():
        clone=work/('w54-'+ev.parent.name+'.xcresult')
        assert not clone.exists()
        subprocess.run(['cp','-cR',str(ev/'device.xcresult'),str(clone)],check=True)
        for mode in ('summary','tests'):
            run(mode+'.json',['xcrun','xcresulttool','get','test-results',mode,'--path',str(clone)],False)
