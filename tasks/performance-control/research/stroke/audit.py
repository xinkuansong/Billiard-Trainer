"""Audit controls, image restoration and cost models from the covered run only."""
import statistics as st
import sys
import json
from pathlib import Path
from hashlib import sha256

root = Path(__file__).resolve().parents[4]
run = root/'output/local-test-runs'/('4f9c3a1898244c7ca9af1f27c8c92991' if '--strip' in sys.argv else 'af8da5162d8f4cd5a115c3e91f553edc')
manifest = json.loads((run/'run.json').read_bytes())
if not __debug__:
    raise RuntimeError('Assertions required')


def read(name):
    data = (run/'evidence'/name).read_bytes()
    assert sha256(data).hexdigest()==manifest['evidence_sha256'][name]
    return json.loads(data)


def audit():
    images={}
    for name in ('base-check','holdout-check','third-check','base-time'):
        stats = read(name+'/compare.json')
        sigs = read(name+'/hashes.json')
        assert sigs['W']==sigs['C']==sigs['N'] and sigs['M']!=sigs['W']
        assert stats['C']['changed']==0 and stats['M']['changed']>100000
        images[name] = dict(marks=stats['M']['changed'],sameSHA=sigs['W'])
    rows=read('base-time/timing.json')
    setup=read('base-time/setup.json')
    assert len(rows)==72
    arms={}
    previous=0
    for r in range(8):
        expected=[(p,a)for p in ('CN' if r%4<2 else 'NC')for a in
                  (('xWWx' if r in (1,3,4,6) else 'WxxW').replace('x',p))]
        for idx,row in enumerate(rows[r*9:r*9+9]):
            assert row['round']==r
            tag=row['tag']
            if idx<8:
                assert (row['pair'],tag)==expected[idx] and len(row['times'])==6
            else:
                assert tag=='seed' and len(row['times'])==1
            for t in row['times']:
                assert previous<=t['gpuStartTime']<t['gpuEndTime']
                previous=t['gpuEndTime']
                arms.setdefault((r,row.get('pair'),tag),[]).append(t)
    def group(tag,key):
        def mean(r,arm):
            a=arms[r,tag,arm]
            assert len(a)==12
            return st.mean(t[key] for t in a)
        a = [mean(r,'W') for r in range(8)]
        b = [mean(r,tag) for r in range(8)]
        warm=[arms[r,None,'seed'][0][key] for r in range(8)]
        unamortized=[100*(1-y/x) for x,y in zip(a,b)]
        pct=[100*(1-(y+(u/43 if tag=='C' else 0))/x) for x,y,u in zip(a,b,warm)]
        result=dict(reference=st.median(a),trial=st.median(b),warmSeed=st.median(warm),readOnlyPct=st.median(unamortized),
                    warm43Pct=st.median(pct),roundPct=pct,absPct=st.median(map(abs,pct)),
                    reverse=st.median(pct[i] for i in [1,3,4,6]),forward=st.median(pct[i] for i in [0,2,5,7]))
        if tag=='C' and key=='gpuMS':
            cold=setup['gpuMS'][0]
            result['sensitivityCold43Pct']=st.median(100*(1-(y+cold/43)/x)for x,y in zip(a,b))
            result['warmExtraFirstMs']=st.median(u+y-x for x,y,u in zip(a,b,warm))
            result['minWarmFrames']=st.median(int(u/(x-y))+1 for x,y,u in zip(a,b,warm))
        return result
    metrics={key:{arm:group(arm,key) for arm in ['N','C']} for key in ['gpuMS','renderSyncWallMS','cpuEncodeMS']}
    c,n=metrics['gpuMS']['C'],metrics['gpuMS']['N']
    promising=c['warm43Pct']>max(5,2*n['absPct']) and min(c['reverse'],c['forward'])>0
    return dict(job=run.name,images=images,bytes=setup['sheetBytes'],producerFirstThreeMS=setup['gpuMS'],metrics=metrics,
               candidateForDeviceStudy=promising,qualifiedForProduction=False)


if __name__=='__main__':
    print(json.dumps(audit(),indent=2))
