"""Verify which shaders changed, compare the final image and timing of each proposed change."""
from report import report
from finish import *
import numpy as np, zlib
from collections import Counter
def inspect(row):
    old,new=row.pop('originalText'),row.pop('newText')
    if row['cue']:
        sweep=json.loads((folder/'sweep.json').read_bytes())
        assert sweep['surface']=={'A':row['source'],'J':row['J'],'Y':row['Y']}
    assert digest(old.encode())==row['source'] and digest(new.encode())==row['J']
    fast=once(new,'float3 clipped[8];int count=0;',codes()['fast']+'\nfloat3 clipped[8];int count=0;')
    assert digest(fast.encode())==row['Y']
    for name in ['Center','U','V','Gain','Normal','Area']:
        line,=[v for v in codes()['N'].splitlines()if ' v62Emitter'+name+'(int i)' in v]
        assert old.count(line)==1 and new.count(line)==1
    assert old.split('#pragma body')[1:]==new.split('#pragma body')[1:]
    diffs=[(a,b)for a,b in zip(old.splitlines(),new.splitlines(),strict=True)if a!=b]
    assert len(diffs)==2 and 'float3 c=' in diffs[0][0] and 'total+=' in diffs[1][0]
def analyze(job):
    r=report(job,finish=True)
    for pose in ['third','first']:
        if pose not in r:continue
        s=r[pose];inv=s['inv'];rows=inv['materials']
        expected=Counter(['White_Wood','black_2','PiTou','Wood','BlackWood','MG_Gold','MG_Gold'])
        assert Counter(m['name']for m in rows if 'J'in m)==expected
        for m in rows:
            if 'J' in m:inspect(m)
        priorRun=json.loads((folder/'other.json').read_bytes())[pose]
        assert s['cfg']['camera']==priorRun['cfg']['camera'] and s['scene']['lights']==priorRun['scene']['lights']
        assert inv['visible']==5 and inv['geo']==priorRun['inv']['geo']
        assert sum(1 for m in rows if m.get('R') and m['response'] and m['filtered'])==16
        assert s['coverage']['Z']['count']>0
        def pixels(k):
            h=s['coverage'][k]['sha']
            return np.frombuffer(zlib.decompress(sealed('Lamps/'+pose+'-'+h+'.deflate',job),-15),'u1').reshape(1640,2360,4).astype('i2')
        ref=pixels('A');stamp=np.any(pixels('Z')!=ref,axis=2)
        joined=np.zeros_like(stamp)
        for k in 'CWJY':
            d=np.abs(pixels(k)-ref).max(2)
            if k in 'CW':joined |= d>0
            if k=='J':s['jointXor']=int(np.count_nonzero(joined^(d>0)))
            s['coverage'][k].update(outside=int(np.count_nonzero((d>0)&~stamp)),histogram=dict(zip(*[v.tolist()for v in np.unique(d,return_counts=True)])))
            u=s['timings'][k]
            print(pose,k,'p95',*[round(v[1],2)for v in u['pcts']],'range',*[round(v*100,2)for v in [min(u['removeOne']),max(u['removeOne'])]],s['coverage'][k]['histogram'])
    return r
if __name__=='__main__':
    out={'jobs':{}}
    for job in sys.argv[1:]:
        r=analyze(job)
        for k in ('third','first'):
            if k in r:
                assert k not in out
                out[k]=r.pop(k)
                out['jobs'][k]=r
    assert 'third' in out
    (folder/'finish.json').write_text(json.dumps(out,indent=1,allow_nan=False)+'\n')
