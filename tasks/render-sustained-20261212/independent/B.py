"""Current eye residual, no inter-frame cache. Evaluate before shading eligibility separately from measurement."""
import sys
from pathlib import Path
root=Path(__file__).resolve().parent
sys.path.insert(0,str(root.parent/'deep'))
from inputs import scenes,margin,np,json
eyes={r['id']:np.array(r['eye']) for r in json.loads(Path('output/render-lowdim-20261113/pixel-lowk-r3/pixel-fixtures.json').read_text())['records']}
def dot(a,b):return (a*b).sum(-1,keepdims=True)
def length(a):return np.sqrt(dot(a,a))
def unit(a):return a/length(a)
X,Z=2.5399999618530273,.6349999904632568
L8=np.array([(X*i,3.,Z*(s+j)) for s in (-1,1) for i in (-.5,.5) for j in (-.5,.5)])
L4=np.array([(X*i,3.,Z*s*np.sqrt(1.25)) for s in (-1,1) for i in (-.5,.5)])
assert all(np.allclose((L8**k).mean(0),(L4**k).mean(0)) for k in range(4))
def S(c,L):
    p,n,v,r=np.split(c[:,None,:],[3,6,9],axis=-1)
    R=length(L-p);l=(L-p)/R;h=unit(l+v)
    N,M,H,B=dot(n,v),dot(n,l),dot(n,h),dot(v,h)
    assert min(N.min(),M.min())>.001 and min(H.min(),B.min())>0
    A=r**4;D=1+(A-1)*H**2;F=.012+.988*(1-B)**5
    K=N+np.sqrt(A+(1-A)*N*N);T=M+np.sqrt(A+(1-A)*M*M)
    w=(12.96944123374527*6.45159980621338/4/3.14159265**2)*M*l[:,:,1:2]/(R*R)*A/(D*D)*F/(K*T)
    return w[:,:,0].sum(1)*8/len(L)
def field(eye,t):
    i,j=np.indices((t+1,2*t+1)).reshape(2,-1)
    p=np.c_[j/t*1.27-1.27,np.full(len(j),.8),i/t*1.27-.635]
    q=np.c_[p,np.tile([0.,1.,0.],(len(j),1)),unit(eye-p),np.full(len(j),.8)]
    return (S(q,L8)-S(q,L4)).reshape(t+1,2*t+1)
def sample(f,p):
    t=len(f)-1
    u,v=((p[:,[0,2]]+[1.27,.635])*t/1.27).T
    j=np.minimum(u.astype(int),2*t-1);i=np.minimum(v.astype(int),t-1)
    du=u-j;dv=v-i
    return (1-dv)*((1-du)*f[i,j]+du*f[i,j+1])+dv*((1-du)*f[i+1,j]+du*f[i+1,j+1])
def gates(x):
    a=np.minimum(np.minimum((x[:,4]-.995)/.001,(.025-abs(x[:,9]-.8))/.005),(x[:,7]-.25)/.02)
    u=a.clip(0,1)
    return a>=0,u*u*(3-2*u)
factor=.35*1.7*12.92*255
def stats(e):
    return dict(maximum=float(e.max()),p99=float(np.quantile(e,.99)),above1e4=int((e>1.e-4).sum()),stress=float(e.max()*factor))
def motion(x,eye):
    q=x.copy();q[:,6:9]=unit(eye-q[:,:3])
    return (S(q,L4)+sample(field(eye,16),q)-S(q,L8))*factor,*gates(q)
out={};total=0;cost=0;counts=np.zeros(3,int);hist={}
for name,raw,k,bed,balls,y in scenes():
    p,n,v,r=raw[:,:3],unit(raw[:,4:7]),unit(raw[:,8:11]),raw[:,11]
    ok=bed&(margin(p,balls)>1.e-5)&(abs(p[:,1]-.8)<2.e-5)&(abs(p[:,0])<=1.27)&(abs(p[:,2])<=.635)&(n[:,1]>=.97)&(r>=.72)&(r<=.88)&(dot(n,v)[:,0]>.05)
    assert not y[ok,3].any() and not y[ok,7].any()
    x=np.c_[p,n,v,r][ok]
    ref=y[ok,12:15]
    eye=eyes[name];hard,w=gates(x)
    approx=S(x,L4)
    def err(e):return abs(e[:,None]*[1,.985,.96]-ref).max(1)
    cases={'math8':err(S(x,L8)),'four':err(approx)}
    for t in [4,8,16,32]:
        grid=field(eye,t)
        cases[str(t)]=err(approx+sample(grid,x))
        if t==16:
            cases['hard']=cases['16']*hard
            cases['blend']=cases['16']*w
            cases['halfTable']=err(approx+sample(grid.astype('f2').astype(float),x))*w
    for a,e in cases.items():hist.setdefault(a,[]).append(e)
    current=int(8*(len(y)+7*y[:,3].sum()))
    total+=current
    cnt=np.array([(w==0).sum(),((w>0)&(w<1)).sum(),(w==1).sum()])
    counts+=cnt
    saved=int(4*(cnt[2]-cnt[1])-561*12);cost+=saved
    a,m,u=motion(x,eye);b,h,z=motion(x,eye+[.001,0.,0.])
    mapping=np.zeros(600*400,np.uint8);mapping[k]=1;mapping[k[ok][w>0]]|=2;mapping[k[ok][w==1]]=2
    tiles=mapping.reshape(100,4,75,8).transpose(0,2,1,3).reshape(-1,32)
    groups=np.bitwise_or.reduce(tiles,axis=1)
    out[name]=dict(eye=eye.tolist(),eligible=len(x),counts=cnt.tolist(),original=current,saved=saved,mixed=int((groups==3).sum()),withCandidate=int((groups>=2).sum()),hardSwitch=int((h!=m).sum()),motion=[float(abs(e).max()) for e in [a-b,a*m-b*h,a*u-b*z]],blend=stats(cases['blend']))
assert counts.sum()==431102 and total==849015*8
out['all']=dict(counts=counts.tolist(),original=total,saved=cost,net=cost/total,errors={a:stats(np.concatenate(e)) for a,e in hist.items()})
p=np.array([[.44,.8,.515]]);n=unit(np.array([[.06,1.,.06]]));v=unit(np.array([[1.,.32,.4]]));q=np.c_[p,n,v,.7801]
assert gates(q)[1][0]==1
out['counterexample']={}
for height in [.01,.2,.3,.5,1.]:
    eye=p[0]+height*v[0]/v[0,1]
    e=abs(S(q,L4)+sample(field(eye,16),q)-S(q,L8))
    out['counterexample'][str(height)]=stats(e)
print(json.dumps(out,indent=2,allow_nan=False))
