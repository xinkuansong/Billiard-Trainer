"""Copy the live build inputs into a private checkout, rejecting concurrent drift.

Only the private checkout is passed to the queue's quiescent snapshot operation.
The shared workspace is never declared quiescent and is never reset or staged.
Run under local_test_lifecycle; source/work copies are disposable, evidence is not.
"""
import argparse
import importlib.util
import json
from pathlib import Path
import shutil
import subprocess

p = argparse.ArgumentParser()
p.add_argument('--work', required=True)
p.add_argument('--evidence', required=True)
p.add_argument('--bundle', required=True)
a = p.parse_args()
repo = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location('queue', repo / 'scripts/mac_mini_queue.py')
queue = importlib.util.module_from_spec(spec)
spec.loader.exec_module(queue)
source = Path(a.work) / 'source'
source.mkdir(parents=True)
before = queue.working_files(repo, queue.ROOTS)
for rel in before:
    dest = source / rel
    dest.parent.mkdir(parents=True, exist_ok=True)
    queue.copy_file(repo / rel, dest)
assert before == queue.working_files(repo, queue.ROOTS), 'Shared source changed during copy; retry with a fresh run'
assert before == queue.tree_files(source), 'Private copy differs'
ev = Path(a.evidence)
ev.mkdir(parents=True, exist_ok=True)
(ev / 'origin.json').write_text(json.dumps({
    'head': subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=repo, text=True).strip(),
    'files': before, 'capture': 'double-hash verified private copy of working build inputs'
}, indent=2))
subprocess.run(['git', 'init', '-q'], cwd=source, check=True)
subprocess.run(['git', '-c', 'user.name=Codex', '-c', 'user.email=codex@local',
                'commit', '--allow-empty', '-qm', 'Isolated v80 build input base'], cwd=source, check=True)
queue.snapshot(source, Path(a.bundle), dirty=True, quiescent=True)
print(a.bundle)
