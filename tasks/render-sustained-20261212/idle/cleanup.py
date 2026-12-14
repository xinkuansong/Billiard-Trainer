"""Confirm the two experiment packages are absent across a simulator restart."""
import json,os,subprocess,time
from pathlib import Path

if not __debug__:
    raise RuntimeError('Requires assertions')
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
uid=os.environ['QIUJI_SIMULATOR_UDID']
assert uid=='4F00E012-1FA4-4F08-97E0-1B41160A63CC'
ours={}
for suffix in ['touch','write']:
    name='com.youbilliards.isolatedidle'+suffix
    ours[name+'.uitests.xctrunner']='IdleUITests-Runner'
    ours[name]='IdleProbe'

def sim(action,*args,check=True):
    return subprocess.run(['xcrun','simctl',action,uid,*args],capture_output=True,check=check)

def status():
    items=json.loads(subprocess.check_output(['plutil','-convert','json','-o','-','--','-'],input=sim('listapps').stdout))
    out={}
    for key,expected in ours.items():
        exists=sim('get_app_container',key,'app',check=False).returncode==0
        if key in items or exists:
            assert exists and items[key]['CFBundleExecutable']==expected and items[key]['CFBundleIdentifier']==key
            out[key]=expected
    return out

steps=[]
for cycle in range(3):
    sim('bootstatus','-b')
    try:
        initial=status()
        changes={key:sim('uninstall',key).returncode for key in initial}
        if changes:time.sleep(12)
        final=status()
        steps.append(dict(before=initial,uninstall=changes,after=final))
        (ev/'verification.json').write_text(json.dumps(steps,indent=2))
        print(steps[-1],flush=True)
        assert not final
        if not initial:break
    finally:
        sim('shutdown')
assert not steps[-1]['before']
