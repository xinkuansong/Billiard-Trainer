"""Install only a previously absent signed phone probe. Leave it for hands-on play."""
import gate as g
from gate import *
import plistlib,time
if not __debug__:raise RuntimeError('assertions required')
base=Path((out/'run.txt').read_text().strip())
child=Path((out/'landscape/run.txt').read_text().strip())
assert child.name=='15def2abdd8c42d79e70bcacd78ae8b5'
proof=child/'evidence'
prod=base/'work/DerivedData/Build/Products/Debug-iphoneos/CuePhys.app'
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
run=read(child/'run.json')
assert run['task']=='w69-phone' and run['state']=='complete' and run['hold'] and 'BUILD SUCCEEDED'in(proof/'build.log').read_text()
assert all(sha(Path(k))==v for k,v in read(proof/'identity.json').items())
assert all(sha(proof/k)==run['evidence_sha256'][k]for k in ['app.json','delta.json','args.json','phone.patch','probe.patch','frozen.json','identity.json'])
f=read(proof/'frozen.json')
assert sha(proof/'probe.patch')==f['overlaySHA']
assert all(read(proof/'delta.json')[k]['sha256']==v for k,v in read(proof/'target.json')['target'].items())
assert read(proof/'app.json')==dict(id=bid,sha=sha(prod/'CuePhys'))
info=plistlib.loads((prod/'Info.plist').read_bytes())
assert info['CFBundleIdentifier']==bid and info['CFBundleDisplayName']=='球迹满桌'
subprocess.run(['codesign','--verify','--deep',prod],check=True)
args=read(proof/'args.json')
assert args==read(out.parent/'performance-daily-wave69-20261214/device/A1/args.json')[:-1] and '-daily.directRenderingTrial' not in args
assert args[args.index('-renderFrameRate')+1]=='60' and '-v50.inMemoryStore' in args and '-native66' in args
initial=out/'device'
assert read(initial/'A1/state.json')['status']=='invalid start'
assert read(initial/'retained.json')['id']==bid and 'bundleID: '+bid in (initial/'install.log').read_text()
assert bid not in (initial/'before.txt').read_text() and bid in (initial/'installed.txt').read_text()
pids=[read(initial/k/'state.json')['pid'] for k in ['A1','manual']]
ev=g.ev=out/'landscape/device'
ev.mkdir(exist_ok=True)
check('first',pids)
before=inventory('before.txt')
assert before==(initial/'installed.txt').read_text() and bid in before and 'com.youbilliards.cuephys 'in before
assert not (ev/'install.log').exists()
device(ev/'install.log','install app',str(prod),timeout=180)
assert 'bundleID: '+bid in (ev/'install.log').read_text()
after=inventory('installed.txt')
assert inventorySet(after)==inventorySet(before)|{bid} and '球迹满桌' in after
save(ev/'retained.json',dict(id=bid,display=info['CFBundleDisplayName'],allExistingPreserved=True,sha=sha(prod/'CuePhys')))
print('updated own diagnostic',bid,flush=True)
def launch(tag):
    check(tag,pids)
    path=ev/tag
    path.mkdir()
    cmd=args+['-w69Arm='+tag[0]] if tag!='manual' else []
    save(path/'args.json',cmd)
    device(path/'launch.log','process launch','--terminate-existing','--json-output',str(path/'launch.json'),bid,*(['--']+cmd if cmd else []),timeout=45)
    pid=read(path/'launch.json')['result']['process']['processIdentifier']
    assert pid>0 and pid not in pids
    pids.append(pid)
    print(tag,'launch',pid,flush=True)
    time.sleep(27 if cmd else 13)
    for i in range(17):
        dest=path/f'state{i}.json'
        pull(path,'state66.json',dest)
        s=read(dest)
        if s['pid']==pid and s['status'] not in ('entered','prepared','awaitingForeground'):break
        time.sleep(2)
    assert s['pid']==pid
    save(path/'state.json',s)
    print(tag,s['status'],s.get('size'),s.get('ready69',{}).get('shas'),flush=True)
    if not cmd:
        assert s['status'] in ['manualR21','manualStock']
        assert len(s['samples'])==1 and len(s['samples'][0]['board'])==16
        assert not s['samples'][0]['first'] and not s['samples'][0]['playing'] and s['samples'][0]['shot']==0
        return s
    if s['status'] in ('done','aborted'):
        pull(path,'block-'+str(pid)+'.json',path/'block.json')
    assert s['status']=='done' and s['arm']==pid
    b=read(path/'block.json')
    assert [e['action']for e in b['inputs']]==['strike','contact','stop','toThird']
    assert s['native']=='LayoutAwareSceneView' and s['choice']=='_1' and s['msaa'] and s['selectedFPS']==60
    assert s['size']==[2622,1206] and all(abs(x-y*s['scale'])<=1 for x,y in zip(s['size'],s['bounds']))
    assert {tuple(e[k]for k in ('width','height'))for e in b['events']if e['event']=='get'}=={tuple(s['size'])}
    assert len(s['samples'])==9 and s['samples'][1]['rate']==60
    assert all(x['active'] and x['attached'] and x['thermal']==0 and not x['lowPower'] and x['charging']==1 and x['level']>.2 and not x['first']for x in s['samples'])
    assert all(x['shot']==1 and not x['playing'] and x['pose']==s['samples'][-1]['pose'] for x in s['samples'][2:])
    r=s['samples'][0]
    assert len(r['board'])==16 and r['target']=='_1' and r['velocity']==2 and r['shot']==0
    assert sorted(s['ready69']['byBall'].values())==list(range(16))
    for key in ['ready69','final69']:
        d=s[key]
        assert d['arm']==tag[0] and d['capacity']==16 and d['lights']==2 and len(d['slotBits'])==64
        assert d['shas']==s['ready69']['shas'] and len(d['shas'])==1
    if tag=='B1':
        assert s['ready69']['shas']==[f['B']]
        assert all(s[k]==a[k]for k in ['native','size','bounds','scale','msaa','maxRate','selectedFPS','hdr','choice','lights','lightState','cameraFOV','children','keys65','closeup'])
        assert all(s['ready69'][k]==a['ready69'][k]for k in ('geometry','fragment','slotBits','byBall'))
        assert all(x[12:15]==y[12:15] for x,y in zip(s['initial'][:16],a['initial'][:16]))
        assert all(r[k]==a['samples'][0][k]for k in ('board','pose','aim','velocity','first','target','shot','playing','moving','rate','brightness'))
        assert [(x['phase'],x['rate'])for x in s['samples']]==[(x['phase'],x['rate'])for x in a['samples']]
        assert abs(r['level']-a['samples'][0]['level'])<=.03
    save(path/'qualified.json',dict(pid=pid,originalArmMatch=s['ready69']['shas']==[f['N' if tag=='A1' else 'B']]))
    print(tag,'controlled',len(b['events']),r['level'],r['brightness'],flush=True)
    return s
a=launch('A1')
if a['ready69']['shas']==[f['N']]:
    b=launch('B1')
else:print('other hardware path, no B',flush=True)
m=launch('manual')
assert inventorySet(inventory('after.txt'))==inventorySet(after)
print('left ready for hands-on play',m['status'],flush=True)
