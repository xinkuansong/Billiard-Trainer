#!/usr/bin/env python3
"""StoreKit regression on the supported iOS 17 fleet role (Apple FB22237318).
Run via make test-storekit; never weakens or skips transaction assertions."""
import argparse, json, re, subprocess, sys
from pathlib import Path
if len(sys.argv)>1 and sys.argv[1]=='--boot-and-exec':
    # Fleet admission requires Shutdown. Restore that state while the same lease
    # is still held, so the next regression can reuse the device without takeover.
    result = 1
    try:
        subprocess.run(['xcrun','simctl','bootstatus',sys.argv[2],'-b'],check=True)
        result = subprocess.run(sys.argv[3:]).returncode
    finally:
        cleanup = subprocess.run(['xcrun','simctl','shutdown',sys.argv[2]])
    raise SystemExit(result or cleanup.returncode)
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT/'scripts'))
from mac_mini_queue import working_files, copy_file
p=argparse.ArgumentParser(); p.add_argument('--work',required=True); p.add_argument('--evidence',required=True); p.add_argument('--role',default='compact-phone-floor'); a=p.parse_args()
work=Path(a.work); evidence=Path(a.evidence); src=work/'source'; src.mkdir()
roots=['CuePhys','CuePhysLiveActivity','CuePhysTests','CuePhysUITests','Packages','Config','scripts','project.yml','.gitattributes']
before=working_files(ROOT,roots)
for rel in before:
    dest=src/rel; dest.parent.mkdir(parents=True,exist_ok=True); copy_file(ROOT/rel,dest)
if before != working_files(ROOT,roots): raise RuntimeError('Input changed during capture; keep failed snapshot')
(evidence/'inputs.json').write_text(json.dumps(before,ensure_ascii=False,indent=2))
# iOS 17 can return today's date for backdated non-consumables. Always run
# strict date assertions on macOS in addition to the iOS session tests.
subprocess.run([sys.executable, str(src/'scripts/storekit-age/run.py'), str(work/'age'), str(evidence)], check=True)
spec=(src/'project.yml').read_text()
spec=spec.replace('com.youbilliards.cuephys','com.youbilliards.cuephys.loginflowtest')
# Compile the selected hosted unit tests and their shared dependencies.
spec=spec.replace('- path: CuePhysTests\n        excludes:\n          - "**/.DS_Store"', '\n'.join('      - path: CuePhysTests/'+n for n in ['AuthStateTests.swift','V53ProfilePreferencesTests.swift','V53AccountDataCoordinatorTests.swift','APIClientProfileTests.swift']).lstrip())
# The StoreKit run executes hosted unit tests only. Keep the UI target intact
# for other schemes instead of compiling a subset with missing shared helpers.
prefix, marker, scheme = spec.partition('\n  CuePhys:\n    build:\n')
if not marker or '        - CuePhysTests\n' not in scheme:
    raise RuntimeError('CuePhys test scheme changed')
scheme = scheme.replace('        CuePhysUITests: [test]\n', '').replace('        - CuePhysUITests\n', '')
spec = prefix + marker + scheme
(src/'project.yml').write_text(spec)
subprocess.run(['xcodegen','generate','--spec',str(src/'project.yml')],cwd=src,check=True,stdout=(evidence/'generate.log').open('w'))
selectors=['CuePhysTests/V53ProfilePreferencesTests','CuePhysTests/AuthStateTests']
cmd=['python3',str(ROOT/'scripts/simulator_fleet.py'),'run','--role',a.role,'--task','storekit-regression','--','python3',str(ROOT/'scripts/run_storekit_tests.py'),'--boot-and-exec','{udid}','make','-f',str(src/'scripts/Makefile'),'test','TEST_ACTION=test-without-building','TEST_CODE_COVERAGE=NO','TEST_DESTINATION=platform=iOS Simulator,id={udid}',f'BUILD_DIR={work}',f'DERIVED_DATA={work}/DerivedData',f'TEST_LOG={evidence}/test.log',f'TEST_JUNIT={evidence}/tests.xml',f'TEST_RESULT_BUNDLE={evidence}/tests.xcresult','TEST_BUILD_SETTINGS=-collect-test-diagnostics never '+' '.join('-only-testing:'+s for s in selectors)]
build=['make','-f',str(src/'scripts/Makefile'),'test','TEST_ACTION=build-for-testing','TEST_DESTINATION=generic/platform=iOS Simulator',f'BUILD_DIR={work}',f'DERIVED_DATA={work}/DerivedData',f'TEST_LOG={evidence}/build.log',f'TEST_JUNIT={evidence}/build.xml','TEST_CODE_COVERAGE=NO','TEST_BUILD_SETTINGS=CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- ARCHS=arm64 ONLY_ACTIVE_ARCH=YES']
for name,argv in [('build',build),('test',cmd)]:
    (evidence/(name+'-command.json')).write_text(json.dumps(argv,indent=2))
    with (evidence/(name+'-driver.log')).open('w') as out:
        result=subprocess.run(argv,cwd=src,stdout=out,stderr=subprocess.STDOUT)
    if result.returncode: raise SystemExit(result.returncode)
