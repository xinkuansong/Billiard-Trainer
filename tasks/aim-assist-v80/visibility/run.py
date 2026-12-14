import argparse
import json
import hashlib
from pathlib import Path
import subprocess

p = argparse.ArgumentParser()
p.add_argument('--work', required=True)
p.add_argument('--out', required=True)
p.add_argument('--device', default='AE86244C-EE61-4585-882F-E39B892214DB')
p.add_argument('--test', action='append', required=True)
a = p.parse_args()
work, out = Path(a.work).resolve(), Path(a.out).resolve()
owner = json.loads((work.parent / 'run.json').read_text())
assert owner.get('hold') and owner['task'] == 'aim-assist-v80-visibility'
assert not out.exists()
out.mkdir(parents=True)
settings = '-collect-test-diagnostics never ' + ' '.join('-only-testing:' + x for x in a.test[1:])
command = ['make', '-f', 'scripts/Makefile', '_test', 'TEST_DESTINATION=platform=iOS Simulator,id=' + a.device,
           'TEST_CODE_COVERAGE=NO', 'BUILD_DIR=' + str(work / 'build'), 'DERIVED_DATA=' + str(work / 'DerivedData'),
           'TEST_LOG=' + str(out / 'tests.log'), 'TEST_JUNIT=' + str(out / 'tests.xml'),
           'TEST_RESULT_BUNDLE=' + str(out / 'tests.xcresult'), 'ONLY_TESTING=' + a.test[0],
           'TEST_BUILD_SETTINGS=' + settings]
baseline = json.loads((work.parent / 'evidence/baseline-manifest.json').read_text())
manifest = {rel: hashlib.sha256((work / 'source' / rel).read_bytes()).hexdigest() for rel in baseline}
(out / 'source-sha256.json').write_text(json.dumps(manifest, indent=2))
(out / 'command.json').write_text(json.dumps(command, indent=2))
with (out / 'make.log').open('w') as log:
    result = subprocess.run(command, cwd=work / 'source', stdout=log, stderr=subprocess.STDOUT)
if (out / 'tests.xcresult').exists():
    with (out / 'summary.json').open('w') as summary:
        subprocess.run(['xcrun', 'xcresulttool', 'get', 'test-results', 'summary', '--path', str(out / 'tests.xcresult'), '--format', 'json'], stdout=summary)
    with (out / 'export.log').open('w') as exported:
        subprocess.run(['xcrun', 'xcresulttool', 'export', 'attachments', '--path', str(out / 'tests.xcresult'), '--output-path', str(out / 'images')], stdout=exported, stderr=subprocess.STDOUT)
(out / 'exit.json').write_text(json.dumps({'exitCode': result.returncode, 'device': a.device}))
print(out, result.returncode, flush=True)
raise SystemExit(result.returncode)
