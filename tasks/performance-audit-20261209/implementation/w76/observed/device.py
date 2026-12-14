"""W76: one signed native host, four controlled launches. No automatic retry."""
from pathlib import Path
import json,sys,hashlib,shutil,subprocess,time,plistlib
if not __debug__:raise RuntimeError('assertions required')
obs=Path(__file__).resolve().parent
h=obs.parent
out=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
assert out==Path.cwd()/'output/performance-daily-wave76-observed-20261214'
src=(h.parent/'w55/device.py').read_text()
exec(src[src.index('def read('):src.index('def freeze()')])
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
bid='com.youbilliards.r23native'
previous=out.parent/'performance-daily-wave75-20261214'
origin=out.parent/'performance-daily-wave69-20261214/device'
ref=out.parent/'performance-daily-wave66-20261214/device/shot'
baseline=read(ref/'state.json')
control=read(origin/'B1/state.json')
pids=[]
def check(key):
    assert shutil.disk_usage(out).free>5*1024**3
    info=device(ev/(key+'-connection.txt'),'info details')
    assert all(x in info for x in ('Transport Type: localNetwork','Pairing State: paired','Device State: connected','iPad (A16)','UDID: '+uid))
    unlocked(key+'-lock.txt')
    apps=device(ev/(key+'-app.txt'),'info processes','--search','CuePhys')
    parse=lambda x:{l.strip()for l in x.splitlines()if l.strip().endswith('CuePhys.app/CuePhys')}
    assert {line for line in parse(apps) if int(line.split()[0]) not in pids}<=parse((previous/'app.txt').read_text()),'new CuePhys process'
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
assert run['hold'] and run['task']=='w76-observed' and run['state']=='complete' and 'BUILD SUCCEEDED'in(proof/'build.log').read_text()
f=read(proof/'frozen.json')
assert f==read(h/'frozen.json') and f['diagnostic']==bid
assert all(digest(Path(k))==v for k,v in (f['inputs']|read(proof/'tools.json')).items())
assert digest(proof/'probe.patch')==f['overlaySHA']
e=read(proof/'origin-offline.json')
assert e['inputs']==f['target'] and digest(proof/'origin-extra.patch')==e['extra']
assert digest(proof/'observed-identity.json')==digest(obs/'identity.json')
assert all(digest(Path(k))==v for k,v in read(obs/'identity.json').items())
assert all(read(proof/'delta.json')[k]['sha256']==v for k,v in e['output'].items())
import runpy
evaluate=runpy.run_path(str(proof/'origin-read.py'))['evaluate']
assert read(proof/'app.json')==dict(id=bid,sha=digest(prod/'CuePhys'))
assert plistlib.loads((prod/'Info.plist').read_bytes())['CFBundleIdentifier']==bid
args=read(proof/'args.json')
assert args==f['args']==read(origin/'B1/args.json')[:-1]==read(ref/'args.json') and '-daily.directRenderingTrial' not in args
assert all(x in args for x in ('-native66','-v50.inMemoryStore','-dailyClearance.resetState','-v53.authenticatedProfileFixture','-freeLayout.ephemeral','-dailyClearance.fixture=recommendationFullTable'))
subprocess.run(['codesign','--verify','--deep',prod],check=True)
ev=out/'device'
ev.mkdir()
check('first')
before=inventory('before.txt')
assert before==(out/'preinstall.txt').read_text() and bid not in before
assert 'com.youbilliards.cuephys 'in before and 'com.youbilliards.w64rack 'in before
start=[]
def shot(tag):
    check(tag)
    assert bid in inventory(tag+'-installed.txt').split()
    folder=ev/tag
    folder.mkdir()
    which=tag[0]
    configured=args+['-w76Origin','-w69Arm='+which]
    save(folder/'args.json',configured)
    device(folder/'launch.log','process launch','--terminate-existing','--json-output',str(folder/'launch.json'),bid,'--',*configured,timeout=45)
    pid=read(folder/'launch.json')['result']['process']['processIdentifier']
    print(tag,'native pid',pid,flush=True)
    assert pid not in pids and pid>0
    pids.append(pid)
    time.sleep(27)
    for i in range(10):
        path=folder/f'state{i}.json'
        pull(folder,'state66.json',path)
        s=read(path)
        assert s['pid']==pid
        if s['status'] not in ('entered','prepared'):break
        time.sleep(2)
    save(folder/'state.json',s)
    print(tag,s['status'],s.get('ready69',{}).get('shas'),flush=True)
    if s['status'] in ('done','aborted'):
        pull(folder,'block-'+str(pid)+'.json',folder/'block.json')
    assert s['status']=='done' and s['arm']==pid
    b=read(folder/'block.json')
    notes=evaluate(s['origin76'],b['inputs'])
    save(folder/'origin.json',notes)
    print(tag,'origin',notes,flush=True)
    assert notes['originOnlyClean']
    assert [e['action']for e in b['inputs']]==['strike','contact','stop','toThird']
    assert s['samples'][-1]['t']-b['inputs'][2]['t']>=7
    assert s['origin76']['events'][-1]['t']>=s['samples'][-1]['t']
    assert len(s['samples'])==len(control['samples'])==9
    assert all(not row['first'] and not row['playing'] and row['level']>.2 and
               row['brightness']==control['samples'][0]['brightness'] for row in s['samples'])
    assert all(row['pose']==control['samples'][-1]['pose'] and row['shot']==1 and row['target']=='_13'
               for row in s['samples'][2:])
    assert all(s[k]==baseline[k]for k in ['native','size','msaa','maxRate','choice','lights','lightState','cameraFOV','children','keys65','closeup'])
    for k in ['ready69','final69']:
        b=s[k]
        assert b['eligible23'] is True and all(b[key]==control[k][key] for key in ['geometry','fragment'])
        assert b['arm']==which and b['shas']==[f['B' if which=='B' else 'N']]
        assert len(b['slotBits'])==64 and b['capacity']==16 and b['lights']==2
    assert sorted(s['ready69']['byBall'].values())==list(range(16))
    assert all(s['ready69'][key]==control['ready69'][key] for key in ('slotBits','byBall'))
    assert all(q[12:15]==o[12:15] for q,o in zip(s['initial'][:16],control['initial'][:16]))
    assert all(x['active'] and x['attached'] and x['thermal']==0 and not x['lowPower'] and x['charging']==1 for x in s['samples'])
    ready=s['samples'][0]
    assert all(ready[k]==baseline['samples'][0][k] for k in ('board','pose','aim','velocity','first','target','shot','playing','moving','rate','brightness'))
    assert ready['velocity']==2 and ready['level']>.2 and not ready['first']
    assert [(x['phase'],x['rate'])for x in s['samples']]==[(x['phase'],x['rate'])for x in control['samples']]
    if start:
        assert all(s['ready69'][k]==start[0]['ready69'][k] for k in ('geometry','fragment'))
        assert abs(ready['level']-start[0]['samples'][0]['level'])<=0.03
    start.append(s)
    b=read(folder/'block.json')
    assert [e['action']for e in b['inputs']][:3]==['strike','contact','stop']
    assert ready['t']<b['inputs'][0]['t']<b['inputs'][2]['t']<s['tick']
    save(folder/'qualified.json',dict(pid=pid,arm=which,eligible=True,freeGiB=shutil.disk_usage(out).free/1024**3))
    print(tag,'done',len(b['events']),s['samples'][-1]['thermal'],flush=True)
assert f['order']==['A1','B1','B2','A2']
try:
    device(ev/'install.log','install app',str(prod),timeout=180)
    assert 'bundleID: '+bid in (ev/'install.log').read_text()
    shot('B0')
    assert len(start)==1
    save(ev/'check.json',dict(pid=pids[0],origin=read(ev/'B0/origin.json'),qualified=True,paired=False))
    start.clear()
    for tag in f['order']:shot(tag)
finally:
    if (ev/'install.log').exists() and 'bundleID: '+bid in (ev/'install.log').read_text():
        if bid in inventory('cleanup.txt').split():device(ev/'remove.log','uninstall app',bid,timeout=60)
        after=inventory('after.txt')
        save(ev/'close.json',dict(removed=bid not in after,same=after==before))
        print(read(ev/'close.json'),flush=True)
        assert bid not in after
