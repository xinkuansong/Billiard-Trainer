from pathlib import Path
import numpy as np,json,hashlib
base=Path(__file__).resolve().parent
def read(p):return json.loads(p.read_bytes())
def source(job):
    p=Path('output/local-test-runs')/job/'evidence'
    r=read(p.parent/'run.json');assert r['state']=='reclaimed',job
    for k,v in r['evidence_sha256'].items():assert hashlib.sha256((p/k).read_bytes()).hexdigest()==v,k
    return p
def save(name,x):(base/(name+'.json')).write_text(json.dumps(x,indent=1))
def timing(job,extra,key):
    p=source(job)
    s=(base.parent/'moments/timing.py').read_text().split("if __name__")[0]
    s=s[:s.index("+([('R','readOnly')")]+'+extra'+s[s.index(':\n        gain='):]
    ctx=dict(extra=extra)
    exec(s,ctx)
    d=read(p/'images.json')
    if key=='early':
        d=read(base/'interrupted.json')
    d={k:v for k,v in d.items() if (p/(k+'-time.json')).exists()}
    out=dict(job=job,images=d,inputs={},stats={})
    for k in d:
        item=read(p/(k+'-time.json'))
        out['inputs'][k]={i:item[i] for i in ['device','active','balls','images']}
        t=ctx['measure'](p,k)
        out['stats'][k]=t
        print(k,' '.join(u+' %.2f'%(v['median']*100) for u,v in t['tests'].items() if not u.endswith('-W')))
    save(key,out)
    return out
def probe(job,key):
    p=source(job);r=read(p/'probes.json')
    assert r['base']==r['restore']
    assert read(p/'base-validate.json')['images']==read(p/'restore-validate.json')['images']
    save(key,dict(job=job,data=r))
    for k,t in r.items():
        if not k.startswith('yaw'):print(k,[(j,round(v['peak']*1e6,1),v['over']) for j,v in t.items()])
    for j in r['base']:
        print(j,max(v[j]['peak'] for v in r.values()),sum(v[j]['over'] for k,v in r.items() if k!='restore'))
    return r
if __name__=='__main__':
    k='bf341380ac064cf68804d389764e562f'
    save('coverage',dict(job=k,data=read(source(k)/'coverage.json')))
    r=probe('18d219a3cd2f421fad7fe9ffc02a8cfc','diagnostic')
    extra=[('L','F'),('H','F'),('B','F'),('B','H'),('B','P'),('L','J'),('H','J')]
    stats=timing('b5771b509b374ba7951de48462c2c7ca',extra,'early')
    if '--partial' not in __import__('sys').argv:
        late=timing('aa1bf80fbc0f4a67b97fdaae5939d0d6',extra,'late')
        for k in ['W','F','P2','P','H','B','J','L','scaled','cubic','fourth']:
            assert all((source(q['job'])/(k+'.metal')).read_bytes()==(source(stats['job'])/(k+'.metal')).read_bytes() for q in [late])
        stats['inputs'].update(late['inputs'])
    for k,d in stats['inputs'].items():
        h=d['images']
        assert h['H']==h['B'] and h['P2']==h['P']
        if k!='fp':
            old=read(base.parent/'moments/results.json')[3]['poses'][k]['hashes']
            assert all(h[m]==old[m] for m in ['W','P2','F','J'])
        if k=='fp':
            original=read(base/'interrupted.json')['fp']
            assert all(v==(original[j] if j=='W' else original[j]['hash']) for j,v in h.items())
    if '--partial' not in __import__('sys').argv:
        r=probe('94f7bd14aeb84a76bac5b574e0dcaeb8','final_accuracy')
        assert len(r)==32
        for k,d in r.items():
            assert d['F']['eligible']==d['J']['eligible']==d['L']['eligible']>=d['H']['eligible']
        for j in ['F','J','L','H']:
            pts=[v[j] for k,v in r.items() if k!='restore']
            print(j,sum(d['eligible'] for d in pts),sum(d['over'] for d in pts),max(d['allResolvedPeak'] for d in pts),max(d['p99'] for d in pts))
        common=probe('0329089dc76846ac9e0ddc018998dae6','matched')
        assert common.keys()==r.keys()
        for k,d in common.items():
            assert d['H']==r[k]['H'] and d['H']['eligible']==d['A3']['eligible']==d['A4']['eligible']
        for j in ['A3','A4','H']:
            pts=[v[j] for k,v in common.items() if k!='restore']
            print(j,sum(d['eligible'] for d in pts),sum(d['over'] for d in pts),max(d['allResolvedPeak'] for d in pts),max(d['p99'] for d in pts))
