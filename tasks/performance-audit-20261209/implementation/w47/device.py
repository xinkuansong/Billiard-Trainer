"""Run the two callback replays without XCUITest. Only this disposable ID is writable."""
import sys,os,hashlib,subprocess,json,time,plistlib
from pathlib import Path
uid,root,action=sys.argv[1:4]
home=Path(root).resolve()
ev=Path((home/'run.txt').read_text().strip())/'evidence'
bid='com.youbilliards.w47checks'
app=ev.parent/'work/DerivedData/Build/Products/Debug-iphoneos/CuePhys.app'
def hashFile(f): return hashlib.sha256(f.read_bytes()).hexdigest()
def call(cmd,*extra,timeout=18):
    c=['xcrun','devicectl','device',*cmd.split(),'--device',uid,'--timeout',str(timeout),*extra]
    r=subprocess.run(c,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
    if r.returncode: raise RuntimeError(r.stdout[:1300])
    return r.stdout
def apps():return call('info apps','--search','com.youbilliards')
def check():
    rows=apps()
    assert 'com.youbilliards.cuephys ' in rows and 'com.youbilliards.w46preview ' in rows
    return rows
def unlocked():
    if 'passcodeRequired: false' not in call('info lockState'):raise RuntimeError("iPad locked")
def fetch(name,dest):
    call('copy from','--domain-type','appDataContainer','--domain-identifier',bid,'--source','Documents/DailyReplay47'+name,'--destination',str(dest),timeout=40)
if action in ('install','combined','visual','display','idleNative'):
    kind='native' if action=='install' else action
    target=home if action=='install' else home/kind
    meta=json.loads((home/kind/'summary.json').read_bytes())
    assert meta['CFBundleIdentifier']==bid and hashFile(app/'CuePhys')==meta['digest']
    assert plistlib.loads((app/'Info.plist').read_bytes())['CFBundleIdentifier']==bid
    info=call('info details')
    assert 'Transport Type: localNetwork' in info and 'iPad (A16)' in info
    (home/'device.txt').write_text('\n'.join(l for l in info.splitlines() if any(k in l for k in ['Transport Type','OS Version','Marketing Name','Pairing State','Device State','Device Reality'])))
    rows=check()
    if action in ('install','display'):
        assert bid not in rows
        (target/'before.txt').write_text(rows)
    else:
        assert bid in rows and (home/'install.json').exists() and bid not in (home/'before.txt').read_text()
        assert (home/'A/result/state.json').exists() and (home/'B/result/state.json').exists()
    unlocked()
    print(call('install app',str(app),'--json-output',str(target/'install.json'),timeout=180)[:95])
    rows=check()
    assert bid in rows
    (target/'installed.txt').write_text(rows)
elif action in ('A','B','C','VA','VB','VC','VN'):
    proof=home/'display' if action=='VC' else home/'idleNative' if action=='VN' else home
    assert bid in check() and (proof/'install.json').exists()
    unlocked()
    out=home/action
    out.mkdir()
    args=json.loads((ev/'args.json').read_bytes())
    if action in ('A','VA'):args+=['-w47Control']
    assert '-v50.inMemoryStore' in args and '-v53.authenticatedProfileFixture' in args
    print(call('process launch','--terminate-existing','--json-output',str(out/'launch.json'),bid,'--',*args,timeout=32))
    pid=json.loads((out/'launch.json').read_bytes())['result']['process']['processIdentifier']
    time.sleep(18)
    for i in range(7):
        dest=out/('read'+str(i)+'.json')
        fetch('/state.json',dest)
        d=json.loads(dest.read_bytes())
        print(pid,d['pid'],d['status'],len(d['steps']))
        if d['pid']!=pid:raise RuntimeError('stale output')
        if d['status'] not in ['entered','released']:break
        time.sleep(3)
    fetch('',out/'result')
    saved=json.loads((out/'result/state.json').read_bytes())
    assert saved==d and d['control']==(action in ('A','VA'))
    print(d['counts'])
    assert d['status']=='done'
elif action in ('cleanup','finish'):
    if action=='finish':home=home/'display'
    assert (home/'install.json').exists() and bid in check() and bid not in (home/'before.txt').read_text()
    print(call('uninstall app',bid,timeout=50))
    rows=check()
    assert bid not in rows
    (home/'after.txt').write_text(rows)
else:raise ValueError(action)
