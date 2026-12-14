"""Drive one native gesture only after the UI test runner starts. Profile the diagnostic bundle only."""
import json, os, sys, subprocess, time, plistlib, shutil
from pathlib import Path
ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
work=Path(os.environ['QIUJI_TEST_WORK']).resolve()
uid,bid=sys.argv[1:]
assert bid=='com.youbilliards.w51checks'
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
cmd=json.loads((ev/'common.json').read_bytes())
cmd+=['TEST_ACTION=test-without-building','TEST_LOG='+str(ev/'device.log'),'TEST_JUNIT='+str(ev/'device.xml'),'TEST_RESULT_BUNDLE='+str(ev/'device.xcresult')]
(ev/'devicecmd.json').write_text(json.dumps(cmd))
try:
    with (ev/'make-device.log').open('w') as log:
        test=subprocess.run(cmd,cwd=work/'source',stdout=log,stderr=subprocess.STDOUT,timeout=230)
    print('test exit',test.returncode,flush=True)
    installed=apps('installed.txt')
    if bid in installed.split():
        for mode in ['native','direct']:
            device(mode+'-pull.txt',['copy','from','--domain-type','appDataContainer','--domain-identifier',bid,'--source','Documents/W51/'+mode+'.json','--destination',str(ev/(mode+'.json'))],40,False)
            if (ev/(mode+'.json')).exists():
                rec=json.loads((ev/(mode+'.json')).read_bytes())
                print(mode,rec['status'],rec['pid'],len(rec.get('events',[])),rec.get('current'),rec.get('rest'),flush=True)
    test.check_returncode()
finally:
    if (ev/'device.xcresult').exists():
        clone=work/'w51.xcresult'
        subprocess.run(['cp','-cR',str(ev/'device.xcresult'),str(clone)],check=True)
        for mode in ('summary','tests'):
            run(mode+'.json',['xcrun','xcresulttool','get','test-results',mode,'--path',str(clone)],False)
