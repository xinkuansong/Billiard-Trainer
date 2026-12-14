import argparse
import hashlib
import importlib.util
import json
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument('--work', required=True)
parser.add_argument('--evidence', required=True)
parser.add_argument('--probe', default='VisibilityProbe.swift')
a = parser.parse_args()
repo = Path(__file__).resolve().parents[3]
spec = importlib.util.spec_from_file_location('queue', repo / 'scripts/mac_mini_queue.py')
queue = importlib.util.module_from_spec(spec)
spec.loader.exec_module(queue)
work, evidence = Path(a.work), Path(a.evidence)
source = work / 'source'
before = queue.working_files(repo, queue.ROOTS)
for rel in before:
    dest = source / rel
    dest.parent.mkdir(parents=True, exist_ok=True)
    queue.copy_file(repo / rel, dest)
assert before == queue.working_files(repo, queue.ROOTS)
assert before == queue.tree_files(source)
probe = Path(__file__).with_name(a.probe).read_text()
test = source / 'CuePhysTests/AngleDynamicAssistTests.swift'
test.write_text(test.read_text() + '\n' + probe)
(evidence / 'baseline-manifest.json').write_text(json.dumps(before, indent=2))
(evidence / 'diagnostic.sha256').write_text(hashlib.sha256(probe.encode()).hexdigest())
(evidence / 'paths.json').write_text(json.dumps({'work': str(work), 'source': str(source)}, indent=2))
print(work, flush=True)
