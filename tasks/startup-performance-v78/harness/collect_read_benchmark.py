"""Export this round's process read reports and retain all measurements."""
from pathlib import Path
import argparse
import json
import math
import statistics
import shutil

p = argparse.ArgumentParser()
p.add_argument('--container', required=True)
p.add_argument('--run', required=True)
a = p.parse_args()
root = Path(__file__).resolve().parents[3]
run = json.loads((root / 'tasks/startup-performance-v78/run.json').read_text())
evidence = Path(run['evidence']) / a.run
out = evidence / 'read-reports'
out.mkdir(exist_ok=False)
since = (evidence / 'command.json').stat().st_mtime
result = {'scope': 'simulator uncached consumer API per independent process; OS caches uncontrolled; not launch or touch latency', 'profiles': {}}

def distribution(values):
    values = sorted(values)
    return {'raw': values, 'median': statistics.median(values),
            'p95': values[math.ceil(len(values) * .95) - 1], 'max': max(values)}

for folder in (Path(a.container) / 'Documents/v76').iterdir():
    files = sorted(f for f in folder.glob('v78-benchmark-*.json') if f.stat().st_mtime >= since)
    if not files:
        continue
    assert len(files) == 10, (folder.name, len(files))
    reports = [json.loads(f.read_text()) for f in files]
    assert all(r['passed'] for r in reports)
    destination = out / folder.name
    destination.mkdir()
    for f in files:
        shutil.copy2(f, destination / f.name)
    consumers = {}
    for key in reports[0]['milliseconds']:
        consumers[key] = {
            'wallMS': distribution([r['milliseconds'][key] for r in reports]),
            'swiftDataCallMS': distribution([sum(r['queryAPI'][key]['inclusiveMilliseconds'].values()) for r in reports]),
            'callsPerProcess': [r['queryAPI'][key]['calls'] for r in reports],
        }
    result['profiles'][folder.name] = consumers
assert result['profiles'], 'No reports from the selected test round'
(evidence / 'read-benchmark-summary.json').write_text(json.dumps(result, indent=2))
for name, consumers in result['profiles'].items():
    print(name, {k: {'p95': round(v['wallMS']['p95'], 2), 'queryP95': round(v['swiftDataCallMS']['p95'], 2)} for k, v in consumers.items()})
