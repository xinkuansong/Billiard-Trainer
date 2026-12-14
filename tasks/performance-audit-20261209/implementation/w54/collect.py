"""Drive one isolated iOS pan with either a first diagnostic trace or a changed candidate."""
from pathlib import Path
import sys,os,subprocess,json,shutil
base=Path(__file__).resolve().parent
d=Path(sys.argv[1]).resolve()
uid=sys.argv[2]
run=Path((d/'run.txt').read_text().strip())
read=lambda p:json.loads(p.read_bytes())
assert read(run/'run.json')['hold'] and not (d/'device.log').exists()
assert 'TEST BUILD SUCCEEDED' in (d/'build.log').read_text()
assert '-v50.inMemoryStore' in (run/'work/source/CuePhysUITests/V52DailyClearanceUITests.swift').read_text().split('func testW51PhysicalPan()')[1]
env=dict(os.environ,QIUJI_TEST_EVIDENCE=str(d),QIUJI_TEST_WORK=str(run/'work'),PROFILE={'trace':'1','system':'system'}.get(sys.argv[3],'0'))
def runpython(*args,log=None):
    subprocess.run([sys.executable,'-B','-u',*args],check=True,env=env,stdout=log,stderr=subprocess.STDOUT)
runpython(base/'run_gesture.py',uid,'com.youbilliards.w54checks')
runpython(base/'finish.py',d,uid)
obs=read(d/'direct.json')
if env['PROFILE']!='0':
    if env['PROFILE']=='1':assert obs['pid']==read(d/'armed.json')['pid']
    assert (d/'first.trace').exists() and 'Output file saved' in (d/'record.log').read_text()
    # No pseudo input times. Keep app times unchanged and only expose the real gesture as one window.
    x=[e for e in obs['events']if e['type']=='aim']
    obs['samples']=[dict(n=1,release=obs['release'],inputs=[{'sent':e['t']}for e in x])]
    (d/'state.json').write_text(json.dumps(obs))
    with (d/'export.log').open('w')as log:
        runpython(base.parent/'w51/export.py',d,log=log)
        runpython(base.parent/'w51/export.py',d,'display-surface-queue','metal-gpu-intervals','metal-command-buffer-completed','display-compositor-events-interval','display-compositor-interval','display-events-interval','ca-client-buffer-wait-interval','ca-client-presented-handler',log=log)
