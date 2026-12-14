"""Offline W30/B3 support analysis. From repo root with Python -B, NumPy, one BLAS thread."""
import io, sys, json, hashlib
from pathlib import Path
import numpy as np
here = Path(__file__).resolve().parent
root = here.parents[1]
sys.path.insert(0, str(root/'adaptive'))
from kernel11 import scenes, buf, unit, dot, lamps, visibility, cone
from gloss import root as samples

def read(job, key):
    path = Path('output/local-test-runs')/job
    data = (path/'evidence'/key).read_bytes()
    assert hashlib.sha256(data).hexdigest()==json.loads((path/'run.json').read_bytes())['evidence_sha256'][key]
    return data

def stats(p,b,m,den,guard):
    assert (m>0).all()
    k=cone(p,m,b)
    hist=np.zeros(65,int)
    for i in range(0,len(p),4096):
        q=p[i:i+4096,None,:]
        d=lamps(True)-q
        v=visibility(q,unit(d),dot(d,d),m[i:i+4096],b)
        assert np.isfinite(v).all() and v.min()>=0 and v.max()<=1
        rows=(v<1).sum(1)
        assert not rows[~k[i:i+4096]].any()
        hist+=np.bincount(rows,minlength=65)
    return np.array([den,len(m),k.sum(),(guard&~k).sum(),(guard&k).sum(),
                     len(m)-hist[0],hist@np.arange(65),hist[64]])

def show(x):
    a,m,k,c,g,h,t,f=map(int,x)
    return dict(all=a,near=m,cone=k,eligibleClear=c,eligibleCone=g,hit=h,attenuated=t,fullyAffected=f,
                nearPct=round(100*m/a,3),clearPctOfNear=round(100*(m-h)/m,3),
                raysPerHit=round(t/h,2) if h else None,nearDirectionsPct=round(100*64*m/(8*a+56*m),3),
                clearEligibleDirectionsPct=round(100*64*c/(8*a+56*m),3))

def archived():
    out={}
    for name,x,_,bed,_,y in scenes():
        b=np.frombuffer(buf(samples/name/'balls.bin'),'<f4').reshape(-1,4)
        sel=y[:,3]==1
        p,n,v,r=x[sel,:3],unit(x[sel,4:7]),unit(x[sel,8:11]),x[sel,11]
        ok=(n[:,1]>=.94)&(v[:,1]>=0)&(r>=.5)&(abs(p[:,0])<=1.4)&(abs(p[:,2])<=.78)&(abs(p[:,1]-.8)<=.1)
        out[name]=show(stats(p,b,y[sel,7].astype(int),len(y),ok))
    return out

def counters():
    # Read the original counts; class 1 marks near, domain, no candidate. Class 3 includes any fallback near.
    data=json.loads(read('e5953c69eeca42a38253d93a8b800e13','work.json'))
    out={}
    for key in ['entry','rolling','window']:
        for start in (0,12):
            rows=[data[key+str(i)] for i in range(start,start+12)]
            counts=np.array([r['classes'] for r in rows]).reshape(12,2,8).sum(1)
            a=np.array([r['full'] for r in rows])
            assert np.array_equal(counts.sum(1),a)
            m=counts[:,1:4].sum(1)
            total=8*a+56*m
            out[key+str(start)]=dict(full=int(a.sum()),near=int(m.sum()),mixed=int(sum(r['fractional'] for r in rows)),
                clear=int(counts[:,1].sum()),cone=int(counts[:,2].sum()),fallback=int(counts[:,3].sum()),
                nearPct=round(100*m.sum()/a.sum(),3),nearDirectionsPct=round(6400*m.sum()/total.sum(),3),
                sharesPct=(6400*counts[:,1:4].sum(0)/total.sum()).round(3).tolist())
    return out

