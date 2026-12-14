"""Verify evidence, reuse timing estimator and keep CPU cost separate."""
from pathlib import Path
import json,numpy as np,hashlib,sys
home=Path(__file__).resolve().parent
sys.path.insert(0,str(home.parent/'reduced'))
from report import source,read
def save(k,obj):
    (home/(k+'.json')).write_text(json.dumps(obj,indent=1,allow_nan=False)+'\n')
def measure(job,stages=False):
    p=source(job)
    earlier={}
    for k in ['early','late']:earlier.update(read(home.parent/'reduced'/(k+'.json'))['inputs'])
    s=(home.parent/'moments/timing.py').read_text().split('if __name__')[0]
    s=s[:s.index("+[(a,'P2')")]+"+[('D','T'),('G','T')]"+s[s.index(':\n        gain='):]
    if stages:
        s=s.replace("len(seq)==11","len(seq)==8").replace("ids[-1]==10","ids[-1]==7").replace("[('D','T'),('G','T')]","[('X','Y'),('O','V')]")
    ctx={}
    exec(s,ctx)
    data=dict(job=job,exploratory=(p/'busy.txt').exists(),cpu=read(p/'cpu.json')[-4:],poses={})
    for pose,images in read(p/'images.json').items():
        r=read(p/(pose+'-time.json'))
        assert r['images']['W']==earlier[pose]['images']['B'] and r['balls']==earlier[pose]['balls']
        t=ctx['measure'](p,pose)
        z=data['poses'][pose]=dict(images=images,stats=t,encode_us={},wall_ms={})
        for k in t['times']:
            for name,attr,scale in [('encode_us','encode',1000),('wall_ms','wall',1)]:
                z[name][k]=(np.percentile([v for row in r['rows'] if row['arm']==k for v in row[attr]],[50,95])*scale).tolist()
        print(pose,round(t['base'],3),round(t['threshold']*100,1),' '.join(k+':%.2f%s'%(m['median']*100,'+' if m['signal'] else '') for k,m in sorted(t['tests'].items())))
        print('encode',*(round(z['encode_us'][k][0],2) for k in ('WXYOV' if stages else 'WDG')),'thermal',t['thermal'],'peaks',[(k,d['changed'],round(1e6*d['peak'])) for k,d in images.items() if d['changed']])
    save('stages' if stages else 'results',data)
def motion(job):
    p=source(job)
    data=read(p/'motion.json')
    assert data['base']==data['restore']
    for k,r in data.items():
        print(k,r['same'],r['counts']['D'],r['counts']['G'],*[r[a]['shadowMiss'] for a in ['I','Jx']],*[round(1e6*r[a][t]['peak'],3) for a in ['I','Jx'] for t in ['spec','diffuse']])
    save('motion',dict(job=job,poses=data))
if __name__=='__main__':
    if sys.argv[1]!='-':measure(sys.argv[1])
    if len(sys.argv)>2 and sys.argv[2]!='-':motion(sys.argv[2])
    if len(sys.argv)>3:measure(sys.argv[3],True)
    if len(sys.argv)>4:
        job=sys.argv[4]
        p=source(job)
        rows=read(p/'temporal.json')
        assert rows['move0']==rows['move0back']
        for name in ['W','X','Y']:
            assert (p/(name+'.metal')).read_bytes()==(source(sys.argv[3])/(name+'.metal')).read_bytes()
        save('temporal',dict(job=job,poses=rows))
        for name in ['X','Y']:
            print(name, {k:max(v[name].get(k,0) for v in rows.values()) for k in rows['move1'][name]})
    raw=read(home/'irradiance.json')
    p=source(raw['job'])
    for k,digest in raw['hashes'].items():
        assert read(p/(k+'-validate.json'))['images']['raw']==digest
    assert all(v['outsideDisagreement']==0 for v in raw['poses'].values())
