"""B. Single-frame irradiance-independent selection. Input derivatives of unoccluded far specular."""
from inputs import scenes,margin,np,json
def dot(a,b):return (a*b).sum(-1,keepdims=True)
def length(a):return np.sqrt(dot(a,a))
def unit(a):return a/length(a)
X,Z=2.5399999618530273,.6349999904632568
L=np.array([(X*i,3.,Z*(s+j)) for s in (-1,1) for i in (-.5,.5) for j in (-.5,.5)])
def sg(c,grad=True):
    p,n,v,r=np.split(c[:,None,:],[3,6,9],axis=-1)
    R=length(L-p);l=(L-p)/R;hv=length(l+v);h=(l+v)/hv
    N,M,H,B=dot(n,v),dot(n,l),dot(n,h),dot(v,h)
    assert min(N.min(),M.min())>.001 and min(H.min(),B.min())>0
    A=r**4;D=1+(A-1)*H**2;F=.012+.988*(1-B)**5
    q=np.sqrt(A+(1-A)*N*N);t=np.sqrt(A+(1-A)*M*M)
    K=N+q;T=M+t
    w=(12.96944123374527*6.45159980621338/4/3.14159265**2)*M*l[:,:,1:2]/(R*R)*A/(D*D)*F/(K*T)
    if not grad:return w.sum(1)
    a=-(1+(1-A)*N/q)/K
    b=1/M-(1+(1-A)*M/t)/T
    d=-4*(A-1)*H/D;e=-4.94*(1-B)**4/F
    gr=4*r**3*(1/A-2*H**2/D-(1-N**2)/(2*q*K)-(1-M**2)/(2*t*T))
    gn=a*v+b*l+d*h
    gh=d*n+e*v;u=(gh-h*dot(h,gh))/hv
    gv=a*n+e*h+u;gl=b*n+u+[0,1,0]/l[:,:,1:2]
    gp=(2*l-gl+l*dot(l,gl))/R
    return w.sum(1),(w*np.concatenate((gp,gn,gv,gr),axis=-1)).sum(1)
def centered(z):
    c=z.mean(1)
    for j in (3,6):c[:,j:j+3]=unit(c[:,j:j+3])
    u=z-c[:,None,:]
    deviations=np.stack([length(u[:,:,k:k+3]).max((1,2)) for k in (0,3,6)]+[abs(u[:,:,9]).max(1)],axis=1)
    return c,u,deviations
factor=.35*1.7*12.92*255
limits=np.array([.04,.035,.05,.03])
color=[1,.985,.96]
def counter():
    P=np.array([-1.1,.8,.49]);V=unit(np.array([-1.,.12,0.]));eye=P+2.2*V
    i,j=np.indices((4,4)).reshape(2,16)-1.5
    z=np.array([0.,0.,1.]);v=unit(V+(i[:,None]*z+j[:,None]*np.cross(z,V))/2850)
    p=eye-v*((eye[1]-.8)/v[:,1:2]);m=(i+j)%2==0
    n=unit(np.where(m[:,None],[-.19,1.,.015],[-.18,1.,-.054]));r=np.where(m,.782,.724)
    x=np.c_[p,n,v,r];c,u,dev=centered(x[None]);s,g=sg(c)
    err=abs(sg(x,False)-s-dot(g,x-c))
    assert (dev<=limits).all() and (n[:,1]>=.97).all() and err.max()*factor>1
    return dict(peak=float(err.max()*factor),deviations=dev.tolist(),nv=float(dot(n,v).min()))
out={'counterexample':counter(),'scenes':{},'variants':{}}
denom=0
allErrors={}
for name,raw,k,bed,balls,y in scenes():
    p,n,v,r=raw[:,:3],unit(raw[:,4:7]),unit(raw[:,8:11]),raw[:,11]
    x=np.c_[p,n,v,r]
    ok=bed&(margin(p,balls)>1.e-5)&(abs(p[:,1]-.8)<2.e-5)&(abs(p[:,0])<=1.27)&(abs(p[:,2])<=.635)&(n[:,1]>=.97)&(r>=.72)&(r<=.88)&(dot(n,v)[:,0]>.05)
    grid=np.full(400*600,-1);grid[k[ok]]=np.where(ok)[0]
    count=int(len(x)+7*y[:,3].sum());denom+=count
    out['scenes'][name]=dict(points=len(x),weighted=count)
    for w in (2,4,8):
        g=grid.reshape(400//w,w,600//w,w).transpose(0,2,1,3).reshape(-1,w*w)
        g=g[(g>=0).all(1)]
        c,u,dev=centered(x[g]);s,d=sg(c)
        assert not y[g,3].any() and not y[g,7].any()
        if w==4:
            diff=max(float(abs((sg(c+delta,False)-sg(c-delta,False))/2e-6-d[:,[j]]).max()) for j,delta in enumerate(np.eye(10)*1e-6))
            exact=sg(x[g.ravel()],False)*color
            rawError=float(abs(exact-y[g.ravel(),12:15]).max())
            assert diff<1e-8 and rawError<1e-6
            out['scenes'][name].update(gradientError=diff,referenceError=rawError)
        for m,label in [(np.ones(len(g),bool),'all'),((dev<=limits).all(1),'guard')]:
            key=str(w)+label
            truth=y[g[m],12:15]
            pred=(s[m,None,:]+dot(d[m,None,:],u[m]))*color
            e=abs(pred-truth).max(-1)*factor
            flat=abs(s[m,None,:]*color-truth).max(-1)*factor
            allErrors.setdefault(key,[]).append((e,flat))
            out['scenes'][name][key]=dict(n=e.size,peak=float(e.max(initial=0)),share=e.size/count)
for key,data in allErrors.items():
    err,flat=[np.concatenate(z) for z in zip(*data)]
    out['variants'][key]=dict(points=err.size,share=err.size/denom,p99=float(np.percentile(err,99)),peak=float(err.max()),above=int((err>1).sum()),flatAbove=int((flat>1).sum()))
out['weighted']=denom
print(json.dumps(out,indent=2,allow_nan=False))
