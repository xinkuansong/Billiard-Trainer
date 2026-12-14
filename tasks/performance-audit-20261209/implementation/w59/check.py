"""Launch just the isolated diagnostic app. The UI test runner is neither installed nor launched."""
from pathlib import Path
import sys,time,subprocess,json,plistlib
h=Path(__file__).resolve().parent
home=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
root=Path((home/'run.txt').read_text().strip())
ev=home/'reuse'
work=root/'work'
proof=root/'evidence'
assert 'TEST BUILD SUCCEEDED' in (ev/'build.log').read_text() and not (ev/'before.txt').exists()
bid='com.youbilliards.w59checks'
guard=(h/'collect.py').read_text().split("runner=bid",1)[1].split('try:\n    device(\'install-app.log\'')[0]
exec(("runner=bid"+guard).replace("('CuePhys',bid),('CuePhysUITests-Runner',runner)","('CuePhys',bid)"))
assert before==(home/'cached/after.txt').read_text()
args=json.loads((proof/'args.json').read_bytes())
assert '-v50.inMemoryStore' in args and '-v53.authenticatedProfileFixture'in args and '-daily.directRenderingTrial' not in args
def pull(path,out):
    device(out.name+'.log',['copy','from','--domain-type','appDataContainer','--domain-identifier',bid,'--source','Documents/'+path,'--destination',str(out)],45)
try:
    device('install-app.log',['install','app',str(prod/'CuePhys.app')],185)
    assert bid in apps('installed-app.txt').split()
    assert 'passcodeRequired: false' in device('lock-installed.txt',['info','lockState'])
    run('launch.log',['xcrun','devicectl','device','process','launch','--device',uid,'--timeout','40','--json-output',str(ev/'launch.json'),bid,'--',*args])
    pid=json.loads((ev/'launch.json').read_bytes())['result']['process']['processIdentifier']
    print('launched',pid)
    time.sleep(31)
    for i in range(6):
        dest=ev/f'state-{i}.json'
        pull('W51/state.json',dest)
        r=json.loads(dest.read_bytes())
        assert r['pid']==pid
        if r['status']!='entered':break
        time.sleep(3)
    print(r['status'])
    pull('W51',ev/'result')
    assert r['status']=='checked'
finally:
    if bid in apps('cleanup.txt').split():
        device('remove.txt',['uninstall','app',bid],50)
    assert before==apps('after.txt')
