"""Managed, stable-source app validation; does not install on a physical phone."""
from pathlib import Path
import json
import argparse
import os
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / 'scripts'))
from mac_mini_queue import ROOTS, copy_file, working_files, tree_files


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--share-ui', action='store_true')
    args = parser.parse_args()
    work = Path(os.environ['QIUJI_TEST_WORK'])
    evidence = Path(os.environ['QIUJI_TEST_EVIDENCE'])
    source = work / 'source'
    before = working_files(ROOT, ROOTS)
    for name in before:
        target = source / name
        target.parent.mkdir(parents=True, exist_ok=True)
        copy_file(ROOT / name, target)
    if before != working_files(ROOT, ROOTS) or before != tree_files(source):
        raise RuntimeError('Source changed during copy; do not build mixed inputs')
    (evidence / 'source-manifest.json').write_text(json.dumps(before, indent=2))
    secrets = source / 'Config/Secrets.xcconfig'
    copy_file(ROOT / 'Config/Secrets.xcconfig', secrets)
    secrets.chmod(0o600)
    tests = ['CuePhysTests/WeChatCallbackRoutingTests', 'CuePhysTests/AuthStateTests',
             'CuePhysTests/APIClientProfileTests']
    if args.share_ui:
        tests += ['CuePhysTests/ShareCardImageRendererTests', 'CuePhysTests/ShareCardImageRendererRootCauseDiagTests', 'CuePhysTests/TrainingSessionSummaryStatsTests']
    selectors = ' '.join('-only-testing:' + test for test in tests)
    base = ['make', '-f', str(source / 'scripts/Makefile'), 'test',
            'BUILD_DIR=' + str(work / 'build'), 'DERIVED_DATA=' + str(work / 'DerivedData'),
            'TEST_CODE_COVERAGE=NO', 'TEST_SELECTOR=' + selectors]

    def run(label, args):
        (evidence / (label + '-command.json')).write_text(json.dumps(args, indent=2))
        with (evidence / (label + '-driver.log')).open('wb') as stream:
            subprocess.run(args, cwd=source, stdout=stream, stderr=subprocess.STDOUT, check=True)

    def options(label):
        return ['TEST_LOG=' + str(evidence / (label + '.log')),
                'TEST_JUNIT=' + str(evidence / (label + '.xml')),
                'TEST_RESULT_BUNDLE=' + str(evidence / (label + '.xcresult'))]

    run('debug', base + ['TEST_ACTION=build-for-testing',
        'TEST_DESTINATION=generic/platform=iOS Simulator',
        'TEST_BUILD_SETTINGS=ARCHS=arm64 -jobs 4'] + options('debug'))
    run('tests', ['python3', str(ROOT / 'scripts/simulator_fleet.py'), 'run',
        '--role', 'compact-phone', '--task', 'training-share-w1-app', '--'] + base + [
        'TEST_ACTION=test-without-building', 'TEST_BUILD_SETTINGS=-collect-test-diagnostics never',
        'TEST_DESTINATION=platform=iOS Simulator,id={udid}'] + options('tests'))
    if not args.share_ui:
        run('release', base + ['TEST_ACTION=build', 'TEST_CONFIGURATION=Release',
        'TEST_DESTINATION=generic/platform=iOS', 'TEST_SELECTOR=',
        'TEST_BUILD_SETTINGS=ARCHS=arm64 -jobs 4'] + options('release'))
    after = tree_files(source)
    after.pop('Config/Secrets.xcconfig')
    # Xcode may write package resolution metadata excluded from the input set.
    changed = [name for name, data in before.items() if after.get(name) != data]
    if changed:
        raise RuntimeError('Build input changed: ' + repr(changed))
    (evidence / 'result.json').write_text(json.dumps({'status': 'succeeded',
        'inputs': len(before), 'tests': tests,
        'app': str(work / 'DerivedData/Build/Products' / ('Debug-iphonesimulator' if args.share_ui else 'Release-iphoneos') / 'CuePhys.app')}, indent=2))


if __name__ == '__main__':
    main()
