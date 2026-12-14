import argparse,json,subprocess
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('--run',required=True);p.add_argument('--role',default='standard-phone');p.add_argument('--name',required=True);p.add_argument('--selector',action='append');a=p.parse_args()
root=Path(__file__).resolve().parents[2];run=root/'output/local-test-runs'/a.run;ev=run/'evidence';src=run/'work/source'
cmd=json.loads((ev/'test-command.json').read_text())
idx=cmd.index('--role');cmd[idx+1]=a.role
cmd=[v.replace('/test.log',f'/{a.name}.log').replace('/tests.xml',f'/{a.name}.xml').replace('/tests.xcresult',f'/{a.name}.xcresult') for v in cmd]
selectors=a.selector or ['CuePhysUITests/LoginFlowUITests','CuePhysUITests/LoginAppearanceUITests/testLoginLayoutAndAnonymousExit']
cmd=[('TEST_BUILD_SETTINGS=-collect-test-diagnostics never '+' '.join('-only-testing:'+s for s in selectors)) if v.startswith('TEST_BUILD_SETTINGS=') else v for v in cmd]
(ev/f'{a.name}-command.json').write_text(json.dumps(cmd,indent=2))
with (ev/f'{a.name}-driver.log').open('w') as out:
 result=subprocess.run(cmd,cwd=src,stdout=out,stderr=subprocess.STDOUT)
raise SystemExit(result.returncode)
