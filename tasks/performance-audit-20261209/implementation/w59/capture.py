"""Launch just the isolated diagnostic app. The UI test runner is neither installed nor launched."""
from pathlib import Path
import sys,time,subprocess,json,plistlib
h=Path(__file__).resolve().parent
home=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
root=Path((home/'run.txt').read_text().strip())
ev=home/'matched'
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
    cmd=['xcrun','xctrace','record','--device',uid,'--template','Metal System Trace','--instrument','Points of Interest','--time-limit','30s','--output',str(ev/'first.trace'),'--launch','--',bid,*args]
    (ev/'record.json').write_text(json.dumps(cmd))
    print('Recording 51 planned callbacks per condition',flush=True)
    with (ev/'record.log').open('w')as log:
        proc=subprocess.run(cmd,stdout=log,stderr=subprocess.STDOUT,timeout=180)
    pull('W51/state.json',ev/'state.json')
    raw=json.loads((ev/'state.json').read_bytes())
    print(raw['pid'],raw['status'],[len(z['accepted']) for z in raw['samples']],flush=True)
    assert raw['status']=='matched' and raw['native'] and not raw['direct']
    proc.check_returncode()
finally:
    if bid in apps('cleanup.txt').split():
        device('remove.txt',['uninstall','app',bid],50)
    assert before==apps('after.txt')
