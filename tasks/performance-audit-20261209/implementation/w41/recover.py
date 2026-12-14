"""Use the unchanged signed binaries after runner initialization timed out. Never replay a started pan."""
from pathlib import Path
import sys,os,json,shutil,hashlib
root=Path(__file__).resolve().parent
old,stage=map(Path,sys.argv[1:])
old=old.resolve()
prior=old.parent
assert 'Timed out while enabling automation mode' in (old/'device.log').read_text()
assert 'Test Case ' not in (old/'device.log').read_text() and not (old/'first.trace').exists() and not (old/'T1/motion.json').exists()
record=json.loads((prior/'run.json').read_text())
assert record['state']=='failed' and record['task']=='daily-w41-native-onset'
new=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
(stage/'run.txt').write_text(str(new.parent)+'\n')
print(new,flush=True)
for name in ('LampMotion.swift','Surface.swift','probe.py','gesture.swift','gesture.py','records.swift','projection.swift','args.json',
             'setup.py','before.json','identity0.json','identity1.json','buildcmd.json','run.py','device.py','resume.py','probe1.py'):
    assert hashlib.sha256((old/name).read_bytes()).hexdigest()==record['evidence_sha256'][name]
    shutil.copyfile(old/name,new/name)
shutil.copyfile(__file__,new/'recover.py')
(new/'source-run.txt').write_text(prior.name+'\n')
uid=next(x.split('id=')[1]for x in json.loads((old/'buildcmd.json').read_text())if x.startswith('TEST_DESTINATION='))
sys.argv=[str(old/'device.py'),uid,'com.youbilliards.lampmotion1212']
s=(old/'device.py').read_text()
s=s.replace("work=Path(os.environ['QIUJI_TEST_WORK']).resolve()","scratch=Path(os.environ['QIUJI_TEST_WORK']).resolve()\nwork=prior/'work'")
s=s.replace("trace=work/","trace=scratch/").replace("clone=work/","clone=scratch/")
s=s.replace("print('Start selected test',flush=True)",'''for name in ('CuePhys.uuid','CuePhysUITests-Runner.uuid'):
    assert (ev/name).read_bytes()==(old/name).read_bytes()
print("Identical UUIDs, installing private app first",flush=True)''')
s=s.replace("    with (ev/'make-device.log')","""    device('install.txt',['install','app',str(prod/'CuePhys.app')],150)
    print('Start UI test runner',flush=True)
    with (ev/'make-device.log')""")
(new/'resumed-device.py').write_text(s)
exec(compile(s,'resumed-device.py','exec'),dict(prior=prior,old=old))
