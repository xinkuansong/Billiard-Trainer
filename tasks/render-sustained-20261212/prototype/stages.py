"""Offline accounting of depth-zero intervals only. Run from checkout root."""
from pathlib import Path
from collections import Counter, defaultdict
from hashlib import sha256
import json
import xml.etree.ElementTree as ET

gpu = Path('output/ipad-performance-20261208/wired-diagnostic/motion-r2-metal-gpu-intervals.xml')
cpu = Path('output/render-sustained-20261212/metal-application-encoders-list.xml')
process = 'CuePhys (721)'

def rows(path):
    root = ET.parse(path)
    ids = {e.get('id'): e for e in root.iter() if e.get('id')}
    for row in root.iter('row'):
        yield [ids[e.get('ref')] if e.get('ref') else e for e in row]

def fmt(e):
    return e.get('fmt', e.text)

enc = {}
for r in rows(cpu):
    if fmt(r[3]) == process:
        key = (r[11].text, r[12].text)
        assert key not in enc
        enc[key] = fmt(r[8])

events = defaultdict(Counter)
counts = Counter()
keys = defaultdict(set)
long = Counter()
for r in rows(gpu):
    if fmt(r[10]) != process or r[5].text != '0' or fmt(r[7]) != 'Active':
        continue
    key = (r[15].text, r[16].text)
    name = enc.get(key, 'unmatched') + '/' + fmt(r[2])
    t, dt = int(r[0].text), int(r[1].text)
    counts[name] += 1
    keys[name].add(key)
    if dt * 60 > 10**9:
        long[name] += 1
    events[t][name] += 1
    events[t+dt][name] -= 1

active, spans = Counter(), Counter()
prev = min(events)
for t in sorted(events):
    if active:
        spans[tuple(sorted(active))] += t - prev
    active.update(events[t])
    assert all(n >= 0 for n in active.values())
    active = +active
    prev = t
assert not active
union = sum(spans.values())
def ms(ns):
    return round(ns/1e6, 4)
stats = {}
for name in counts:
    total = sum(dt for labels, dt in spans.items() if name in labels)
    exclusive = spans[name,]
    stats[name] = dict(rows=counts[name], distinct_keys=len(keys[name]), over_60Hz=long[name],
                       union_ms=ms(total), exclusive_ms=ms(exclusive),
                       overlap_ms=ms(total-exclusive), exclusive_pct=round(100*exclusive/union, 2))
print(json.dumps(dict(source_sha256={str(p): sha256(p.read_bytes()).hexdigest() for p in (cpu,gpu)},
    filter=process + ', Active, depth 0', app_union_ms=ms(union),
    simultaneous_groups_ms=ms(sum(d for labels,d in spans.items() if len(labels)>1)),
    groups=stats, overlap_sets_ms={' + '.join(k):ms(v) for k,v in spans.most_common() if len(k)>1}),
    indent=2))
