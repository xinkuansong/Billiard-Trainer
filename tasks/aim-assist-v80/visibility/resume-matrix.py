import json, subprocess, time
from pathlib import Path
repo=Path(__file__).resolve().parents[3]
work=repo/'output/local-test-runs/cd0effa939814a3a8af8e66d831a7d28/work'
out=repo/'output/ghost-visibility-20261202'
# Consult the frozen lifecycle guard; generic builds do not own devices.
import importlib.util
spec=importlib.util.spec_from_file_location('visibility_lifecycle',work/'source/scripts/simulator_lifecycle.py')
lifecycle=importlib.util.module_from_spec(spec); spec.loader.exec_module(lifecycle)
jobs=[
 ('compact-current-r3','DF09A8D3-2574-43D7-85D8-369CFDB2C36D','CuePhysUITests/AngleDynamicAssistUITests/testAngleAndGhostSettingsOrderAndCameraRoundTrip'),
 ('compact-ios17','16365EE2-0C42-4EE1-B707-09AC55A0ABA7','CuePhysUITests/AngleDynamicAssistUITests/testAngleAndGhostSettingsOrderAndCameraRoundTrip'),
 ('ipad','47AE5F33-3D60-4102-BBC7-E29D05114E6E','CuePhysUITests/AngleDynamicAssistUITests/testV80W8TabletOrientationAndSharedStyles')]
results=[]
for name,device,test in jobs:
    while '*' in (busy := lifecycle.processes()) or device in busy: time.sleep(5)
    with (out/(name+'-boot.log')).open('w') as boot:
        subprocess.run(['python3',str(work/'source/scripts/simulator_lifecycle.py'),'run','--udid',device,'--task','aim-assist-v80-visibility-boot','--','xcrun','simctl','bootstatus',device,'-b'],stdout=boot,stderr=subprocess.STDOUT,check=True)
    print('Starting',name,flush=True)
    code=subprocess.call(['python3',str(Path(__file__).with_name('run.py')),'--work',str(work),'--out',str(out/name),'--device',device,'--test',test])
    results.append({'job':name,'exitCode':code})
    (out/'matrix-status.json').write_text(json.dumps(results,indent=2))
    if code: raise SystemExit(code)
