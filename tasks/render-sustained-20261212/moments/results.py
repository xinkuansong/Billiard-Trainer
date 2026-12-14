from pathlib import Path
import hashlib,json
import numpy as np
from timing import measure,read
jobs=['23870f4b26d34b5aaed0d8b6888b810c','245f9574011f4135bcb7f4ea96fc4b7d','6fc2c3045fef49b0b7836a89e08e16dc','026564ab13a3470284f1bed37582da1a']
def analyze(job):
    ev=Path('output/local-test-runs')/job/'evidence'
    r=read(ev.parent/'run.json')
    assert r['state']=='reclaimed'
    files=r['evidence_sha256']
    for k,h in files.items():assert hashlib.sha256((ev/k).read_bytes()).hexdigest()==h
    imgs=read(ev/'images.json')
    out=dict(job=job,hashes={k:h for k,h in files.items() if k.endswith(('.metal','.swift','.json'))},poses={})
    for name in ['base','turn','low','high','rack']:
        trace=read(ev/(name+'-time.json'))
        t=measure(ev,name)
        print(name,t['thermal'],round(t['base'],3),round(np.median(t['noise'])*100,2))
        print(' '.join('%s %+.1f%%'%(k,100*v['median']) for k,v in sorted(t['tests'].items()) if k.endswith('-P2')))
        print(' '.join('%s %.3f/%.3f'%(k,*v) for k,v in sorted(t['times'].items())))
        out['poses'][name]=dict(device=trace['device'],balls=trace['balls'],hashes=trace['images'],images=imgs[name],timing=t)
    return out
if __name__=='__main__':
    a,b,c,d=map(analyze,jobs)
    for k,m in a['poses'].items():
        n=b['poses'][k]
        assert m['balls']==n['balls'] and all(m['hashes'][i]==n['hashes'][i] for i in ('P2','W'))
    Path(__file__).with_name('results.json').write_text(json.dumps([a,b,c,d],indent=1))
    for k,n in c['poses'].items():
        m=b['poses'][k]
        assert m['balls']==n['balls'] and all(m['hashes'][i]==n['hashes'][i] for i in ('P2','W','U','V'))
    for k,n in d['poses'].items():
        m=c['poses'][k]
        assert m['balls']==n['balls'] and all(m['hashes'][i]==n['hashes'][i] for i in ('P2','W','C','F'))
    for tag,job in [('', '29c29445b05044b582990fcd2fd43e22'),('3','b2da3c748f604e1d93874bc95e0e3fd1'),('4','e7fd9eb33aa1472682596e244ee95c6f')]:
        p=Path('output/local-test-runs')/job/'evidence'
        rec=read(p.parent/'run.json')
        assert rec['state']=='reclaimed'
        for k,h in rec['evidence_sha256'].items():assert hashlib.sha256((p/k).read_bytes()).hexdigest()==h
        r=read(p/'probes.json')
        assert r['base']==r['restore'] and len(r)==15
        assert read(p/'base-validate.json')['images']==read(p/'restore-validate.json')['images']
        Path(__file__).with_name('probes'+tag+'.json').write_text(json.dumps(dict(job=job,hash=rec['evidence_sha256']['probes.json'],data=r),indent=1))
        for k,d in r.items():
            if k not in ('base','low','turn','high','rack'):continue
            print(k,[(name,z['over'],round(z['peak']*1e6)) for name,z in d.items()])
        for arm in r['base']:
            s=[v[arm] for n,v in r.items() if n not in ('low','restore')]
            print(arm,sum(z['eligible'] for z in s),sum(z['over'] for z in s),max(z['allResolvedPeak'] for z in s))
