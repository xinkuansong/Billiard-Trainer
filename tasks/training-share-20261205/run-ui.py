"""Run an existing UI selector on a separately identified simulator app copy."""
from pathlib import Path
import argparse, json, os, plistlib, subprocess

p = argparse.ArgumentParser()
p.add_argument('--products', required=True)
p.add_argument('--role', default='notch-phone')
p.add_argument('--selector', default='CuePhysUITests/W1_ShareSavePhotosUITests')
p.add_argument('--photo-choice', choices=['allow', 'deny'])
p.add_argument('--dark', action='store_true')
a = p.parse_args()
root = Path(__file__).resolve().parents[2]
work = Path(os.environ['QIUJI_TEST_WORK'])
evidence = Path(os.environ['QIUJI_TEST_EVIDENCE'])
products = Path(a.products).resolve()
copied = work / 'Products'
copied.mkdir()
subprocess.run(['cp', '-cR', str(products / 'Debug-iphonesimulator'), str(copied / 'Debug-iphonesimulator')], check=True)
original_run = next(products.glob('*.xctestrun'))
(copied / original_run.name).write_bytes(original_run.read_bytes())
app = copied / 'Debug-iphonesimulator/CuePhys.app'
bundle = 'com.youbilliards.cuephys.shareqa.' + work.parent.name[:12]
for path in [app] + list((app / 'PlugIns').glob('*.appex')):
    info_path = path / 'Info.plist'
    info = plistlib.loads(info_path.read_bytes())
    info['CFBundleIdentifier'] = bundle + ('.liveactivity' if path != app else '')
    info_path.write_bytes(plistlib.dumps(info))
subprocess.run(['codesign', '--force', '--deep', '--sign', '-', str(app)], check=True,
               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
run_file = next(copied.glob('*.xctestrun'))
data = plistlib.loads(run_file.read_bytes())
data.pop('CuePhysTests', None)
target = data['CuePhysUITests']
target['SystemAttachmentLifetime'] = 'keepAlways'
target['UserAttachmentLifetime'] = 'keepAlways'
target['UITargetAppCommandLineArguments'] = ['-v50.inMemoryStore']
if a.photo_choice:
    target.setdefault('EnvironmentVariables', {})['CUEPHYS_PHOTO_CHOICE'] = a.photo_choice
if a.dark:
    target.setdefault('EnvironmentVariables', {})['CUEPHYS_SHARE_DARK'] = '1'
run_file.write_bytes(plistlib.dumps(data))
command = ['python3', str(root / 'scripts/simulator_fleet.py'), 'run',
           '--role', a.role, '--task', 'training-share-ui', '--',
           'python3', str(root / 'tasks/training-share-20261205/sim-ready.py'), '{udid}',
           'make', '-f', str(root / 'scripts/Makefile'), 'test',
           'TEST_ACTION=test-without-building', 'TEST_XCTESTRUN=' + str(run_file),
           'ONLY_TESTING=' + a.selector, 'TEST_DESTINATION=platform=iOS Simulator,id={udid}',
           'BUILD_DIR=' + str(work / 'build'), 'DERIVED_DATA=' + str(work / 'DerivedData'),
           'TEST_LOG=' + str(evidence / 'tests.log'), 'TEST_JUNIT=' + str(evidence / 'tests.xml'),
           'TEST_RESULT_BUNDLE=' + str(evidence / 'tests.xcresult'), 'TEST_CODE_COVERAGE=NO', 'TEST_BUILD_SETTINGS=-collect-test-diagnostics never']
(evidence / 'input.json').write_text(json.dumps({'sourceProducts': str(products),
    'bundle': bundle, 'selector': a.selector, 'role': a.role, 'photoChoice': a.photo_choice, 'dark': a.dark}, indent=2))
with (evidence / 'driver.log').open('wb') as stream:
    subprocess.run(command, stdout=stream, stderr=subprocess.STDOUT, check=True)
