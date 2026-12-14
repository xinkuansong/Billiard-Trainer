"""Validate the three offline research handoffs plus sealed sparse Metal output."""
from sources import here,Path,json,digest
import sys,numpy as np
def load(p):return json.loads(p.read_bytes())
def handoffs():
    slots=load(here/'slots/slots15.json')
    for url,sha in slots['inputs'].items():assert digest(Path(url).read_bytes())==sha
    keys=sorted(['cueBall']+['_'+str(i)for i in range(1,16)])
    checks=[]
    for name in ['chineseEightBall','nineBall']:
        game=load(Path('build/daily-clearance-interaction-v2/W9-standard/physical-games')/(name+'-steps.json'))
        sets=[sorted(keys.index(k) for k in step['before']['onTable'])for step in game]
        checks.append(sets)
    assert checks[0][11]==[4,5,6,13,15] and checks[1][9]==[13,14,15]
    assert slots['shots']==len(checks[0]+checks[1])==23
    assert sum(len(v)<=5 for v in checks[0]+checks[1])==6
    assert sum(map(len,checks[0]+checks[1]))==slots['oneSweep']['active']==184
    mat=load(here/'material/probe15.json')
    for k in ['Mac','W27']:
        a=mat[k]
        assert min(a['roughMinR'])==137 and len(a['roughMinR'])==12
        assert a['quadTests']==65536 and a['crossedMip3']==5268
        size=sum(v['count'] for v in a['cube'][2:])+128*64
        assert size*8==316*1024 and size*2==79*1024
    for f in ['surface15','sparse15','project15','log15']:
        data=load(here/'light'/(f+'.json'))
        for label,v in data.get('summary',data.get('tests')).items():
            records=v.get('groups',v)
            assert sum(g['n']for g in records.values())==1413546
            for g in records.values():
                assert g['over']==sum(g['failures'].values())
                assert np.isclose(abs(g['truth']-g['estimate']),g['peak'],rtol=0,atol=1e-14)
            print(f,label,sum(g['over']for g in records.values()),max(g['peak']for g in records.values()))
def metal(job):
    p=Path('output/local-test-runs')/job
    meta=load(p/'run.json')
    assert meta['state']=='reclaimed'
    p=p/'evidence'
    for f,h in meta['evidence_sha256'].items():assert digest((p/f).read_bytes())==h
    for f in ('field.metal','field.swift','field.py','light/sparse15.py','light/surface15.py'):
        assert (p/Path(f).name).read_bytes()==(here/f).read_bytes()
    assert all(n==0 and v<750 for v,n in load(p/'cpu.json')[-3:])
    a=load(p/'result.json')
    c=load(p/'cost.json')
    labels=load(p/'labels.json')
    assert sum((p/(f+'.bin')).stat().st_size for f in ('value','index','row','range'))==51090
    assert a['cost']['scalarFMA']==8666 and len(labels)==44 and a['n']==132
    assert all(k['thermal']<2 and k['gpu']>0 for k in c['rows'])
    assert sorted((k['loop'],k['i'])for k in c['rows'])==[(j,i)for j in range(3)for i in range(44)]
    assert sum(v['n']for v in a['groups'].values())==1413546
    sys.path.insert(0,str(here/'light'))
    import surface15 as src
    groups={}
    for i,(group,key,eye,x) in enumerate(src.inputs()):
        assert labels[i]==[group,key,len(x)]
        actual=np.fromfile(p/f'y{i}','<f4')
        delta=abs(actual-src.truth(x,src.L8))
        g=groups.setdefault(group,[0,0.,0])
        g[0]+=int((delta>.0001).sum());g[1]=max(g[1],delta.max());g[2]+=len(x)
    for k,(n,peak,total) in groups.items():
        row=a['groups'][k]
        assert n==row['over'] and total==row['n'] and abs(row['peak']-peak)<1e-13
    a.update(job=job,scratch=c['basis']+c['intermediate'],texture=c['grid'],
             loops=[np.median([t['gpu']for t in c['rows']if t['loop']==i])for i in range(3)])
    print(a['median'],a['p95'],a['loops'],groups)
    (here/'field.json').write_text(json.dumps(a,indent=1,allow_nan=False)+'\n')
if __name__=='__main__':
    handoffs()
    if len(sys.argv)>1:metal(sys.argv[1])
