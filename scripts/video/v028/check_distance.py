"""Negative controls for the W2 reader. Never alter the original attachments."""
import copy
import hashlib
import json
import sys
from pathlib import Path

from distance import check

folder = Path(sys.argv[1])
source = hashlib.sha256((folder/'sources.sha256').read_bytes()).hexdigest()
data,edges = [json.loads((folder/name).read_text()) for name in ('W2.json','boundaries.json')]
check(data, edges, source)
for label, mutate in [
    ('duplicate job',lambda r,e,s: r.append(r[0])),
    ('CT',lambda r,e,s: r[0]['C'].__setitem__(0,.2)),
    ('oversized tip',lambda r,e,s: next(x for x in r if x.get('exclude')=='tip').update(exclude='table')),
    ('contact instant',lambda r,e,s: r[0]['A']['impact'].__setitem__(0,.4)),
    ('invented departure',lambda r,e,s: r[3]['A'].update(out=[1,0])),
    ('scratch',lambda r,e,s: r[16]['A'].update(scratch=False)),
    ('replay',lambda r,e,s: r[1].update(replay=False)),
    ('shard',lambda r,e,s: s.update(shardSHA='changed')),
    ('boundary',lambda r,e,s: e['bounds'][0]['out'].update(direct=True)),
    ('unknown coverage',lambda r,e,s: next(q for q in e['bounds'] if 'unknown' in q)['unknown'].pop()),
    ('unstable geometry',lambda r,e,s: e['windows'][0]['intervals'][0].update(leftDegrees=-9)),
]:
    d,b = copy.deepcopy((data,edges))
    mutate(d['rows'],b,d['stats'])
    try:
        check(d,b,source)
    except ValueError as err:
        print(label,'rejected',err)
    else:
        raise RuntimeError('Unexpected acceptance: '+label)
