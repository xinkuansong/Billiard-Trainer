from pathlib import Path
import hashlib,json,numpy as np,sys
def record(cases,readImage):
    out={}
    for pose in cases:
        xx,yy,gate,alpha=readImage(pose,'raw')
        full=alpha==2
        use=full&(gate==1)
        row=out[pose]=dict(full=int(full.sum()),eligible=int(use.sum()),outside=int((full&(gate==0)).sum()))
        for k,x in [('X',xx),('Y',yy)]:
            assert use.any() and x.min()>=0
            fallback=x[full&(gate==0)]
            val=x[use].astype(float)*1e-5
            row[k]=dict(outsidePeak=float(fallback.max(initial=0))*1e-5,peak=float(val.max()),over=int((x[use]>10).sum()),p99=float(np.quantile(val,.99)),allPeak=float(x.max())*1e-5)
        row['outsideDisagreement']=int(((xx!=yy)&full&(gate==0)).sum())
    assert out['base']==out['restore']
    assert readImage('base','raw').tobytes()==readImage('restore','raw').tobytes()
    return out

if __name__=='__main__':
    root=Path('output/local-test-runs')/sys.argv[1]
    ev=root/'evidence'
    cases=sorted(p.name.split('-')[0] for p in ev.glob('*-validate.json'))
    assert len(cases)==11
    hashes={}
    def readImage(pose,key):
        data=(root/'work'/(pose+'-'+key+'.rgba')).read_bytes()
        hashes[pose]=hashlib.sha256(data).hexdigest()
        assert hashes[pose]==json.loads((ev/(pose+'-validate.json')).read_text())['images'][key]
        a=np.frombuffer(data,'<f2').reshape(-1,4).astype('f')
        assert np.isfinite(a).all()
        return a.T
    out=record(cases,readImage)
    for k,v in out.items():print(k,v['eligible'],v['outsideDisagreement'],v['X']['outsidePeak'],v['X']['peak'],v['Y']['peak'])
    Path(__file__).with_name('irradiance.json').write_text(json.dumps(dict(job=sys.argv[1],hashes=hashes,poses=out),indent=1)+'\n')
