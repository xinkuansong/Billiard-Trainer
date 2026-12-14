import json, subprocess
from pathlib import Path
root=Path(__file__).resolve().parents[2]
run=root/'output/local-test-runs/269045edf82c497387488dc7df3e5c45'
(run/'work/source/.gitattributes').write_bytes((root/'.gitattributes').read_bytes())
for name in ['build','test']:
    cmd=json.loads((run/'evidence'/f'{name}-command.json').read_text()) if (run/'evidence'/f'{name}-command.json').exists() else None
    if cmd is None:
        import sys
        sys.exit('missing test command')
    if name == 'test':
        cmd=[v.replace('tests.xcresult','tests-ready-standard.xcresult') for v in cmd]
    if name == 'test':
        cmd=[v+' -collect-test-diagnostics never' if v.startswith('TEST_BUILD_SETTINGS=') else v for v in cmd]
        idx=cmd.index('--')+1
        cmd[idx:idx]=['python3',str(root/'tasks/login-flow-20261211/ready-test.py'),'{udid}']
    with (run/'evidence'/f'{name}-retry.log').open('w') as out:
        result=subprocess.run(cmd,cwd=run/'work/source',stdout=out,stderr=subprocess.STDOUT)
    if result.returncode: raise SystemExit(result.returncode)
