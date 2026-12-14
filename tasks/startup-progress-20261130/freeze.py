"""Capture changing shared inputs with before/after hashes into a private repository."""
import json
import shutil
import subprocess
import sys
from pathlib import Path

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'scripts'))
from mac_mini_queue import working_files, ROOTS, snapshot, digest

work, evidence = map(Path, sys.argv[1:3])
source = work / 'private-source'
source.mkdir(parents=True)
before = working_files(ROOT, ROOTS)
for relative in before:
    destination = source / relative
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(ROOT / relative, destination)
assert before == working_files(ROOT, ROOTS), 'Shared source changed; capture rejected'
assert all(digest(source / path) == record['sha256'] for path, record in before.items())
(evidence / 'capture.json').write_text(json.dumps(before, indent=2))
subprocess.run(['git', 'init', '-q', str(source)], check=True)
subprocess.run(['git', '-C', str(source), '-c', 'user.name=Codex', '-c', 'user.email=codex@local',
                'commit', '--allow-empty', '-qm', 'Startup progress isolated capture'], check=True)
manifest = snapshot(source, work / 'bundle', dirty=True, quiescent=True)
(evidence / 'snapshot.json').write_text(json.dumps({'bundle': str(work / 'bundle'),
    'snapshot': manifest['snapshot_id']}, indent=2))
print(json.dumps({'bundle': str(work / 'bundle'), 'snapshot': manifest['snapshot_id']}))
