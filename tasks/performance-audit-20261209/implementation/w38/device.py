"""Install a fresh, independent diagnostic bundle. Never replace a preexisting app."""
from pathlib import Path
import json,os,sys,time,subprocess,plistlib

ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
app=Path(os.environ['QIUJI_TEST_WORK']).resolve()/'DerivedData/Build/Products/Debug-iphoneos/CuePhys.app'
uid,bid=sys.argv[1:]
assert bid=='com.youbilliards.lampmotion1212'
for package in [app,*app.glob('PlugIns/*.appex')]:
    bundle=plistlib.loads((package/'Info.plist').read_bytes())['CFBundleIdentifier']
    assert (bundle==bid if package==app else bundle.startswith(bid+'.'))
    info=plistlib.loads(subprocess.check_output(['codesign','-d','--entitlements',':-',str(package)],stderr=subprocess.DEVNULL))
    assert info['application-identifier'].endswith('.'+bundle)
    assert not any(k in info for k in ['com.apple.security.application-groups','com.apple.developer.associated-domains'])
    assert all(g.endswith('.'+bundle) for g in info.get('keychain-access-groups',[]))
    raw=(package/'embedded.mobileprovision').read_bytes()
    profile=plistlib.loads(raw[raw.index(b'<?xml'):raw.index(b'</plist>')+8])
    assert uid in profile['ProvisionedDevices']
def run(name,cmd,must=True):
    print(name,flush=True)
    p=subprocess.run(cmd,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
    (ev/name).write_text(p.stdout)
    if must:p.check_returncode()
    return p
def device(name,sub,args=(),timeout=20,must=True):
    return run(name,['xcrun','devicectl','device',*sub.split(),'--device',uid,'--timeout',str(timeout),*args],must)
domain=['--domain-type','appDataContainer','--domain-identifier',bid]
run('codesign.txt',['codesign','--verify','--deep',str(app)])
run('uuid.txt',['xcrun','dwarfdump','--uuid',str(app/'CuePhys')])
def original(name):
    pre=device(name,'info apps',['--search','com.youbilliards']).stdout
    assert bid not in pre and 'com.youbilliards.cuephys ' in pre
original('pre.txt')
details=device('connection.txt','info details').stdout
assert 'Transport Type: localNetwork' in details and 'Pairing State: paired' in details
def unlocked():
    for j in range(45):
        test=device(f'lock{time.time_ns()}.txt','info lockState',[],10,False)
        if test.returncode==0 and 'passcodeRequired: false' in test.stdout:return
        if j==0:print("Waiting for device unlock",flush=True)
        time.sleep(3)
    raise RuntimeError('locked')
unlocked()
args=json.loads((ev/'args.json').read_text())
device('install.txt','install app',[str(app)],180)
try:
    for key in ['E1']:
        unlocked()
        legacy=key.startswith('A')
        launches=ev/(key+'-launch.json')
        device(key+'-launch.txt','process launch',['--terminate-existing','--json-output',str(launches),bid,'--',*args],45)
        pid=json.loads(launches.read_text())['result']['process']['processIdentifier']
        assert int(pid)>0
        print(key,pid,flush=True)
        source='Documents/Live-'+str(pid)
        time.sleep(17)
        for i in range(18):
            p=device(f'{key}-list{i}.txt','info files',domain+['--subdirectory',source,'--no-recurse'],12,False)
            if 'done.json' in p.stdout:break
            time.sleep(1.6)
        dest=ev/key
        device(key+'-pull.txt','copy from',domain+['--source',source,'--destination',str(dest)],70)
        start=json.loads((dest/'started.json').read_text())
        assert start==dict(pid=pid,legacy=legacy)
        report=json.loads((dest/'done.json').read_text())
        print(report,flush=True)
        if report['status']!='complete':
            raise RuntimeError(report)
        assert report['pid']==pid
        data=json.loads((dest/'motion.json').read_text())['events']
        print('drawables and receipts',*[sum(x['k']==k for x in data) for k in ['input','get','on']],flush=True)
        if not any(x['k']=='on' and x['t']>0 for x in data):break
finally:
    device('remove.txt','uninstall app',[bid],40)
    original('after.txt')
assert all((ev/key/'motion.json').exists() for key in ('E1',))
