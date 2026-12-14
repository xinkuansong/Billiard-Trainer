"""Independent restricted-domain test after observing focused failures."""
from edge16 import json,Path,np,src,unit,node32,packed,sparse15,anchors,evaluate,interp,sample

def cases():
    e=np.array(json.loads(Path(__file__).with_name('blocks16.json').read_bytes())['tests']['base']['witness']['eye'])
    yield 'focused',e,sample(e,True)
    rng=np.random.default_rng(741612)
    for i,e in enumerate(rng.uniform([-1.8,.88,-.38],[-1.48,.97,.38],(20,3))):
        p=rng.uniform([-1.26,.8,-.59],[-.85,.8,.59],(32768,3))
        r=rng.uniform(-1,-.87,len(p))
        t=rng.uniform(np.pi-.75,np.pi+.75,len(p))
        radius=(1-1e-10)*np.sqrt(1-(.985+.01*r*r)**2)
        n=np.c_[radius*np.cos(t),np.sqrt(1-radius*radius),radius*np.sin(t)]
        v=unit(e-p)
        ok=((n*v).sum(1)>.001)&(v[:,1]>=.05)&(np.linalg.norm(e-p,axis=1)>=.5)
        x=np.c_[p,n,v,.8+.05*r]
        yield str(i),e,x[ok]

def main():
    a=packed()
    models={n:anchors(a,n,0) for n in [16,20,21,24]}
    src.candidate=lambda p,v,m,r:m.copy()
    sparse15.mode='log'
    estimate=node32()
    out={}
    for key,e,x in cases():
        ref=src.truth(x,src.L8)
        p,_,_=src.points(e)
        direct=sparse15.sparse(p,unit(e-p),a.transpose(0,2,1).reshape(96*20,-1).T.copy(),None)
        grids={'direct':direct}
        for n,model in models.items():
            y=evaluate(e,model)
            for k in ([6,8] if n in (16,20) else [6]):
                grids[f'{n}-{k}']=interp(e,model[0],n,y,k,0,0)
        for name,q in grids.items():
            group='focus' if key=='focused' else 'new'
            row=out.setdefault(group,{}).setdefault(name,dict(n=0,over=0,peak=0,fail={}))
            ans=estimate(e,x,q,None,False)
            err=abs(ans-ref)
            assert np.isfinite(err).all()
            m=int((err>1e-4).sum())
            row['n']+=len(x);row['over']+=m
            if m:row['fail'][key]=m
            j=err.argmax()
            if err[j]>row['peak']:
                row.update(peak=float(err[j]),key=key,eye=e.tolist(),input=x[j].tolist(),truth=ref[j],estimate=ans[j])
    print(json.dumps(out,allow_nan=False,indent=1))
if __name__=='__main__':main()
