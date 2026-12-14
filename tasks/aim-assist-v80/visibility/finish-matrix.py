import json, subprocess, time
from pathlib import Path
repo=Path(__file__).resolve().parents[3]
work=repo/'output/local-test-runs/cd0effa939814a3a8af8e66d831a7d28/work'
out=repo/'output/ghost-visibility-20261202'
while not (out/'standard-ui/exit.json').exists(): time.sleep(5)
if json.loads((out/'standard-ui/exit.json').read_text())['exitCode']:
    code=subprocess.call(['python3',str(Path(__file__).with_name('run.py')),'--work',str(work),
        '--out',str(out/'standard-retry'),'--test','CuePhysUITests/AngleDynamicAssistUITests/testV80W5ThreeBall',
        '--test','CuePhysUITests/DrillSceneThreeBeatUITests/testDetailInformationHierarchyLight'])
    if code: raise SystemExit(code)
source=work/'source/CuePhysTests/AngleDynamicAssistTests.swift'
probe=Path(__file__).with_name('FinalVisibilityProbe.swift').read_text()
assert 'class FinalGhostVisibilityProbe' not in source.read_text()
source.write_text(source.read_text()+'\n'+probe)
jobs=[
 ('native-final','AE86244C-EE61-4585-882F-E39B892214DB','CuePhysTests/FinalGhostVisibilityProbe'),
 ('compact-current','DF09A8D3-2574-43D7-85D8-369CFDB2C36D','CuePhysUITests/AngleDynamicAssistUITests/testAngleAndGhostSettingsOrderAndCameraRoundTrip'),
 ('compact-ios17','16365EE2-0C42-4EE1-B707-09AC55A0ABA7','CuePhysUITests/AngleDynamicAssistUITests/testAngleAndGhostSettingsOrderAndCameraRoundTrip'),
 ('ipad','47AE5F33-3D60-4102-BBC7-E29D05114E6E','CuePhysUITests/AngleDynamicAssistUITests/testV80W8TabletOrientationAndSharedStyles')]
results=[]
for name,device,test in jobs:
    print('Starting',name,flush=True)
    code=subprocess.call(['python3',str(Path(__file__).with_name('run.py')),'--work',str(work),'--out',str(out/name),'--device',device,'--test',test])
    results.append({'job':name,'exitCode':code})
    (out/'matrix-status.json').write_text(json.dumps(results,indent=2))
    if code: raise SystemExit(code)
