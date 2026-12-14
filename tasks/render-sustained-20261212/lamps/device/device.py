"""Install a fresh, independent diagnostic bundle. Never replace a preexisting app."""
from pathlib import Path
import json,os,sys,time,subprocess,plistlib

ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
app=Path(os.environ['QIUJI_TEST_WORK']).resolve()/'DerivedData/Build/Products/Debug-iphoneos/CuePhys.app'
uid,bid=sys.argv[1:]
assert bid=='com.youbilliards.lampcheck1212'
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
        time.sleep(3)
    raise RuntimeError('locked')
unlocked()
args=json.loads((ev/'args.json').read_text())
device('install.txt','install app',[str(app)],180)
unlocked()
device('launch.txt','process launch',['--json-output',str(ev/'launch.json'),bid,'--',*args],40)
pid=json.loads((ev/'launch.json').read_text())['result']['process']['processIdentifier']
assert int(pid)>0
print('PID',pid,flush=True)
time.sleep(15)
for i in range(22):
    p=device(f'list{i}.txt','info files',domain+['--subdirectory','Documents/Lamps','--no-recurse'],15,False)
    if 'done.json' in p.stdout:break
    time.sleep(3)
for i in range(2):
    dest=ev/('Lamps' if not i else 'Lamps-recovery')
    res=device(f'pull{i}.txt','copy from',domain+['--source','Documents/Lamps','--destination',str(dest)],150,False)
    if res.returncode==0 and (dest/'started.json').exists():break
else:raise RuntimeError('preserve isolated container for evidence recovery')
assert json.loads((dest/'started.json').read_text())['pid']==pid
device('remove.txt','uninstall app',[bid],40)
original('after.txt')
report=json.loads((dest/'done.json').read_text())
print(report,flush=True)
assert report['pid']==pid and report['status']=='complete'
