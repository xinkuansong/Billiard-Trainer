"""Reuse the previous whole-scene harness. Only the two research surface sources change."""
from make import packet,factor,once
from pathlib import Path
import hashlib,json,os,subprocess,shutil
here=Path(__file__).resolve().parent
work=Path(os.environ['QIUJI_TEST_WORK'])
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
old=Path('output/local-test-runs/a7e8248e88c845c995929a94a1405c44')
def sha(x):return hashlib.sha256(x).hexdigest()
assert sha((pkg/'assets/table.usdz').read_bytes())==json.loads((here.parent/'lamps/materials.json').read_bytes())['model']
def load(k):
    data=(old/'evidence'/k).read_bytes()
    assert sha(data)==json.loads((old/'run.json').read_bytes())['evidence_sha256'][k]
    return data

for name in ['scene.py','SCENE.md','make.py','packet.metal']:shutil.copyfile(here/name,ev/name)
for k in ['W30-W.surface','balls.bin','plane.bin','response.bin','fold.bin','camera.bin']+['W30-'+k+'.json' for k in ['yaw','roll','spread','fade','edge','high','empty']]:
    (ev/k).write_bytes(load(k))
w=load('W30-W.surface').decode()

for key,source in [('F',factor(w)),('P',packet(w,2))]:
    (ev/f'W30-{key}.surface').write_text(source)
s=load('main.swift').decode().replace('["W","T","A"','["W","F","P"')
s=once(s,'["WW","WTA","TAW","AWT","WW","TWA","WAT","ATW","WW"]','["WW","WFP","FPW","PWF","WW","FWP","WPF","PFW","WW"]')
assert s.count('["W","F","P"')==4
import time
helpers=(here/'run.py').read_text()
exec(helpers[helpers.index('def utilization'):helpers.index('history=[]')])
def before(mode):
    if mode=='validate':return
    history=[]
    for _ in range(90):
        history.append(utilization())
        (ev/'cpu.json').write_text(json.dumps(history))
        if len(history)>=3 and all(n==0 and v<750 for v,n in history[-3:]):return
        time.sleep(1)
    print('busy host: exploratory only',flush=True)
(ev/'main.swift').write_text(s)
with (ev/'build.log').open('w') as log:
    subprocess.run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/'main.swift','-o',work/'native'],stderr=log,check=True)
for mode in ('validate','time'):
    before(mode)
    with (ev/(mode+'.log')).open('w') as log:
        subprocess.run([work/'native',pkg,ev,'2360','240',mode,work],env=dict(os.environ,MTL_DEBUG_LAYER='1' if mode=='validate' else '0'),stderr=log,check=True)
    if mode=='validate':
        log=(ev/'validate.log').read_text().lower()
        assert 'validation enabled' in log and 'error:' not in log
        assert max(r['diff']['maximumChannelDifference'] for r in json.loads((ev/'yaw-validate.json').read_text())['frames'])<4

(ev/'tail.json').write_text(json.dumps(utilization()))
