"""Install a fresh, independent diagnostic bundle. Never replace a preexisting app."""
from pathlib import Path
import json,os,sys,time,subprocess,plistlib

ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
app=Path(os.environ['QIUJI_TEST_WORK']).resolve()/'DerivedData/Build/Products/Debug-iphoneos/CuePhys.app'
uid,bid=sys.argv[1:]
assert bid=='com.youbilliards.lampcheck1212'
import hashlib
assert hashlib.sha256((app/'ResponseProbe.bin').read_bytes()).hexdigest()=='c4b07558ace9d661747685d9e7cbbfce9159df9e3703b6b0fbe29103fc0bd9c7'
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
# Another active benchmark needs exclusive foreground access.
for n in range(90):
    snap=device(f'check{n}.txt','info apps',['--search','com.youbilliards']).stdout
    if 'com.youbilliards.lampmotion1212' not in snap:break
    time.sleep(3)
else:raise RuntimeError("other test in progress")
original('before-install.txt')
device('install.txt','install app',[str(app)],180)
try:
    for key in ('A1','B1','B2','A2'):
        unlocked()
        baseline=key.startswith('A')
        screens=key.endswith('2')
        flags=(['-baseW30'] if baseline else [])+(['-captureAfter'] if screens else [])
        launches=ev/(key+'-launch.json')
        device(key+'-launch.txt','process launch',['--terminate-existing','--json-output',str(launches),bid,'--',*args,*flags],45)
        pid=json.loads(launches.read_text())['result']['process']['processIdentifier']
        assert int(pid)>0
        print(key,pid,flush=True)
        source='Documents/Live-'+str(pid)
        time.sleep(18)
        def wait_for(filename,tries):
            for i in range(tries):
                p=device(f'{key}-{filename}{i}.txt','info files',domain+['--subdirectory',source,'--no-recurse'],7,False)
                if filename+'.json' in p.stdout:return True
                time.sleep(.9)
            return False
        ok=wait_for('done',24)
        if screens and ok:
            def capture(pose):
                device(key+pose+'.txt','capture screenshot',['--destination',str(ev/(key+pose+'.png'))],6,False)
            if 'phase1.json' in (sorted(ev.glob(key+'-done*.txt'),key=lambda p:p.stat().st_mtime_ns)[-1]).read_text():
                capture('third')
                if wait_for('readyFirst',16):capture('first')
        dest=ev/key
        device(key+'-pull.txt','copy from',domain+['--source',source,'--destination',str(dest)],60)
        start=json.loads((dest/'started.json').read_text())
        assert start==dict(pid=pid,baseline=baseline)
        done=json.loads((dest/'done.json').read_text())
        print(done,flush=True)
        assert done['status']=='complete' and done['pid']==pid
        data=json.loads((dest/'motion.json').read_text())['events']
        counts=[sum(x['k']==k for x in data) for k in ('input','get','on')]
        print('inputs and receipts',counts,flush=True)
        assert counts[0]==144 and any(x['k']=='on' and x['t']>0 for x in data)
        ends=[x for x in data if x['k'] in ('after','before')]
        assert len(ends)==4 and all(x['foreground'] and x['shaderOK'] and x['thermal']<2 for x in ends)
finally:
    device('remove.txt','uninstall app',[bid],40)
    original('after.txt')
