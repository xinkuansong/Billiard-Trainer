#!/usr/bin/env python3
"""Build/test a frozen v78 snapshot using Makefile and managed simulator leases."""
import argparse, hashlib, json, pathlib, shlex, shutil, subprocess, time, re, plistlib
ROOT=pathlib.Path(__file__).resolve().parents[3]
parser=argparse.ArgumentParser(); parser.add_argument('action',choices=['build','test']); parser.add_argument('--name',required=True); parser.add_argument('--only',default='CuePhysTests/V78BaselineTests'); parser.add_argument('--role',default='standard-phone'); parser.add_argument('--minimum-free-gib',type=float,default=10); parser.add_argument('--sql-debug',action='store_true',help='Isolated test process SQL logging only'); args=parser.parse_args(); assert not args.sql_debug or args.action == 'test'
assert args.minimum_free_gib >= 8, 'Bounded incremental runs still require at least 8 GiB; live floor remains 3 GiB'
run=json.loads((ROOT/'tasks/startup-performance-v78/run.json').read_text())
work=pathlib.Path(run['work']); source=pathlib.Path(run['source']); evidence=pathlib.Path(run['evidence'])/args.name
if args.action == 'test':
    test_source = '\n'.join(p.read_text() for p in (source/'CuePhysTests').rglob('*.swift'))
    for selector in args.only.split():
        parts = selector.split('/')
        assert len(parts) >= 2 and re.search(r'\bclass\s+' + re.escape(parts[1]) + r'\b', test_source), 'Missing selected test class: ' + selector
        if len(parts) > 2:
            assert re.search(r'\bfunc\s+' + re.escape(parts[2].removesuffix('()')) + r'\s*\(', test_source), 'Missing selected test method: ' + selector
evidence.mkdir(exist_ok=False)
free_before = shutil.disk_usage(ROOT).free
(evidence/'space-budget.json').write_text(json.dumps({'minimumFreeGiB':args.minimum_free_gib,'freeBeforeBytes':free_before,'liveAbortFloorGiB':3},indent=2))
assert free_before > args.minimum_free_gib*1024**3
action='build-for-testing' if args.action=='build' else 'test-without-building'
udid=subprocess.check_output(['python3',str(ROOT/'scripts/simulator_fleet.py'),'resolve','--role',args.role,'--task','startup-v78'],text=True).strip()
cmd=['make','-f',str(source/'scripts/Makefile'),'_test','SCHEME=V78DataTests',
     'BUILD_DIR='+str(work),'DERIVED_DATA='+str(work/'DerivedData'),
     'TEST_DESTINATION=platform=iOS Simulator,id='+udid,'TEST_CODE_COVERAGE=NO',
     'TEST_ACTION='+action,'TEST_BUILD_SETTINGS=CODE_SIGNING_ALLOWED=NO',
     'TEST_LOG='+str(evidence/'xcodebuild.log'),'TEST_JUNIT='+str(evidence/'junit.xml')]
if args.action=='test':
    cmd+=['TEST_SELECTOR='+' '.join(shlex.quote('-only-testing:'+selector) for selector in args.only.split()),
          'TEST_RESULT_BUNDLE='+str(evidence/'tests.xcresult')]
if args.sql_debug:
    products_root = work/'DerivedData/Build/Products'
    generated = list(products_root.glob('V78DataTests*.xctestrun'))
    assert len(generated) == 1
    configuration = plistlib.loads(generated[0].read_bytes())
    def resolved(value):
        if isinstance(value, str): return value.replace('__TESTROOT__', str(products_root))
        if isinstance(value, list): return [resolved(v) for v in value]
        if isinstance(value, dict): return {k: resolved(v) for k,v in value.items()}
        return value
    configuration = resolved(configuration)
    target = configuration['CuePhysTests']
    assert target['TestHostBundleIdentifier'] == 'com.youbilliards.cuephys.v78tests'
    target['CommandLineArguments'] = target.get('CommandLineArguments', []) + ['-com.apple.CoreData.SQLDebug', '1']
    diagnostic_run = evidence/'SQLDebug.xctestrun'
    diagnostic_run.write_bytes(plistlib.dumps(configuration))
    cmd += ['TEST_XCTESTRUN='+str(diagnostic_run)]

fingerprints={str(p.relative_to(source)):hashlib.sha256(p.read_bytes()).hexdigest() for p in source.rglob('*.swift') if '.build' not in p.parts}
(evidence/'source-sha256.json').write_text(json.dumps(fingerprints,indent=2))
receipt = work/'data-build-receipt.json'
if args.action == 'test':
    assert receipt.exists(), 'Build this harness once to create a verified receipt'
    previous = json.loads(receipt.read_text())
    assert previous['source'] == fingerprints, 'Selected source differs from the last successful build; rebuild first'
    for path, identity in previous['binaries'].items():
        assert hashlib.sha256(pathlib.Path(path).read_bytes()).hexdigest() == identity['sha256'], 'Built product changed: ' + path

(evidence/'command.json').write_text(json.dumps(cmd,indent=2))
with (evidence/'make.log').open('w') as log:
    process=subprocess.Popen(cmd,cwd=source,stdout=log,stderr=subprocess.STDOUT)
    while process.poll() is None:
        if shutil.disk_usage(ROOT).free < 3*1024**3:
            process.terminate(); raise RuntimeError('Disk floor 3 GiB; stopping own build')
        time.sleep(1)
assert all(hashlib.sha256((source/p).read_bytes()).hexdigest()==sha for p,sha in fingerprints.items()),'Source changed during run'
(evidence/'result.json').write_text(json.dumps({'exit':process.returncode,'udid':udid,'action':action},indent=2))
products=work/'DerivedData/Build/Products/Debug-iphonesimulator'
identities={}
for p in [products/'CuePhys.app/CuePhys',products/'CuePhys.app/CuePhys.debug.dylib',products/'CuePhysTests.xctest/CuePhysTests']:
    if p.exists(): identities[str(p)]= {'sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'uuid':subprocess.check_output(['dwarfdump','--uuid',str(p)],text=True)}
(evidence/'binary-identities.json').write_text(json.dumps(identities,indent=2))
if args.action == 'build' and process.returncode == 0:
    receipt.write_text(json.dumps({'source':fingerprints,'binaries':identities,'evidence':str(evidence)},indent=2))

if args.action=='test' and (evidence/'tests.xcresult').exists():
    summary=subprocess.check_output(['xcrun','xcresulttool','get','test-results','summary','--path',str(evidence/'tests.xcresult')],text=True)
    (evidence/'summary.json').write_text(summary); print(summary)
    log_text = (evidence/'xcodebuild.log').read_text()
    for selector in args.only.split():
        selected = selector.split('/')
        assert "Test Suite '" + selected[1] + "' started" in log_text, 'Selected suite did not execute: ' + selector
        if len(selected) > 2:
            assert selected[1] + ' ' + selected[2].removesuffix('()') + "]' started" in log_text, 'Selected method did not execute: ' + selector

    outcome=json.loads(summary)
    if outcome.get('totalTestCount',0)==0 or outcome.get('result')!='Passed' or outcome.get('skippedTests',0):
        raise RuntimeError('Test gate requires nonzero executed tests, Passed, and no skips')
print('exit',process.returncode,'evidence',evidence)
raise SystemExit(process.returncode)
