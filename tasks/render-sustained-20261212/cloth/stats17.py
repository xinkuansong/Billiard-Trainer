from make import *
def stats17(ev,work,route):
    stats={}
    def codes(x):
        x=np.clip(x,0,1)
        return np.rint(255*np.where(x<=.0031308,12.92*x,1.055*x**(1/2.4)-.055))
    for f in sorted(work.glob('[01]D-*.bin')):
        x=np.fromfile(f,'<u8').reshape(-1,3)
        assert len(x)>300 and x[:,0].max()<2360*1640
        a,b=[x[:,j].copy().view('<f2').reshape(-1,4).astype(float) for j in (1,2)]
        assert np.isfinite(a+b).all() and np.array_equal(a[:,3],b[:,3])
        rgb=np.max(abs(codes(a)-codes(b)),1)
        delta=np.max(abs(a-b),1)
        ids=np.argsort(-delta)[:4]
        stats[f.stem]=dict(n=len(x),peak=delta.max(),over001=int((delta>.001).sum()),proxy=int((rgb>0).sum()),
            over1=int((rgb>1).sum()),codes=int(rgb.max()),worst=np.c_[x[ids,0]%2360,x[ids,0]//2360,a[ids],b[ids]].tolist(),sha=digest(f.read_bytes()))
        f.unlink()
    assert len(stats)==12
    (ev/(route+'-image.json')).write_text(json.dumps(stats,indent=1))
    print('peak',max(x['peak'] for x in stats.values()),'codes',max(x['codes'] for x in stats.values()),flush=True)
    assert max(x['codes'] for x in stats.values())<=2
