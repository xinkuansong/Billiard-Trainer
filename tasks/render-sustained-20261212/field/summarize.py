"""Compare frozen linear irradiance, never post-tonemapped colors."""
import json, sys, math, hashlib
from pathlib import Path

root = Path(sys.argv[1])
manifest = json.loads((root/'manifest.json').read_text())
result = dict(device=json.loads((root/'device.json').read_text()), files={}, rows=[])
for mode in ('safe','fast'):
    buffers = {}
    for key in ('analytic','c1','sum','decoded','packed'):
        name = mode+'-'+key+'.bin'
        data = (root/name).read_bytes()
        assert len(data)==16*sum(r['count'] for r in manifest['cases'])
        result['files'][name] = hashlib.sha256(data).hexdigest()
        buffers[key] = memoryview(data).cast('f')
    offset = 0
    for case in manifest['cases']:
        count = case['count']
        path = Path(case['path'])
        label = path.parent.name if path.name=='samples.bin' else 'boundary'
        valid = [i for i in range(offset,offset+4*count,4) if buffers['c1'][i+3]==1]
        changes = {}
        for key,buf in buffers.items():
            if key == 'analytic':
                continue
            changes[key] = sum(buf[i+3] != buffers['c1'][i+3] for i in range(offset,offset+4*count,4))
        row = dict(mode=mode,label=label,hits=len(valid),count=count,previousHits=case['historicalHits'],
                   guardChanges=changes, comparisons={})
        for a,b in [('analytic','c1'),('c1','sum'),('sum','decoded'),('decoded','packed'),
                    ('analytic','sum'),('analytic','decoded'),('analytic','packed'),('c1','packed')]:
            x,y = buffers[a],buffers[b]
            bitsX,bitsY = x.cast('B').cast('I'),y.cast('B').cast('I')
            errors, rel, fallback, changed, worst, peak = [], 0., 0, 0, None, -1
            for i in range(offset,offset+4*count,4):
                active = buffers['c1'][i+3]==1
                for j in range(i,i+3):
                    l,r = x[j],y[j]
                    assert math.isfinite(l) and math.isfinite(r)
                    if not active:
                        fallback += bitsX[j]!=bitsY[j]
                        continue
                    changed += bitsX[j]!=bitsY[j]
                    diff = abs(l-r)
                    errors.append(diff)
                    if diff>peak:
                        worst,peak = (j-offset)//4,diff
                    if abs(l)>.001:
                        rel = max(rel,diff/abs(l))
            errors.sort()
            row['comparisons'][a+'-'+b] = dict(maxAbs=peak,maxRel=rel,worstRow=worst,
                p95Abs=errors[math.ceil(.95*len(errors))-1],fallbackChanged=fallback, changedChannels=changed)
        result['rows'].append(row)
        offset += count*4
(root/'report.json').write_text(json.dumps(result,indent=2))
for group in [False,True]:
    rows = [r for r in result['rows'] if (r['label']=='boundary')==group]
    print('boundary' if group else 'real', [(r['hits'],r['previousHits']) for r in rows])
    for key in rows[0]['comparisons']:
        print(key,*(format(max(r['comparisons'][key][m] for r in rows),'.7g') for m in
                     ('maxAbs','maxRel','p95Abs','fallbackChanged')))
