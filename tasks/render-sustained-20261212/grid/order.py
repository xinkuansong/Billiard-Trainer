"""Post-hoc sensitivity check. Never overwrite the preregistered decision."""
from pathlib import Path
from statistics import median
import json, hashlib, math

if not __debug__:raise RuntimeError('checks disabled')
here=Path(__file__).resolve().parent
study=json.loads((here/'device.json').read_bytes())
root=Path('output/local-test-runs')/study['run']
run=json.loads((root/'run.json').read_bytes())
assert run['state']=='reclaimed' and run['exit_code']==0 and not (root/'work').exists()
for f,h in run['evidence_sha256'].items():
    assert hashlib.sha256((root/'evidence'/f).read_bytes()).hexdigest()==h
assert (root/'evidence/pre.txt').read_bytes()==(root/'evidence/after.txt').read_bytes()
assert 'com.youbilliards.lampcheck1212' not in (root/'evidence/after.txt').read_text()
assert 'com.youbilliards.cuephys ' in (root/'evidence/after.txt').read_text()
pid=json.loads((root/'evidence/launch.json').read_bytes())['result']['process']['processIdentifier']
result=dict(run=study['run'],files=len(run['evidence_sha256']),pid=pid)
for pose in ['third','first']:
    raw=json.loads((root/f'evidence/Lamps/{pose}.json').read_bytes())
    assert raw['pid']==pid
    rows=raw['samples']
    control=study[pose]
    assert len(rows)==18 and all(len(v['ms'])==8 for v in rows)
    assert ''.join(r['arm'] for r in rows)=='AAABBABAAAABABBAAA'
    avg=[sum(r['ms'])/8 for r in rows]
    aa=[100*(avg[2*j+1]/avg[2*j]-1) for j in (0,4,8)]
    assert all(math.isclose(x,-y) for x,y in zip(aa,control['pairs']['AA']))
    groups=[]
    for i,j in [(1,2),(3,5),(6,7)]:
        ix=[2*i,2*i+1,2*j,2*j+1]
        order=''.join(rows[k]['arm'] for k in ix)
        assert order in ['ABBA','BAAB']
        # Both arms have equal chronological mean block position by construction.
        totals={a:sum(avg[k] for k in ix if rows[k]['arm']==a) for a in 'AB'}
        groups.append(dict(order=order,pairNumbers=[i,j],saving=100*(1-totals['B']/totals['A'])))
    screen=max(5,2*median(map(abs,aa)))
    gain=median(control['pairs']['AB']+control['pairs']['BA'])
    assert math.isclose(gain,control['gain']) and gain<screen and not control['passed']
    result[pose]=dict(controlSecondSlowerPercent=aa,threshold=screen,measured=gain,
                      orderMedians={k:median(control['pairs'][k]) for k in ['AB','BA']},
                      exploratoryBlocks=groups)
print(json.dumps(result,indent=2))
(here/'order.json').write_text(json.dumps(result,indent=2,allow_nan=False)+'\n')
