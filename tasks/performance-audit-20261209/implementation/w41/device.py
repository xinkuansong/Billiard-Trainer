"""Drive one native gesture only after the UI test runner starts. Profile the diagnostic bundle only."""
import json, os, sys, subprocess, time, plistlib, shutil
from pathlib import Path
ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
work=Path(os.environ['QIUJI_TEST_WORK']).resolve()
uid,bid=sys.argv[1:]
assert bid=='com.youbilliards.lampmotion1212'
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
assert bid not in before and 'com.youbilliards.cuephys ' in before
for n in range(45):
    if 'passcodeRequired: false' in device(f'lock{n}.txt',['info','lockState'],10,False):break
    if not n: print('Waiting for device unlock',flush=True)
    time.sleep(3)
else:raise RuntimeError('locked')
cmd=[x for x in json.loads((ev/'buildcmd.json').read_text()) if not x.startswith(('TEST_ACTION=','TEST_LOG=','TEST_JUNIT='))]
cmd+=['TEST_ACTION=test-without-building','TEST_LOG='+str(ev/'device.log'),'TEST_JUNIT='+str(ev/'device.xml'),'TEST_RESULT_BUNDLE='+str(ev/'device.xcresult')]
(ev/'devicecmd.json').write_text(json.dumps(cmd))
args=json.loads((ev/'args.json').read_text())
trace=work/'first.trace'
prof=['xcrun','xctrace','record','--device',uid,'--template','Metal System Trace','--instrument','Points of Interest','--time-limit','34s','--output',str(trace),'--launch','--',bid,*args]
(ev/'trace-cmd.json').write_text(json.dumps(prof))
print('Start selected test',flush=True)
code=tr=None
try:
    with (ev/'make-device.log').open('w') as log:
        ui=subprocess.Popen(cmd,cwd=work/'source',stdout=log,stderr=subprocess.STDOUT)
        try:
            start=time.monotonic()
            while ui.poll() is None and time.monotonic()-start<200:
                path=ev/'device.log'
                logtext=path.read_text(errors='replace') if path.exists() else ''
                if 'W41 awaiting isolated app' in logtext or "testWave41Onset]' started." in logtext:
                    assert bid in apps('installed.txt').split()
                    print('Test started. Launch isolated app via Metal System Trace',flush=True)
                    with (ev/'trace.log').open('w') as out:
                        tr=subprocess.run(prof,stdout=out,stderr=subprocess.STDOUT,timeout=170).returncode
                    print('trace exit',tr,flush=True)
                    break
                time.sleep(.5)
        finally:
            code=ui.wait(timeout=240)
            print('test exit',code,flush=True)
finally:
    if trace.exists():shutil.move(str(trace),ev/trace.name)
    installed=apps('tested.txt')
    try:
        if bid in installed.split():
            device('pull.txt',['copy','from','--domain-type','appDataContainer','--domain-identifier',bid,
                '--source','Documents/WakeTrace39','--destination',str(ev/'T1')],80,False)
    finally:
        for ident in [runner,bid]:
            if ident in installed.split() and ident not in before.split():
                device('remove-'+ident+'.txt',['uninstall','app',ident],45,False)
        after=apps('after.txt')
        assert bid not in after and 'com.youbilliards.cuephys ' in after
    if (ev/'device.xcresult').exists():
        clone=work/'inspect.xcresult'
        subprocess.run(['cp','-cR',str(ev/'device.xcresult'),str(clone)],check=True)
        for mode in ('summary','tests'):
            run(mode+'.json',['xcrun','xcresulttool','get','test-results',mode,'--path',str(clone)],False)
s=json.loads((ev/'summary.json').read_text())
assert code==0 and s['passedTests']==1 and s['failedTests']==s['skippedTests']==0 and 'testWave41Onset' in (ev/'tests.json').read_text()
e=json.loads((ev/'T1/motion.json').read_text())['events']
print('counts', {k:sum(r['k']==k for r in e) for k in ['input','issued','will','on','pan41','failed']})
assert tr==0 and json.loads((ev/'T1/done.json').read_text())['status']=='complete'
assert any(r['k']=='input' for r in e) and not any(r['k']=='failed' for r in e)
