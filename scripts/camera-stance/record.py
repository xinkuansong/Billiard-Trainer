"""Run under simulator_lifecycle on a leased, booted manual review phone."""
import json, os, shutil, signal, subprocess, sys, time
from pathlib import Path

uid = os.environ['QIUJI_SIMULATOR_UDID']
app, out = map(Path, sys.argv[1:3])
out.mkdir(parents=True, exist_ok=True)
bid = 'com.youbilliards.cuephys.stancepace'
def sim(action, *args):
    return subprocess.check_output(['xcrun','simctl',action,uid,*args], text=True).strip()

def wait(file, timeout):
    deadline = time.monotonic()+timeout
    while not file.exists():
        if (doc/'failure').exists():
            raise RuntimeError((doc/'failure').read_text())
        if time.monotonic() > deadline:
            sim('io','screenshot',out/'timeout.png')
            raise TimeoutError(file)
        time.sleep(0.04)

def take(key):
    proc = None
    if key != 'Owarm':
        proc = subprocess.Popen(['xcrun','simctl','io',uid,'recordVideo','--codec=h264',
                                 '--mask=ignored',out/(key+'.mov')])
    try:
        time.sleep(1.25)
        if proc and proc.poll() is not None:
            raise RuntimeError("Recorder stopped")
        (doc/'stance-tmp').write_text(key)
        (doc/'stance-tmp').replace(doc/'stance-go')
        wait(doc/(key+'.json'), 12)
    finally:
        if proc and proc.poll() is None:
            proc.send_signal(signal.SIGINT)
            assert proc.wait(timeout=25) == 0
    for suffix in ['.json','-time.json']:
        shutil.copyfile(doc/(key+suffix),out/(key+suffix))
    snapshots = json.loads((out/(key+'.json')).read_text())
    stamps = json.loads((out/(key+'-time.json')).read_text())
    for i,offset in [(0,0),(3,2)]:
        start, motion, end = snapshots[i:i+3]
        print(key, i, motion['motion']['duration'], stamps[offset+1]-stamps[offset],flush=True)
        assert start['pose'] == motion['pose']
        assert start['shot'] == end['shot']
    return [s['pose'] for s in snapshots]

sim('install',app.resolve())
doc = Path(sim('get_app_container',bid,'data'))/'Documents'
doc.mkdir(exist_ok=True)
for f in ['stance-go','ready','failure']+[k+s for k in ['Owarm','O','A','B','C'] for s in ['.json','-time.json']]:
    (doc/f).unlink(missing_ok=True)
prefs = '<'+b'{"version":1,"general":{},"pages":{"dailyClearance":{"view3D":1}}}'.hex()+'>'
print(sim('launch',bid,'-AppleLanguages','(zh-Hans)','-AppleLocale','zh_CN','-hasCompletedOnboarding','YES',
          '-firstRun.profileFlow.v1','completed','-drillTryout.hasSeenGestureHint','YES','-forcePremium',
          '-deeplink.dailyClearance','-dailyClearance.fixture=selection','-tablePreferences.v1',prefs,'-stanceMovie'),flush=True)
try:
    wait(doc/'ready',25)
    take('Owarm')
    sim('io','screenshot',out/'framing.png')
    reference = take('O')
    for k in 'ABC':
        assert take(k) == reference, 'endpoint mismatch: '+k
except Exception:
    sim('io','screenshot',out/'diagnostic.png')
    raise
finally:
    sim('terminate',bid)
