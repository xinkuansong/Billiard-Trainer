"""Check each managed artifact and derive paired metrics, without GPU work."""
import json,hashlib,sys,subprocess,shutil
from pathlib import Path
import numpy as np
here=Path(__file__).resolve().parent
if not __debug__:raise RuntimeError('assertions required')
def read(f):return json.loads(f.read_bytes())
proof={}
def verify(key,uid,files=(),success=True):
    run=Path('output/local-test-runs')/uid
    ev=run/'evidence'
    m=read(run/'run.json')
    assert m['state']=='reclaimed' and (m['exit_code']==0)==success
    for name,h in m['evidence_sha256'].items():
        assert hashlib.sha256((ev/name).read_bytes()).hexdigest()==h
    for name in files:
        assert (ev/name).read_bytes()==(here/name.removeprefix('third-')).read_bytes()
    if success and key!="repeat":
        log=(ev/'validate.log').read_text().lower()
        assert 'validation enabled' in log and 'error:' not in log
    proof[key]=dict(id=uid,success=success,files=len(m['evidence_sha256']))
    return ev
verify('sourcePath','09ee3fc818694397ab54b8724a6c1903',success=False)
verify('controlSetup','eec7ef2561c748379bd81fe0ad81ccba',success=False)
c=verify('clip','21e14ef676bc4b48946afa97c1ff11ff',['third-C.py','third-transform.swift','third-sample.swift'])
cm=verify('material','e54a881b5ae14e6a87a0d1737569edfc',['Cmaterial.py'])
d=verify('isolated','d4588a93cbb9436f9b4248524b03a7cd',['D.py','D.swift'])
df=verify('full','a6429212450a4235baf3830faba038fd',['Dfull.py','Dfull.swift'])
b=verify('quadrature','865c3d3ef0ab4c1dbf7489d0969c636d',['Bscene.py','B.metal'])
for k in ['A','B']:
    assert json.loads(subprocess.check_output([sys.executable,'-B',here/(k+'.py')]))==read(here/(k+'.json'))
def compare(groups,hashes,order):
    for i,g in enumerate(groups):
        assert ''.join(x['arm'] for x in g)==['WW',order,order[1:]+order[0],order[2]+order[:2],'WW',order[1]+order[0]+order[2],order[0]+order[2]+order[1],order[::-1],'WW'][i]
        for r in g:
            h=hashes[r['arm']]
            assert r['thermal']<2 and r['first']==h[0] and r.get('tail',r.get('last'))==h[-1]
            assert min(r['gpu'])>0 and len(r['gpu'])==12
    def delta(a,b,m):return 100*(1-sum(b[m])/sum(a[m]))
    noise=[abs(delta(a,b,'gpu')) for a,b in groups[::4]]
    t=dict(noise=noise,threshold=max(5,2*np.median(noise)))
    for arm in order:
        values=[v for g in groups if len(g)==3 for r in g if r['arm']==arm for v in r['gpu']]
        t[arm]=np.percentile(values,[50,95]).tolist()
    for a,b in [(order[0],order[1]),(order[1],order[2]),(order[0],order[2])]:
        vals=[];before=[]
        for g in groups:
            if len(g)==2:continue
            r={v['arm']:v for v in g}
            vals.append([delta(r[a],r[b],m) for m in ('gpu','wall','encode')])
            before.append(list(r).index(a)<list(r).index(b))
        vals=np.array(vals)
        side=[float(np.median(vals[np.array(before)==k,0])) for k in (True,False)]
        avg=np.median(vals,axis=0)
        t[a+b]=dict(benefit=avg.tolist(),byOrder=side,pairs=vals[:,0].tolist(),passed=bool(avg[0]>t['threshold'] and avg[1]>0 and min(side)>0))
    return t
for base,arms,keys in [(b,'WFQ','yaw roll spread moving rail fade edge high cluster lift empty'),(df,'WSX','yaw roll moving rail fade')]:
    result={}
    for k in keys.split():
        data=read(base/(k+'-time.json'))
        hashes=data['hashes'];n=len(hashes['W'])
        diffs=data.get('diff',data.get('frames'))
        assert len(diffs)==2*n
        x={}
        for a in arms[1:]:
            ds=[r for r in diffs if r['arm']==a]
            assert [r['frame'] for r in ds]==list(range(n))
            if base==b:
                for row in ds:
                    v=np.fromfile(base/f"{k}-{a}-{row['frame']}-time.delta",'<u4').reshape(-1,3)
                    paired=v[:,1:].copy().view('u1').reshape(-1,2,4).astype(int)
                    delta=abs(paired[:,0]-paired[:,1])
                    assert row['diff']==dict(changedPixels=len(v),changedChannels=np.count_nonzero(delta),maximumChannelDifference=int(delta.max(initial=0)))
            x[a]=[max(r['diff'][metric] for r in ds) for metric in ['changedPixels','maximumChannelDifference']]
        result[k]=dict(images=x,frames=n)
        if base==b and (base/f'W30-{k}.json').exists():
            archive=read(base/f'W30-{k}.json')['frames']
            assert hashes['W']==[r['a'] for r in archive]
            assert all(r['input']==archive[r['frame']]['input'] for r in diffs)
        if n==12 and k!='fade':
            times=read(b/f'{k}-timing.json') if base==b else [r for r in read(df/'timing.json') if r['key']==k]
            assert len(times)==24
            groups=[[r for r in times if r['group']==j] for j in range(9)]
            t=compare(groups,hashes,arms)
            result[k]['timing']=t
            print(k,[round(t[a]['benefit'][0],3) for a in (arms[:2],arms[1:],arms[0]+arms[2])],t[arms[0]+arms[2]]['passed'])
    (here/('Bscene.json' if base==b else 'Dfull.json')).write_text(json.dumps(result,indent=2)+'\n')
