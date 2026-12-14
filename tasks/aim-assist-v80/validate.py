"""Validate an immutable bundle in the explicitly retained v80 local workspace.

The original local lifecycle lease owns/reclaims the disposable source and build.
Makefile owns the simulator lease. Each invocation has distinct evidence paths.
"""
import argparse
import importlib.util
import json
import hashlib
from pathlib import Path
import shutil
import subprocess

p = argparse.ArgumentParser()
p.add_argument('--bundle', required=True)
p.add_argument('--work', required=True)
p.add_argument('--out', required=True)
p.add_argument('--device', default='AE86244C-EE61-4585-882F-E39B892214DB')
p.add_argument('--test', action='append', required=True)
a = p.parse_args()
repo = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location('queue', repo / 'scripts/mac_mini_queue.py')
queue = importlib.util.module_from_spec(spec)
spec.loader.exec_module(queue)
bundle, work, out = Path(a.bundle).resolve(), Path(a.work).resolve(), Path(a.out).resolve()
queue.verify(bundle)
assert work.name == 'work' and (work.parent / 'run.json').exists(), 'Only managed retained work is reusable'
owner = json.loads((work.parent / 'run.json').read_text())
assert owner.get('hold') and owner.get('task', '').startswith('aim-assist-v80'), 'Workspace must remain protected'
assert not out.exists(), 'Never overwrite evidence'
out.mkdir(parents=True)
(out / 'runner.sha256').write_text(hashlib.sha256(Path(__file__).read_bytes()).hexdigest() + '\n')
source = work / 'source'
incoming = queue.tree_files(bundle / 'source')
existing = queue.tree_files(source)
for rel in existing.keys() - incoming.keys():
    (source / rel).unlink()
for rel, digest in incoming.items():
    if existing.get(rel) == digest:
        continue
    dest = source / rel
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.parent.chmod(dest.parent.stat().st_mode | 0o700)
    if dest.exists(): dest.chmod(dest.stat().st_mode | 0o600)
    shutil.copyfile(bundle / 'source' / rel, dest)
assert queue.tree_files(source) == incoming
shutil.copyfile(bundle / 'manifest.json', out / 'source-manifest.json')
(out / 'selectors.json').write_text(json.dumps(a.test, indent=2))
settings = '-collect-test-diagnostics never ' + ' '.join('-only-testing:' + name for name in a.test[1:])
command = ['make', '-f', str(source / 'scripts/Makefile'), '_test',
    'TEST_DESTINATION=platform=iOS Simulator,id=' + a.device, 'TEST_CODE_COVERAGE=NO',
    'BUILD_DIR=' + str(work / 'build'), 'DERIVED_DATA=' + str(work / 'DerivedData'),
    'TEST_LOG=' + str(out / 'tests.log'), 'TEST_JUNIT=' + str(out / 'tests.xml'),
    'TEST_RESULT_BUNDLE=' + str(out / 'tests.xcresult'), 'ONLY_TESTING=' + a.test[0],
    'TEST_BUILD_SETTINGS=' + settings]
(out / 'command.json').write_text(json.dumps(command, indent=2))
result = subprocess.run(command, cwd=source)
(out / 'exit.json').write_text(json.dumps({'exitCode': result.returncode, 'device': a.device}))
raise SystemExit(result.returncode)
