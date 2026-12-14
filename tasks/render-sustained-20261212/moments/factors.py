"""Replay agent B's separated factors and inspect the independent corner."""
from check import *
P,A,H=8,48,16
def basis(q):
    a,b,r=q.T
    return np.array([a*0+1,a,b,r,a*a,b*b,r*r,a*b,a*r,b*r]).T
def exact(x):
    a=truth(x,L);b=truth(x,L8)
    return np.c_[a-b,a]
def tables():
    i,j=np.indices((P+1,2*P+1)).reshape(2,-1)
    pos=np.c_[j/P*1.27-1.27,np.full(len(j),.8),i/P*1.27-.635]
    i,j=np.indices((H+1,A)).reshape(2,-1)
    view=vec(np.cos(i/H*np.arccos(.30)),2*np.pi*j/A)
    m=np.concatenate((np.zeros((1,3)),np.eye(3),-np.eye(3),[[1,1,0],[1,0,1],[0,1,1]]))
    n=np.c_[m[:,0]*.1,np.sqrt(1-.01*(m[:,0]**2+m[:,1]**2)),m[:,1]*.1]
    x=np.tile(np.c_[n,.8+.025*m[:,2]],(len(view),1))
    dyn=np.c_[x[:,:3],np.repeat(view,len(m),axis=0),x[:,3]]
    def node(p):return exact(np.c_[np.tile(p,(len(dyn),1)),dyn])
    u=np.stack(list(map(node,pos))).reshape(len(pos),len(view),len(m),2)
    return np.einsum('pvac,ab->cpvb',u,np.linalg.inv(basis(m)).T)
def interp(t,u,v):
    n,m=t.shape[:2];i=v.astype(int).clip(0,n-2);j=u.astype(int)%m
    b=(v-i)[:,None];a=(u-u.astype(int))[:,None];k=(j+1)%m
    return (1-b)*((1-a)*t[i,j]+a*t[i,k])+b*((1-a)*t[i+1,j]+a*t[i+1,k])
def pred(x,coeff,r=12):
    m=coeff.shape[-1];cm=coeff.reshape(len(coeff),-1)
    if r==len(cm):q,d=np.eye(r),cm
    else:
        _,v=np.linalg.eigh(cm@cm.T);q=v[:,-r:];d=q.T@cm
        q,d=[a.astype('f2').astype(float) for a in (q,d)]
    wp=interp(q.reshape(P+1,2*P+1,r),(x[:,0]+1.27)*P/1.27,(x[:,2]+.635)*P/1.27)
    theta=np.arccos(x[:,7])/np.arccos(.3)*H
    phi=(np.arctan2(x[:,8],x[:,6])/(2*np.pi)%1)*A
    wv=interp(d.T.reshape(H+1,A,m*r),phi,theta).reshape(len(x),m,r)
    b=basis(np.c_[x[:,3]*10,x[:,5]*10,(x[:,9]-.8)/.025])[:,:m]
    return np.einsum('ni,nji,nj->n',wp,wv,b)
if __name__=='__main__':
    C=tables()
    x=np.array([[-1.02816161,.8,-.635,.04142852,.995,-.09087727,.18468701,.3,-.93589033,.775]])
    x[:,3:6]=unit(x[:,3:6]);x[:,6:9]=unit(x[:,6:9])
    print(json.dumps(dict(point=x.tolist(),gap={r:float((pred(x,C[0],r)-exact(x)[:,0])[0]) for r in [12,153]}),indent=1))