ctrl=verify('uniform','f324751b05534eabbc4822cc928f1d76',['third-Ccontrol.py'])
width=verify('width','e1212e4851b142b5a94f4ac420139f42',['Cwidth.py','variance.metal'])
assert json.loads(subprocess.check_output([sys.executable,'-B',here/'mips.py']))==read(here/'mips.json')
for ev,label in [(c,'C'),(ctrl,'Ccontrol'),(width,'Cwidth'),(d,'D')]:
    shutil.copyfile(ev/'result.json',here/(label+'.json'))
material=read(cm/'result.json')
assert material['flat']['rough']['q'][-1]>.05
(here/'Cposes.json').write_text(json.dumps({k:material[k] for k in ('turn','low')},indent=2)+'\n')
shutil.copyfile(df/'control.json',here/'Dcontrol.json')
for item in read(df/'control.json').values():assert item['count']>10000
for k in ['base','low']:
    r=read(ctrl/'result.json')[k+'Flat']
    assert r['rough']['q'][-1]==0 and r['rough-ref']==[.7998046875]*5
    r=read(ctrl/'result.json')[k+'Tex']
    assert r['rough-ref'][3]-r['rough-ref'][1]>.001
    dd=read(d/'result.json')
    assert dd[k]['pbr-areaOut/pbr-none'][0]==0<dd[k]['pbr-area/pbr-none'][0]
    assert dd['sha']['w30-areaOut-'+k]==dd['sha']['w30-none-'+k]
clip=read(c/'result.json')
sparse=np.load(c/'sparse.npz')
for route,v in clip.items():
    for k in ['normal','linear','rough']:
        dist=abs(sparse[k+route]-sparse[k+'-ref']).max(2)
        assert np.array_equal(dist[:11],v[k])
assert clip['0']['large']==sparse['xy'][:11].tolist()
assert all(v['coverage']==0 for v in read(width/'result.json').values())
shutil.copyfile(c/'sparse.npz',here/'sparse.npz')
verify('stencil','b5d648e2c9f64f0c80b1ba28f78278ab',success=False)
ct=verify('direct','2abf29c5926d49dda7a91b733d30e4a4',['Ctime.swift','Ctime.py'])
repeat=verify('repeat','b886ef8ad47a422f8e0054a40915b481',['Cquiet.py','Ctime.py','Ctime.swift'])
for f in ['main.swift','forward.metal','time-images.json']:
    assert (ct/f).read_bytes()==(repeat/f).read_bytes()
assert all(not n and v<400 for v,n in read(repeat/'activity.json')[-4:-1])
for ct,file in [(ct,'Ctime.json'),(repeat,'Cquiet.json')]:
    results={}
    for k,im in read(ct/'time-images.json').items():
        assert im['match'] and im['native']==read(width/'result.json')[k]['linear-ref']
        doc=read(ct/(k+'-time.json'))
        groups=[[r for r in doc['rows'] if r['group']==i] for i in range(11)]
        orders=[''.join(r['arm'] for r in g) for g in groups]
        assert orders==['NN','NM','MN','MN','NM','NN','MN','NM','NM','MN','NN']
        vals=[];sides=[];controls=[]
        for g in groups:
            for x in g:
                assert len(x['gpu'])==16 and min(x['gpu'])>0 and x['thermal']<2 and x['hash']==im['native' if x['arm']=='N' else 'metal']
            a,b=g
            if a['arm']==b['arm']:
                controls.append(abs(100*(1-sum(b['gpu'])/sum(a['gpu']))))
                continue
            sides.append(a['arm']=='N')
            if a['arm']=='M':a,b=b,a
            vals.append([100*(1-sum(b[key])/sum(a[key])) for key in ('gpu','wall','encode')])
        p=np.array(vals)
        m=np.median(p,0)
        sides=[float(np.median(p[np.array(sides)==b,0])) for b in [True,False]]
        limit=max(5,2*np.median(controls))
        data=dict(images=im,pairs=p.tolist(),byOrder=sides,benefit=m.tolist(),noise=controls,threshold=limit,passed=bool(m[0]>limit and m[1]>0 and min(sides)>0),dedicatedSetupMS=doc['setup'])
        for arm in 'NM':
            data[arm]={key:np.percentile([v for order,g in zip(orders,groups) if order!='NN' for x in g if x['arm']==arm for v in x[key]],[50,95]).tolist() for key in ['gpu','encode','wall']}
        results[k]=data
        print(k,data['passed'],np.round([*m,*sides,*data['N']['gpu'],*data['M']['gpu'],*controls],4))
    (here/file).write_text(json.dumps(results,indent=2)+'\n')
(here/'receipts.json').write_text(json.dumps(proof,indent=2)+'\n')
print(len(proof),sum(r['files'] for r in proof.values()))