def low(stride):
    # W27 cloth and seven opaque depth groups. Reuse only the read-only decoder and rasterizer.
    z={}
    exec((root/'factor/depth.py').read_text().split('def anisotropy')[0],z)
    z['S']=stride
    cam=z['low']
    job='2d8c258a1b5f4254a69884a1d8257059'
    frames=np.frombuffer(read(job,'slots.bin'),'<f4').reshape(2,12,16,4)
    pf=float(np.frombuffer(read(job,'camera.bin'),'<f4')[21])
    assert abs(pf-z['cam'][2,1,1])<1e-6
    result={k:[] for k in ['five','three']}
    for i in range(12):
        theta=(i-5.5)*.033
        c,s=np.cos(theta),np.sin(theta)
        M=np.array([[c,0,s,0],[0,1,0,0],[-s,0,c,0],[0,0,0,1]])@cam
        eye=M[:3,3]
        def project(pos):
            v=pos@np.linalg.inv(M).T
            assert v[:,2].max()<0
            q=-1/v[:,2]
            return q,np.c_[1180+820*pf*q*v[:,0],820-820*pf*q*v[:,1]]
        q,xy=project(z['cloth'])
        cloth=z['depth'](q,xy,z['triangles'][404])[0]
        q,xy=project(z['world'])
        other=np.maximum.reduce([z['depth'](q,xy,z['triangles'][j],u==2)[0] for _,j,_,u,_ in z['rows'] if j!=404])
        vis=(cloth>0)&(other<=cloth+1e-5)
        y,x=np.where(vis)
        ray=np.c_[(x*stride+.5-1180)/(820*pf),(820-y*stride-.5)/(820*pf),-np.ones(len(x))]@M[:3,:3].T
        p=eye+ray/cloth[vis,None]
        assert np.max(abs(project(np.c_[p,np.ones(len(p))])[1]-(np.c_[x,y]*stride+.5)))<1e-6
        v=unit(eye-p)
        for label,balls in zip(result,frames[:,i]):
            mask=np.zeros(len(p),int)
            blocked=np.zeros(len(p),bool)
            for j,(a,d,h,w) in enumerate(balls.astype(float)):
                if w<=0:continue
                center=np.array([a,.8+h,d])
                off=center-p
                t=dot(off,v)
                blocked|=(t>0)&(t<np.linalg.norm(eye-p,axis=1))&(dot(off,off)-t*t<.028575**2)
                rad=.028575+(h+.028575)/(2.2-h-.028575)*(np.hypot(a,d)+3.09313463302542)
                mask[(p[:,0]-a)**2+(p[:,2]-d)**2<=rad*rad]|=1<<j
            ix=(mask>0)&~blocked
            pp=p[ix]
            assert (pp[:,1]>=0).all()
            # Additional below-bed check on the interpolated positions.
            mm=mask[ix].copy()
            for j,(a,d,h,w) in enumerate(balls.astype(float)):
                if w<=0:continue
                r=.028576001524925232
                u=.2533283829689026
                rad=r+(.8+h-pp[:,1]+r)/(2.2-h-r-u)*(np.hypot(a,d)+2.484830617904663+u+r)
                mm[(pp[:,1]<.8)&((pp[:,0]-a)**2+(pp[:,2]-d)**2<=rad*rad)]|=1<<j
            flat=(abs(pp[:,1]-.8)<.00002)&(abs(pp[:,0])<=1.27)&(abs(pp[:,2])<=.635)
            result[label].append(stats(pp,balls,mm,int((~blocked).sum()),flat))
    return {k:dict(total=show(np.sum(t,axis=0)),frames=np.array(t).tolist()) for k,t in result.items()}

if __name__=='__main__':
    d=dict(samples=archived(),gpuMarkers=counters())
    print("Completed archive and marker counts",flush=True)
    for stride in [8,4,2]:
        d[str(stride)]=low(stride)
        print(stride,{k:v['total'] for k,v in d[str(stride)].items()},flush=True)
    (here/'count.json').write_text(json.dumps(d,ensure_ascii=False,allow_nan=False,indent=1)+'\n')
