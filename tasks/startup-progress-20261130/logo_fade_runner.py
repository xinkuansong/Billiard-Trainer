"""Record actual startup opacity and run focused checks inside a fleet lease."""
from pathlib import Path
import signal
import subprocess
import sys
import time

udid, evidence, source, derived = sys.argv[1:5]
record_only = sys.argv[5:] == ['--record-only']
evidence, source, derived = map(Path, (evidence, source, derived))
bundle = 'com.youbilliards.cuephys'
launch = ['xcrun', 'simctl', 'launch', udid, bundle,
          '-v50.inMemoryStore', '-hasCompletedOnboarding', 'YES',
          '-firstRun.profileFlow.v1', 'completed', '-v54.forceLight']
recorder = None
try:
    subprocess.run(['xcrun', 'simctl', 'boot', udid], check=True)
    subprocess.run(['xcrun', 'simctl', 'bootstatus', udid, '-b'], check=True)
    subprocess.run(['xcrun', 'simctl', 'install', udid,
        str(derived / 'Build/Products/Debug-iphonesimulator/CuePhys.app')], check=True)
    subprocess.run(launch, check=True)
    time.sleep(4)
    subprocess.run(['xcrun', 'simctl', 'terminate', udid, bundle], check=True)
    with (evidence / 'recording.log').open('w') as log:
        recorder = subprocess.Popen(['xcrun', 'simctl', 'io', udid, 'recordVideo',
            '--codec=h264', str(evidence / 'logo-fade.mp4')], stdout=log, stderr=log)
        time.sleep(1)
        subprocess.run(launch, check=True)
        time.sleep(6)
        recorder.send_signal(signal.SIGINT)
        recorder.wait(timeout=15)
        recorder = None
    if record_only:
        # Visual-only iteration of the fade curve; no XCTest result is claimed.
        sys.exit(0)
    selectors = ['testNormalLaunchAndForegroundReturn',
                 'testPendingContentKeepsRealPercentageUntilHomeIsReady']
    settings = 'ARCHS=arm64 ONLY_ACTIVE_ARCH=YES -jobs 4 ' + ' '.join(
        '-only-testing:CuePhysUITests/StartupProgressUITests/' + s for s in selectors)
    subprocess.run(['make', '-f', str(source / 'scripts/Makefile'), '_test',
        'TEST_ACTION=test-without-building', f'TEST_DESTINATION=platform=iOS Simulator,id={udid}',
        f'DERIVED_DATA={derived}', f'TEST_LOG={evidence}/tests.log',
        f'TEST_RESULT_BUNDLE={evidence}/tests.xcresult', f'TEST_JUNIT={evidence}/tests.xml',
        'TEST_BUILD_SETTINGS=' + settings, 'TEST_CODE_COVERAGE=NO'], check=True)
finally:
    if recorder is not None and recorder.poll() is None:
        recorder.send_signal(signal.SIGINT)
        recorder.wait(timeout=15)
    subprocess.run(['xcrun', 'simctl', 'shutdown', udid], check=False)
