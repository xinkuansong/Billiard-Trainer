from setup16 import *
sys.path.insert(0,str(here/'light'))
import fixed16 as L
def evidence(job):
    path=Path('output/local-test-runs')/job
    meta=json.loads((path/'run.json').read_text())
    assert meta['state']=='reclaimed'
    p=path/'evidence'
    for name,h in meta['evidence_sha256'].items():assert digest((p/name).read_bytes())==h
    return p
def measure(job,tags,n,kind):
    p=evidence(job)
    rows=json.loads((p/'cost.json').read_text())
    assert 'Validation Enabled' in (p/'verify.log').read_text()
    assert all(v<750 and k==0 for v,k in json.loads((p/(kind+'-cpu.json')).read_text())[-3:])
    data=rows.pop('rows')
    assert len(data)==72 and all(len(r['gpu'])==12 and min(r['gpu'])>0 and r['thermal']<2 for r in data)
    out=dict(job=job,config=rows,arms={},accuracy={})
    def q(x):return np.percentile(x,[50,95]).tolist()
    for arm in 'W'+tags:
        out['arms'][arm]=a=dict(ms=q([x for r in data if r['arm']==arm for x in r['gpu']]))
        if arm=='W':continue
        g=[];noise=[]
        for i in range(12):
            group=[r for r in data if r['turn']==i]
            order=''.join(r['arm'] for r in group)
            f,b=tags if i%4<2 else tags[::-1]
            assert order==(f'WW{f}W{b}W' if i%2==0 else f'W{b}W{f}WW')
            j=order.index(arm);u=np.array([r['gpu']for r in group]).mean(1)
            g.append(1-2*u[j]/(u[j-1]+u[j+1]))
            noise.append(abs(1-(u[-1]/u[-2]if i%2 else u[1]/u[0])))
        a.update(gain=np.median(g),order=[np.median(g[i::2])for i in (0,1)],wins=int((np.array(g)>0).sum()),noise=np.median(noise),pairs=g)
        print(kind,arm,a['gain'],a['wins'],a['order'],a['noise'],out['arms']['W']['ms'],a['ms'])
    eyes=np.fromfile(p/'eyes.bin','<f4').reshape(-1,4)
    from dense import inputs
    for i,(group,key,eye,x)in enumerate(inputs()):
        if i>=n:break
        assert np.array_equal(eye.astype('f'),eyes[i,:3])
        target=L.src.truth(x,L.src.L8)
        for arm in 'W'+tags:
            y=np.fromfile(p/f'{arm}{i}','<f4')
            assert np.isfinite(y).all() and len(y)==len(target)
            delta=abs(y-target);peak=int(delta.argmax())
            if arm=='W':
                prior=sealed('full-'+str(i),full) if kind=='tile' else sealed('P'+str(i),'bf7a0b777ed44dcabfe431543096b3b3') if i<52 else None
                if kind=="dense":prior=sealed("F"+str(i),"2638fad0b4534313bf877304b16053be") if i<64 else None
                if prior is not None:assert prior==y.tobytes()
            if arm=='M':
                peer=np.fromfile(p/f'F{i}','<f4')
                out['mirrorDiff']=max(out.get('mirrorDiff',0),float(abs(y-peer).max()))
            v=out['accuracy'].setdefault(arm,dict(n=0,over=0,peak=0,failures={}))
            v['n']+=len(y)
            cnt=int((delta>.0001).sum());v['over']+=cnt
            if cnt:v['failures'][group+'/'+key]=cnt
            if delta[peak]>v['peak']:v.update(peak=delta[peak],point=peak,name=group+'/'+key,expected=target[peak],actual=float(y[peak]))
    print(out['accuracy'],out.get('mirrorDiff'))
    (here/(kind+'.json')).write_text(json.dumps(out,indent=1,allow_nan=False)+'\n')
if __name__=='__main__':
    measure('bf7a0b777ed44dcabfe431543096b3b3','PT',52,'tile')
    measure('2638fad0b4534313bf877304b16053be','FM',64,'anchor')
    measure('bbb9c82bf8b64aa0a03680e405955a7f','FM',85,'dense')
