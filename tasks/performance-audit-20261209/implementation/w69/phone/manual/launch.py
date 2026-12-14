import gate as g
from gate import *
from fetch import fetch
import time
ev=g.ev=out/'device'
prior=read(out.parent/'performance-w69-phone-20261214/landscape/device/manual/state.json')
from delayed import launchCheck,receipt
launchCheck()
pidset=[]
def start(mode):
    existing=pidset.copy()
    if '--phone-idle' in sys.argv:
        owned=read(ev/'conflict/owned.json')['result']['apps']
        main,=[item for item in owned if item['bundleIdentifier']=='com.youbilliards.cuephys']
        assert main['bundleContainerPath']+'/CuePhys.app/CuePhys' in (ev/'concurrent.txt').read_text() and '63301 ' in (ev/'concurrent.txt').read_text()
        existing.append(63301)
    folder=mode
    if 'restart' in sys.argv:
        assert mode=='manual'
        folder='new-table'
        old=read(ev/'manual/confirmed.json')['head']['pid']
        existing.append(old)
        pidset.append(old)
    check(folder,existing)
    path=ev/folder
    path.mkdir()
    verify=mode=='verify'
    args=['-hands69Verify'] if verify else []
    save(path/'args.json',args)
    device(path/'launch.log','process launch','--terminate-existing','--json-output',str(path/'launch.json'),bid,*(['--']+args if args else []),timeout=45)
    pid=read(path/'launch.json')['result']['process']['processIdentifier']
    assert pid>0 and pid not in pidset
    pidset.append(pid)
    print(mode,pid,flush=True)
    time.sleep(26 if verify else 13)
    for i in range(15):
        pull(path,'state66.json',path/f'state{i}.json')
        s=read(path/f'state{i}.json')
        if s['pid']==pid and s['status']not in (['entered','manualStock','manualR21']if verify else ['entered']):break
        time.sleep(2)
    assert s['pid']==pid
    save(path/'state.json',s)
    print(s['status'],s.get('size'),s.get('selectedFPS'),flush=True)
    if verify:assert s['status']=='checked'
    else:assert s['status']==prior['status']
    assert all(s[k]==prior[k]for k in ['native','bounds','size','selectedFPS','hdr','msaa','choice'])
    assert s['ready69']['shas']==prior['ready69']['shas']
    r=s['samples'][0]
    assert r['board']==prior['samples'][0]['board'] and len(r['board'])==16 and not r['first'] and r['shot']==0 and not r['playing']
    if not verify:
        pull(path,'Hands69/latest.json',path/'first.json')
        time.sleep(2.25)
    report=fetch(path,mode,pid)
    last=read(path/'readings.json')[-1]
    assert last['active']and last['attached']and last['selected']==60 and last['mode3D']and last['level']>0 and last['power']>0
    assert not report['issues'] and report['energyReadings']['n']>=2
    if verify:
        assert all(report['count'].get(k)==1 for k in ('verifyBegin','strike','contact','stop','verifyEnd'))
        assert report['count'].get('aim')==24
        for k in ['stroke','rolling','turn','table','tail']:
            assert any(w['phase']==k and w['frames']>=2 for w in report['windows']),k
    else:
        first=read(path/'first.json')
        assert first['session']==report['head']['session']and first['seq']<report['head']['seq']
        assert last['shots']==0 and report['count'].get('strike',0)==0 and not last['playing']
    save(path/'confirmed.json',dict(head=report['head'],last=last,sha=s['ready69']['shas']))
    receipt(mode,folder)
    print(mode,'confirmed',flush=True)
if __name__=='__main__':
    if 'manual' in sys.argv[2:]:
        pidset.append(read(ev/'verify/confirmed.json')['head']['pid'])
    else:start('verify')
    start('manual')
    assert inventorySet(inventory('new-after.txt' if 'restart' in sys.argv else 'after.txt'))==inventorySet((ev/'installed.txt').read_text())
