from play import program,stream
from make import *
def run(job,route):
    p=Path('output/local-test-runs')/job
    m=json.loads((p/'run.json').read_bytes())
    assert m['state']=='reclaimed'
    for k in m['evidence_sha256']:sealed(k,job)
    assert sealed('main.swift',job).decode()==program()
    assert [sealed(k,job) for k in ['slots.bin','poses.bin']]==list(stream())
    assert b'Validation Enabled' in sealed(route+'check.log',job)
    for label in ['W','D','pre']:
        k=route+'-'+label+'.surface'
        assert sealed(k,job)==sealed(k,'1090f253256e42e2848d07e3ad838eb2')
    read=lambda k:json.loads(sealed(route+k+'.json',job))
    a=read('');rows=a['rows']
    assert a['frames']==digest(stream()[0]) and a['poses']==digest(stream()[1])
    assert all(x<750 and not y for x,y in read('-cpu')[-3:])
    assert len(rows)==64 and all(r['thermal']<2 and len(r['gpu'])==60 and min(r['gpu'])>0 for r in rows)
    h=read('-check')
    assert len(h)==36 and all(v==h[k[:-5]] for k,v in h.items() if k.endswith('again'))
    out=dict(job=job,device=a['device'],size=a['size'],hashes=h,images=read('-image'),timings={})
    for i,label in enumerate(['first','third']):
        pairs=[];drift=[];timing={}
        for r in range(8):
            t=[x for x in rows if x['round']==r and x['view']==i]
            seq=''.join(x['tag'] for x in t)
            assert seq==('WDWW' if r%2 else 'WWDW')
            j=seq.index('D')
            x=np.array([u['gpu'] for u in t])
            ref=(x[j-1]+x[j+1])/2
            drift.append(abs(1-x[-1].sum()/x[-2].sum()) if r%2 else abs(1-x[1].sum()/x[0].sum()))
            pairs.append(1-x[j].sum()/ref.sum())
        for tag in 'WD':
            q=[x for x in rows if x['view']==i and x['tag']==tag]
            t=np.array([x['gpu'] for x in q]);b=np.array([x['cpu'] for x in q])
            timing[tag]=dict(gpu=np.percentile(t,[50,95,99,100]).tolist(),first=np.median(t[:,0]),
                total=np.median(t.sum(1)),cpuFirst=np.median(b[:,0]),cpuTotal=np.median(b.sum(1)))
        gain=np.median(pairs)
        order=[np.median(pairs[j::2])for j in (0,1)]
        limit=max(.05,2*np.median(drift))
        im=[z for k,z in out['images'].items() if k[0]==str(i)]
        result=dict(timing=timing,order=order,gain=gain,limit=limit,pairs=pairs,drift=drift,wins=sum(int(x>0)for x in pairs),
           peak=max(z['peak'] for z in im),code=max(z['codes']for z in im),gt1=sum(z['over1']for z in im),
           speedPass=bool(gain>limit and min(order)>0 and timing['D']['gpu'][1]<=timing['W']['gpu'][1]))
        out['timings'][label]=result
        print(route,label,round(gain*100,3),result['wins'],np.round(np.array(order+[limit])*100,2),result['speedPass'],result['peak'],result['code'])
        for tag,y in timing.items():print(tag,np.round([y['total'],y['first'],*y['gpu'],y['cpuFirst'],y['cpuTotal']],3))
    (here/(route+'-60.json')).write_text(json.dumps(out,indent=1,allow_nan=False)+'\n')
if __name__=='__main__':
    for route in sys.argv[2:] or ('W30','B3'):run(sys.argv[1],route)