# A successful xcodebuild with a stale selector can execute zero tests (FL-338).
# Require every transaction scenario that exposed FB22237318, without skipping any.
required = {
    'testLifetimeRestoresOnlyForPurchasingCuePhysAccount', 'testOnlyLifetimeAvailableForNewPurchase',
    'testProPurchaseAccountChangeAndConcurrentCallCannotReportSuccess',
    'testProPurchaseCancelledPendingAndConfirmingAreNotUnlocks',
    'testProStoreKitDeclinedApprovalDoesNotUnlockOrDuplicatePurchase',
    'testProStoreKitMonthlyCanUpgradeLifetimeAndRestoreBoth',
    'testProStoreKitPendingApprovalAndRevocation',
    'testRestoreLoadingTransitionsPreserveExistingEntitlementLabel',
    'testStoreKitConfigurationLoadsMonthlyYearlyAndLifetimeProducts',
    'testStoreKitLocalLifetimePurchaseSurvivesRestore', 'testStoreKitLocalSubscriptionsPurchaseAndExpire',
    'testLifetimeRechecksBeforeCallingApplePurchase',
    'testLifetimeAutomaticRecoveryAcrossRelaunchLoginAndRefund',
    'testLifetimeTemporaryEmptyReadNeverPublishesDowngrade',
    'testLifetimeColdStartHintCannotUnlockOrTriggerRepurchase',
    'testLifetimeRecoveryRejectsUnverifiedAndMismatchedResults',
    'testLifetimeReloginDuringOutageKeepsRepurchaseBlocked',
    'testLifetimeUnfinishedWaitsForMatchingLoginThenFinishes',
    'testLifetimePurchaseFinishesExactlyAfterDelivery',
    'testLifetimeHistoryOnNewDevicePreventsPaymentButCannotAuthorize',
}
required_auth = {
    'testProColdLaunchAfterSessionRenewal', 'testProColdLaunchAfterSessionExpiry', 'testProColdLaunchWithoutNetwork',
    'testOfflineColdLaunchUsesTrustedOwnerButDoesNotAuthorizeSync',
    'testProLogoutClearsEntitlementsAndReloginRefreshesPurchase',
    'testProIsClearedForExpiredSessionAndAccountDeletion',
    'testGuestColdLaunchCannotReuseAppleEntitlement',
    'testProOverlappingRefreshWaitsForRevocationBeforeReturning',
    'testProAccountSwitchRejectsOldResultAndPreservesNewRefreshState',
}
log = (evidence/'test.log').read_text()
passed = set(re.findall(r"Test Case '-\[CuePhysTests.V53ProfilePreferencesTests (\w+)\]' passed", log))
auth_passed = set(re.findall(r"Test Case '-\[CuePhysTests.AuthStateTests (\w+)\]' passed", log))
if not required <= passed:
    raise RuntimeError('Missing successful StoreKit scenarios: '+', '.join(sorted(required-passed)))
if not required_auth <= auth_passed:
    raise RuntimeError('Missing successful account scenarios: '+', '.join(sorted(required_auth-auth_passed)))
(evidence/'result.json').write_text(json.dumps({'role':a.role,'selectors':selectors,
    'passed':len(passed)+len(auth_passed),'requiredStoreKitScenarios':len(required),
    'requiredAccountScenarios':len(required_auth),'datedPurchases':3,'status':'completed'}))
