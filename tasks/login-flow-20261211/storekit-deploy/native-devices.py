"""Acquire both fleet leases, then run four sequential real APIClient stages."""
import argparse, hashlib, json, os, subprocess, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[3]
TASK = Path(__file__).resolve().parent
p = argparse.ArgumentParser()
p.add_argument('--run', required=True)
p.add_argument('--stage', choices=['prepare','lease-b','test'], default='prepare')
p.add_argument('--device')
a = p.parse_args()
run = ROOT/'output/local-test-runs'/a.run
work, evidence = run/'work', run/'evidence'
source = work/'source'
def execute(command, name, cwd=source, env=None):
    with (evidence/(name+'.log')).open('w') as out:
        r = subprocess.run(command, cwd=cwd, env=env, stdout=out, stderr=subprocess.STDOUT)
    if r.returncode: raise RuntimeError(f'{name} exited {r.returncode}; see retained log')
def fleet(role, stage, env=None):
    execute(['python3',str(ROOT/'scripts/simulator_fleet.py'),'run','--role',role,
        '--task','production-auth-two-devices','--','python3',str(Path(__file__).resolve()),
        '--run',a.run,'--stage',stage,'--device','{udid}'], 'native-'+stage, env=env)
if a.stage == 'prepare':
    devices = [subprocess.check_output(['python3',str(ROOT/'scripts/simulator_fleet.py'),'resolve','--role',r],text=True).strip()
               for r in ['large-phone','large-pad']]
    execute(['scp','-q',str(TASK/'native-fixture.cjs'),'root@106.54.3.210:/root/auth-sessions-20261211/native-fixture.cjs'], 'native-upload')
    seed = work/'ProductionAuthSeed.json'
    try:
        with seed.open('wb') as out:
            os.chmod(seed,0o600)
            subprocess.run(['ssh','root@106.54.3.210','cd /opt/qiuji-backend && node /root/auth-sessions-20261211/native-fixture.cjs seed '+' '.join(devices)],stdout=out,check=True)
        json.loads(seed.read_text())
        test_source = TASK/'ProductionAuthClientTests.swift'
        (source/'CuePhysTests/ProductionAuthClientTests.swift').write_bytes(test_source.read_bytes())
        # This resource exists only inside the task-owned temporary source/build.
        (source/'CuePhysTests/ProductionAuthSeed.json').write_bytes(seed.read_bytes())
        spec = (source/'project.yml').read_text()
        spec = spec.replace('      - path: CuePhysTests/AuthStateTests.swift',
            '      - path: CuePhysTests/ProductionAuthClientTests.swift\n      - path: CuePhysTests/ProductionAuthSeed.json\n        buildPhase: resources\n      - path: CuePhysTests/AuthStateTests.swift')
        (source/'project.yml').write_text(spec)
        (evidence/'native-revision.json').write_text(json.dumps({'testSHA256':hashlib.sha256(test_source.read_bytes()).hexdigest(),
            'roles':['large-phone','large-pad'],'devices':devices,'boundary':'Synthetic identities; unmodified production APIClient and HTTPS backend'}))
        execute(['xcodegen','generate','--spec',str(source/'project.yml')],'native-generate')
        command = json.loads((evidence/'build-command.json').read_text())
        command = [s.replace('/build.log','/native-build.log').replace('/build.xml','/native-build.xml') for s in command]
        execute(command,'native-build-driver')
        fleet('large-phone','lease-b')
    finally:
        execute(['ssh','root@106.54.3.210','cd /opt/qiuji-backend && node /root/auth-sessions-20261211/native-fixture.cjs cleanup'],'native-server-cleanup')
        seed.unlink(missing_ok=True)
        (source/'CuePhysTests/ProductionAuthSeed.json').unlink(missing_ok=True)
elif a.stage == 'lease-b':
    env = dict(os.environ, AUTH_DEVICE_A=a.device, AUTH_DEVICE_A_LEASE=os.environ['QIUJI_SIMULATOR_LEASE_TOKEN'])
    fleet('large-pad','test',env)
else:
    first, second = os.environ['AUTH_DEVICE_A'], a.device
    stages = [(first,'test01SeedAndRefreshConcurrently'),(second,'test01SeedAndRefreshConcurrently'),
              (first,'test02ResumeAfterOtherDeviceLoginAndLogout'),(second,'test03OtherDeviceLogoutPreservesCurrentSession')]
    try:
        for uid in [first,second]:
            execute(['xcrun','simctl','bootstatus',uid,'-b'],'native-boot-'+uid)
        for index,(uid,selector) in enumerate(stages,1):
            env = dict(os.environ)
            if uid == first:
                env.update(QIUJI_SIMULATOR_UDID=first,QIUJI_SIMULATOR_LEASE_TOKEN=os.environ['AUTH_DEVICE_A_LEASE'])
            cmd=['make','-f',str(source/'scripts/Makefile'),'test','TEST_ACTION=test-without-building','TEST_CODE_COVERAGE=NO',
                'TEST_DESTINATION=platform=iOS Simulator,id='+uid,f'BUILD_DIR={work}',f'DERIVED_DATA={work}/DerivedData',
                f'TEST_LOG={evidence}/native-{index}.log',f'TEST_JUNIT={evidence}/native-{index}.xml',
                f'TEST_RESULT_BUNDLE={evidence}/native-{index}.xcresult',
                'TEST_BUILD_SETTINGS=-collect-test-diagnostics never -only-testing:CuePhysTests/ProductionAuthClientTests/'+selector]
            execute(cmd,f'native-{index}-driver',env=env)
            log=(evidence/f'native-{index}.log').read_text()
            assert f"ProductionAuthClientTests {selector}]' passed" in log, 'Selected test did not actually pass'
        (evidence/'native-result.json').write_text(json.dumps({'passed':4,'devices':2,'server':'https://api.cuephys.com'}))
    finally:
        # These two devices were Shutdown when acquired and only booted for this task.
        # Clear only our isolated app, then restore their starting power state under lease.
        for uid in [first,second]:
            subprocess.run(['xcrun','simctl','uninstall',uid,'com.youbilliards.cuephys.loginflowtest'],check=False)
            subprocess.run(['xcrun','simctl','shutdown',uid],check=True)
