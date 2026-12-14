"""Install only the disposable signed W49 build. Baseline and candidate share it."""
import sys,subprocess,json,plistlib,time,hashlib
from pathlib import Path
uid,root,action=sys.argv[1:4]
home=Path(root).resolve()
run=Path((home/'run.txt').read_text().strip())
bid='com.youbilliards.w49checks'
app=run/'work/DerivedData/Build/Products/Debug-iphoneos/CuePhys.app'
read=lambda p:json.loads(p.read_bytes())
def call(cmd,*extra,timeout=18):
    c=['xcrun','devicectl','device',*cmd.split(),'--device',uid,'--timeout',str(timeout),*extra]
    r=subprocess.run(c,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
    if r.returncode: raise RuntimeError(r.stdout[:1500])
    return r.stdout
def inventory():
    rows=call('info apps','--search','com.youbilliards')
    assert 'com.youbilliards.cuephys ' in rows and 'com.youbilliards.w46preview ' in rows
    return rows
def unlocked():
    if 'passcodeRequired: false' not in call('info lockState'):raise RuntimeError("iPad locked")
def fetch(dest):
    call('copy from','--domain-type','appDataContainer','--domain-identifier',bid,'--source','Documents/DailyReplay47/state.json','--destination',str(dest),timeout=30)
if action=='install':
    meta=read(home/'summary.json')
    assert meta['CFBundleIdentifier']==bid and hashlib.sha256((app/'CuePhys').read_bytes()).hexdigest()==meta['digest']
    assert plistlib.loads((app/'Info.plist').read_bytes())['CFBundleIdentifier']==bid
    info=call('info details')
    assert 'Transport Type: localNetwork' in info and 'iPad (A16)' in info and 'Pairing State: paired' in info
    (home/'device.txt').write_text('\n'.join(l for l in info.splitlines() if any(k in l for k in ['Transport Type','OS Version','Marketing Name','Pairing State','Device State','Device Reality'])))
    rows=inventory()
    assert bid not in rows
    (home/'before.txt').write_text(rows)
    unlocked()
    print(call('install app',str(app),'--json-output',str(home/'install.json'),timeout=180)[:64])
    rows=inventory()
    assert bid in rows
    (home/'installed.txt').write_text(rows)
elif action in ('A','B','C','D'):
    assert bid in inventory() and (home/'install.json').exists()
    unlocked()
    out=home/action
    out.mkdir()
    args=read(run/'evidence/args.json')
    if action=='A':args+=['-w49Baseline']
    assert '-v50.inMemoryStore' in args and '-v53.authenticatedProfileFixture' in args
    print(call('process launch','--terminate-existing','--json-output',str(out/'launch.json'),bid,'--',*args,timeout=32))
    pid=read(out/'launch.json')['result']['process']['processIdentifier']
    time.sleep(19 if action=='A' else 22)
    for i in range(8):
        f=out/('state'+str(i)+'.json')
        fetch(f)
        d=read(f)
        print(pid,d['pid'],d['status'],len(d['steps']))
        assert d['pid']==pid,'output belongs to a different process'
        if d['status']!='entered':break
        time.sleep(3)
    (out/'state.json').write_bytes(f.read_bytes())
    assert d['status']=='done' and d['legacy']==(action=='A') and not d['control']
elif action=='cleanup':
    assert (home/'install.json').exists() and bid in inventory() and bid not in (home/'before.txt').read_text()
    print(call('uninstall app',bid,timeout=50))
    rows=inventory()
    assert bid not in rows
    (home/'after.txt').write_text(rows)
else:raise ValueError(action)
