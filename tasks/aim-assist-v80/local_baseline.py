"""Run the frozen before UI with diagnostic-only test additions in owned work."""
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess

p = argparse.ArgumentParser()
p.add_argument('--work', required=True)
p.add_argument('--evidence', required=True)
a = p.parse_args()
repo = Path(__file__).resolve().parents[2]
work, evidence = Path(a.work), Path(a.evidence)
source = work / 'source'
spec = importlib.util.spec_from_file_location('queue', repo / 'scripts/mac_mini_queue.py')
queue = importlib.util.module_from_spec(spec)
spec.loader.exec_module(queue)
shutil.copytree(repo / 'output/aim-assist-v80/baseline-snapshot/source', source,
                copy_function=queue.copy_file)
for base, _, _ in os.walk(source):
    folder = Path(base)
    folder.chmod(folder.stat().st_mode | 0o700)
test = Path('CuePhysTests/TrajectoryRendererTests.swift')
(source / test).chmod(0o644)
shutil.copyfile(repo / test, source / test)
evidence.mkdir(parents=True, exist_ok=True)
(evidence / 'source-identity.json').write_text(json.dumps({
    'baseline': json.loads((repo / 'output/aim-assist-v80/baseline-snapshot/manifest.json').read_text()),
    'testOverlay': {str(test): hashlib.sha256((source / test).read_bytes()).hexdigest()},
    'productionUnchanged': True
}, indent=2))
shutil.copyfile(source / test, evidence / 'baseline-tests.swift')
command = ['make', '-f', str(source / 'scripts/Makefile'), '_test',
    'TEST_DESTINATION=platform=iOS Simulator,id=AE86244C-EE61-4585-882F-E39B892214DB',
    'TEST_CODE_COVERAGE=NO', 'BUILD_DIR=' + str(work / 'build'),
    'DERIVED_DATA=' + str(work / 'DerivedData'), 'TEST_LOG=' + str(evidence / 'tests.log'),
    'TEST_JUNIT=' + str(evidence / 'tests.xml'), 'TEST_RESULT_BUNDLE=' + str(evidence / 'tests.xcresult'),
    'ONLY_TESTING=CuePhysUITests/AngleDynamicAssistUITests/testAngleAndGhostSettingsOrderAndCameraRoundTrip',
    'TEST_BUILD_SETTINGS=-only-testing:CuePhysTests/V80AimBaselineTests']
raise SystemExit(subprocess.run(command, cwd=source).returncode)
