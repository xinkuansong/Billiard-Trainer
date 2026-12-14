"""Run the frozen native bottom-placement checks inside an existing fleet lease."""
from pathlib import Path
import subprocess, sys, threading

udid, evidence, source, derived, mode = sys.argv[1:]
evidence, source, derived = map(Path, (evidence, source, derived))
app = derived / 'Build/Products/Debug-iphonesimulator/CuePhys.app'
try:
    subprocess.run(['xcrun','simctl','boot',udid],check=True)
    subprocess.run(['xcrun','simctl','bootstatus',udid,'-b'],check=True)
    # Complete installation before Xcode launches the test host. The earlier
    # SE update-Busy incident is retained in the parent task's failure evidence.
    subprocess.run(['xcrun','simctl','install',udid,str(app)],check=True)
    subprocess.run(['xcrun','simctl','launch',udid,'com.youbilliards.cuephys',
        '-v50.inMemoryStore','-hasCompletedOnboarding','YES',
        '-firstRun.profileFlow.v1','completed'],check=True)
    subprocess.run(['xcrun','simctl','terminate',udid,'com.youbilliards.cuephys'],check=True)
    selectors = ['CuePhysUITests/StartupProgressUITests/testPendingContentKeepsRealPercentageUntilHomeIsReady']
    if mode in ('pad', 'pad-screen'):
        selectors.append('CuePhysUITests/StartupProgressUITests/testWelcomeBottomPlacementLandscape')
    stopped = threading.Event()
    def capture_display():
        # A screen-level capture independently checks XCTest app.screenshot's
        # landscape crop, which can retain portrait bounds on this runtime.
        index = 0
        while not stopped.wait(0.8):
            subprocess.run(['xcrun','simctl','io',udid,'screenshot',
                str(evidence / f'display-{index:03}.png')],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            index += 1
    capture_thread = threading.Thread(target=capture_display) if mode == 'pad-screen' else None
    if capture_thread:
        capture_thread.start()
    settings = 'ARCHS=arm64 ONLY_ACTIVE_ARCH=YES -jobs 4 ' + ' '.join('-only-testing:'+x for x in selectors)
    subprocess.run(['make','-f',str(source/'scripts/Makefile'),'_test',
        'TEST_ACTION=test-without-building',f'TEST_DESTINATION=platform=iOS Simulator,id={udid}',
        f'DERIVED_DATA={derived}',f'TEST_LOG={evidence}/tests.log',
        f'TEST_RESULT_BUNDLE={evidence}/tests.xcresult',f'TEST_JUNIT={evidence}/tests.xml',
        'TEST_BUILD_SETTINGS='+settings,'TEST_CODE_COVERAGE=NO'],check=True)
finally:
    if 'stopped' in locals():
        stopped.set()
    if 'capture_thread' in locals() and capture_thread:
        capture_thread.join()
    subprocess.run(['xcrun','simctl','shutdown',udid],check=False)
