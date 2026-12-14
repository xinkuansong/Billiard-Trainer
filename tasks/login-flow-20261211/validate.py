#!/usr/bin/env python3
"""Task-owned frozen build and native tests under the shared lifecycle."""
import argparse, hashlib, json, subprocess, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT/'scripts'))
from mac_mini_queue import working_files, copy_file
p=argparse.ArgumentParser(); p.add_argument('--work',required=True); p.add_argument('--evidence',required=True); p.add_argument('--baseline',action='store_true'); p.add_argument('--role',default='standard-phone'); a=p.parse_args()
work=Path(a.work); evidence=Path(a.evidence); src=work/'source'; src.mkdir()
roots=['CuePhys','CuePhysLiveActivity','CuePhysTests','CuePhysUITests','Packages','Config','scripts','project.yml','.gitattributes']
before=working_files(ROOT,roots)
for rel in before:
    dest=src/rel; dest.parent.mkdir(parents=True,exist_ok=True); copy_file(ROOT/rel,dest)
if before != working_files(ROOT,roots): raise RuntimeError('Input changed during capture; keep failed snapshot')
(evidence/'inputs.json').write_text(json.dumps(before,ensure_ascii=False,indent=2))
spec=(src/'project.yml').read_text()
spec=spec.replace('com.youbilliards.cuephys','com.youbilliards.cuephys.loginflowtest')
# Limit compilation to the actual regression classes and their shared UI helpers.
spec=spec.replace('- path: CuePhysTests\n        excludes:\n          - "**/.DS_Store"', '\n'.join('      - path: CuePhysTests/'+n for n in ['AuthStateTests.swift','V53ProfilePreferencesTests.swift','V53AccountDataCoordinatorTests.swift','APIClientProfileTests.swift']).lstrip())
spec=spec.replace('- path: CuePhysUITests\n        excludes:\n          - "**/.DS_Store"', '- path: CuePhysUITests/P8_ProfileSettingsUITests.swift\n      - path: CuePhysUITests/OnboardingProUITests.swift\n      - path: CuePhysUITests/Helpers')
(src/'project.yml').write_text(spec)
subprocess.run(['xcodegen','generate','--spec',str(src/'project.yml')],cwd=src,check=True,stdout=(evidence/'generate.log').open('w'))
selectors=['CuePhysUITests/LoginAppearanceUITests/testLoginVisualBaseline'] if a.baseline else ['CuePhysTests/AuthStateTests','CuePhysTests/V53ProfilePreferencesTests','CuePhysTests/V53AccountDataCoordinatorTests','CuePhysTests/APIClientProfileTests','CuePhysUITests/LoginFlowUITests']
cmd=['python3',str(ROOT/'scripts/simulator_fleet.py'),'run','--role',a.role,'--task','login-flow-baseline' if a.baseline else 'login-flow-validation','--','python3',str(ROOT/'tasks/login-flow-20261211/ready-test.py'),'{udid}','make','-f',str(src/'scripts/Makefile'),'test','TEST_ACTION=test-without-building','TEST_CODE_COVERAGE=NO','TEST_DESTINATION=platform=iOS Simulator,id={udid}',f'BUILD_DIR={work}',f'DERIVED_DATA={work}/DerivedData',f'TEST_LOG={evidence}/test.log',f'TEST_JUNIT={evidence}/tests.xml',f'TEST_RESULT_BUNDLE={evidence}/tests.xcresult','TEST_BUILD_SETTINGS=-collect-test-diagnostics never '+' '.join('-only-testing:'+s for s in selectors)]
build=['make','-f',str(src/'scripts/Makefile'),'test','TEST_ACTION=build-for-testing','TEST_DESTINATION=generic/platform=iOS Simulator',f'BUILD_DIR={work}',f'DERIVED_DATA={work}/DerivedData',f'TEST_LOG={evidence}/build.log',f'TEST_JUNIT={evidence}/build.xml','TEST_CODE_COVERAGE=NO','TEST_BUILD_SETTINGS=CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- ARCHS=arm64 ONLY_ACTIVE_ARCH=YES']
if a.baseline: build+=['SCHEME=CuePhysUITour']; cmd+=['SCHEME=CuePhysUITour']
for name,argv in [('build',build),('test',cmd)]:
    (evidence/(name+'-command.json')).write_text(json.dumps(argv,indent=2))
    with (evidence/(name+'-driver.log')).open('w') as out:
        result=subprocess.run(argv,cwd=src,stdout=out,stderr=subprocess.STDOUT)
    if result.returncode: raise SystemExit(result.returncode)
(evidence/'result.json').write_text(json.dumps({'baseline':a.baseline,'selectors':selectors,'status':'completed'}))
