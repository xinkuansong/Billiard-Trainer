"""W74: one separately signed diagnostic, one 79-event launch. No automatic retry."""
from pathlib import Path
import json,sys,hashlib,shutil,subprocess,time,plistlib
if not __debug__:raise RuntimeError('assertions required')
h=Path(__file__).resolve().parent
out=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
assert out==Path.cwd()/'output/performance-daily-wave74-20261214'
src=(h.parent/'w55/device.py').read_text()
exec(src[src.index('def read('):src.index('def freeze()')])
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
bid='com.youbilliards.w74direct'
previous=out.parent/'performance-daily-wave75-20261214'
origin=out.parent/'performance-daily-wave71-20261214/device'
def check(key):
    assert shutil.disk_usage(out).free>5*1024**3
    info=device(ev/(key+'-connection.txt'),'info details')
    assert all(x in info for x in ('Transport Type: localNetwork','Pairing State: paired','Device State: connected','iPad (A16)','UDID: '+uid))
    unlocked(key+'-lock.txt')
    apps=device(ev/(key+'-app.txt'),'info processes','--search','CuePhys')
    parse=lambda x:{l.strip()for l in x.splitlines()if l.strip().endswith('CuePhys.app/CuePhys')}
    assert parse(apps)<=parse((previous/'app.txt').read_text()),'new CuePhys process'
    for task in ('xcodebuild','xctrace'):
        assert subprocess.run(['pgrep','-x',task],stdout=subprocess.DEVNULL).returncode==1
if sys.argv[3:]==['--preflight']:
    ev=out
    assert not(out/'run.txt').exists()
    f=shutil.disk_usage(out).free/1024**3
    assert f>=9
    check('preBuild')
    pre=inventory('preinstall.txt')
    assert pre==(previous/'pre.txt').read_text() and bid not in pre
    save(out/'preflight.json',dict(device=uid,freeGiB=f,bid=bid))
    sys.exit()
assert sys.argv[3:]==['--window']
base=Path((out/'run.txt').read_text().strip())
proof=base/'evidence'
prod=base/'work/DerivedData/Build/Products/Debug-iphoneos/CuePhys.app'
run=read(base/'run.json')
assert run['hold'] and run['task']=='w74-direct' and run['state']=='complete' and 'BUILD SUCCEEDED'in(proof/'build.log').read_text()
f=read(proof/'frozen.json')
assert f==read(h/'frozen.json') and f['diagnostic']==bid
assert all(digest(Path(k))==v for k,v in (f['inputs']|read(proof/'analysis.json')).items())
assert digest(proof/'candidate.patch')==f['overlaySHA']
assert all(read(proof/'delta.json')[k]['sha256']==v for k,v in f['target'].items())
assert read(proof/'app.json')==dict(id=bid,sha=digest(prod/'CuePhys'))
assert plistlib.loads((prod/'Info.plist').read_bytes())['CFBundleIdentifier']==bid
args=read(proof/'args.json')
assert args==f['args']==read(origin/'B1/args.json')[:-1]+['-w74Arm=B','-daily.directRenderingTrial']
assert all(x in args for x in ('-native66','-v50.inMemoryStore','-dailyClearance.resetState','-v53.authenticatedProfileFixture','-freeLayout.ephemeral','-dailyClearance.fixture=recommendationFullTable'))
subprocess.run(['codesign','--verify','--deep',prod],check=True)
ev=out/'device'
ev.mkdir()
check('first')
before=inventory('before.txt')
assert before==(out/'preinstall.txt').read_text() and bid not in before
assert 'com.youbilliards.cuephys 'in before and 'com.youbilliards.w64rack 'in before
def drag():
    check('drag')
    assert bid in inventory('installed.txt').split()
    folder=ev/'direct'
    folder.mkdir()
    save(folder/'args.json',args)
    device(folder/'launch.log','process launch','--json-output',str(folder/'launch.json'),bid,'--',*args,timeout=45)
    pid=read(folder/'launch.json')['result']['process']['processIdentifier']
    print('direct pid',pid,flush=True)
    assert pid>0
    time.sleep(18)
    for i in range(10):
        path=folder/f'state{i}.json'
        pull(folder,'state66.json',path)
        s=read(path)
        assert s['pid']==pid
        save(folder/'state.json',s)
        if s['status'] not in ('entered','prepared'):break
        time.sleep(2)
    print(s['status'],s.get('ready69',{}).get('shas'),flush=True)
    if s['status'] in ('done','aborted'):
        pull(folder,'block-'+str(pid)+'.json',folder/'block.json')
    if s['status']=='done':
        for win in ('start','end'):
            pull(folder,win+'-'+str(pid)+'.png',folder/(win+'.png'))
    assert s['status']=='done' and s['arm']==pid
    assert s['native']=='DailyTableSurface' and s['direct74']=='DirectTableView'
    baseline=read(origin/'B1/state.json')
    for key in ['size','msaa','maxRate','choice','lights','lightState','children','keys65','closeup','cameraFOV','surfY','eye','forward','cue']:
        assert s[key]==baseline[key],key
    for k in ('start69','ready69','final69'):
        assert s[k]==baseline[k],k
    ready=s['samples'][1]
    assert all(ready[k]==baseline['samples'][1][k]for k in ('board','velocity','pose','aim','rate','target','shot','playing','moving','brightness'))
    assert all(x['active'] and x['attached'] and x['thermal']==0 and not x['lowPower'] and x['charging']==1 for x in s['samples'])
    z=s['steps']
    assert s['begin']<=z[0]['arrival']<z[-1]['end']<s['lift']<=s['released']<=s['tick']
    assert [u['delta']for u in z]==f['fixture'] and [u['aim']for u in z]==[u['aim']for u in baseline['steps']]
    block=read(folder/'block.json')
    assert block['events'] and not block['inputs']
    print('inputs',len(z),'solves',len(s['results71']),'rest',s['rest'],'level',ready['level'],flush=True)
try:
    device(ev/'install.log','install app',str(prod),timeout=180)
    assert 'bundleID: '+bid in (ev/'install.log').read_text()
    drag()
finally:
    if (ev/'install.log').exists() and 'bundleID: '+bid in (ev/'install.log').read_text():
        if bid in inventory('cleanup.txt').split():device(ev/'remove.log','uninstall app',bid,timeout=60)
        after=inventory('after.txt')
        save(ev/'close.json',dict(removed=bid not in after,same=after==before))
        print(read(ev/'close.json'),flush=True)
        assert bid not in after
