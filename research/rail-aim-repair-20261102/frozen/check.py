from pathlib import Path
import collections, hashlib, json

root = Path(__file__).resolve().parents[3]
out = root / 'output/rail-aim-repair-20261102/frozen'
rows = [json.loads(line) for line in (out/'results.jsonl').read_text().splitlines()]
assert len(rows) == 50
assert len({(r['index'], r['speed'], r['spinX']) for r in rows}) == 50
assert json.loads((out/'execution.json').read_text())['exit'] == 0
outcomes = collections.Counter()
for row in rows:
    assert sum(row['outcomes'].values()) == row['trials']
    outcomes.update(row['outcomes'])
summary = dict(cases=len(rows), seedDirect=sum(r['direct'] for r in rows),
    trials=sum(r['trials'] for r in rows), outcomes=dict(outcomes),
    rescues=[r for r in rows if r['rescue']],
    sourceDrift=[p for p,h in json.loads((out/'source-manifest.json').read_text()).items()
                 if hashlib.sha256((root/p).read_bytes()).hexdigest() != h])
assert not summary['sourceDrift']
(out/'summary.json').write_text(json.dumps(summary, ensure_ascii=False, indent=2))
print(json.dumps(summary, ensure_ascii=False, indent=2))
