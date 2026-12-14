"""Frozen, owned builds and native evidence for the v81 expansion."""
import argparse
import json
import os
from pathlib import Path
import signal
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / 'scripts'))
from mac_mini_queue import ROOTS, working_files, copy_file, digest

p = argparse.ArgumentParser()
p.add_argument('--freeze', action='store_true')
p.add_argument('--udid')
p.add_argument('--prefix', default='before')
p.add_argument('--selectors', nargs='*')
a = p.parse_args()
receipt = ROOT / 'tasks/trajectory-continuity-v81/expansion-run.json'
if a.freeze:
    work, ev = Path(os.environ['QIUJI_TEST_WORK']), Path(os.environ['QIUJI_TEST_EVIDENCE'])
    source = work / 'source'
    before = working_files(ROOT, ROOTS)
    for f in before:
        target = source / f
        target.parent.mkdir(parents=True, exist_ok=True)
        copy_file(ROOT / f, target)
    assert before == working_files(ROOT, ROOTS)
    assert all(digest(source / f) == row['sha256'] for f, row in before.items())
    (ev / 'origin.json').write_text(json.dumps(before, indent=2))
    receipt.write_text(json.dumps(dict(runID=os.environ['QIUJI_TEST_RUN_ID'],
        work=str(work), evidence=str(ev), source=str(source)), indent=2))
    print(receipt)
    raise SystemExit(0)

r = json.loads(receipt.read_text())
work, ev, source = (Path(r[k]) for k in ('work', 'evidence', 'source'))
selectors = a.selectors or [
    'CuePhysUITests/AngleDynamicAssistUITests/testV80W4CandidateMenus',
    'CuePhysUITests/SpatialPracticeUITests/testV80SpatialGhostSettingsAndTrajectoryIdentity',
]
command = ['make', '-f', str(source / 'scripts/Makefile'), '_test',
    'TEST_DESTINATION=platform=iOS Simulator,id=' + a.udid,
    'TEST_CODE_COVERAGE=NO', 'DERIVED_DATA=' + str(work / 'DerivedData'),
    'TEST_LOG=' + str(ev / (a.prefix + '.log')),
    'TEST_JUNIT=' + str(ev / (a.prefix + '.xml')),
    'TEST_RESULT_BUNDLE=' + str(ev / (a.prefix + '.xcresult')),
    'TEST_BUILD_SETTINGS=-jobs 4 -collect-test-diagnostics never ' +
    ' '.join('-only-testing:' + s for s in selectors)]
(ev / (a.prefix + '-command.json')).write_text(json.dumps(command, indent=2))
subprocess.run(['xcrun', 'simctl', 'boot', a.udid], check=True)
subprocess.run(['xcrun', 'simctl', 'bootstatus', a.udid, '-b'], check=True)
try:
    with (ev / (a.prefix + '-recording.log')).open('w') as video_log:
        recording = subprocess.Popen(['xcrun', 'simctl', 'io', a.udid, 'recordVideo',
            '--codec=h264', str(ev / (a.prefix + '.mp4'))], stdout=video_log, stderr=subprocess.STDOUT)
        try:
            with (ev / (a.prefix + '-wrapper.log')).open('w') as log:
                status = subprocess.run(command, cwd=source, stdout=log, stderr=subprocess.STDOUT).returncode
        finally:
            recording.send_signal(signal.SIGINT)
            recording.wait(timeout=30)
finally:
    subprocess.run(['xcrun', 'simctl', 'shutdown', a.udid], check=True)
raise SystemExit(status)
