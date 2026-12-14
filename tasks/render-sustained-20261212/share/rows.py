"""Analytic horizontal spans for three-state ball shadow masks. No GPU or app changes."""
from review import audit, here, rows, lights, K, R, np, Path, json
from shadow import transmission
STEP=.004
N=76
LINE=(np.arange(N)-N/2+.5)*STEP
DY=.00002
GUARD=.0001
EPS=np.hypot(STEP/np.sqrt(2.),DY)
def spans(ball,inside):
    x,z,h,w=ball
    assert w>=.85 and abs(h-R)<1e-7 and abs(x)<=1.27 and abs(z)<=.635
    lx,ly,lz=(lights-[x,.8+h,z]).T[:,:,None]
    if inside:
        fmax=max(1.e-6,K*(h+DY+R)/(2.2-DY))
        r=R-EPS-GUARD-fmax
        k=0.
        assert 0<r<h and h-DY>r+EPS
    else:
        r=R+EPS+GUARD+1.e-6
        k=K
    D=lx*lx+ly*ly+lz*lz-(r+k)**2
    A=D-lx*lx
    assert A.min()>0
    G=h*ly+r*(r+k)-lz*LINE
    B=G*lx
    C=D*(LINE**2+h*h-r*r)-G*G
    disc=B**2-A*C
    half=np.sqrt(np.maximum(0.,disc))/A
    mid=-B/A
    # Include boundary cells in outer spans; do not include them in inner spans.
    lo=np.searchsorted(LINE,mid-half,side='right' if inside else 'left')
    hi=np.searchsorted(LINE,mid+half,side='left' if inside else 'right')
    keep=(disc>0 if inside else disc>=0)&(lo<hi)
    lo=np.where(keep,lo,0).astype('u1')
    hi=np.where(keep,hi,0).astype('u1')
    # Independent direct minimization in q for every indexed cell.
    u=LINE[None,None,:]
    q=(G[:,:,None]-lx[:,:,None]*u)/D[:,:,None]
    residual=((u+q*lx[:,:,None])**2+(LINE[None,:,None]+q*lz[:,:,None])**2+
              (q*ly[:,:,None]-h)**2-(r+q*(r+k))**2)
    full=(np.arange(N)>=lo[:,:,None])&(np.arange(N)<hi[:,:,None])
    assert np.array_equal(full,residual<0 if inside else residual<=0)
    if inside:assert (q[full]>0).all()
    return lo,hi,full
def check(key):
    root=Path(key).parent
    a=rows(key,12)
    p,n=a[:,:3],a[:,4:7].copy()
    n/=np.linalg.norm(n,axis=1)[:,None]
    y=rows(next(f for f in audit['inputs'] if f.endswith(root.name+'/aa/reference-diagnostic.bin')),16)
    bed=(abs(p[:,1]-.8)<DY)&(abs(p[:,0])<=1.27)&(abs(p[:,2])<=.635)&(n[:,1]>=.97)
    sel=bed&(y[:,3]==1)
    p=p[sel]
    mask=y[sel,7].astype(int)
    balls=rows(root/'balls.bin',4)
    dark=np.zeros((len(p),64),bool)
    pending=np.zeros_like(dark,int)
    full=np.ones_like(dark,float)
    total=active=potential=blocked=outside=nonempty=0
    for j,b in enumerate(balls):
        if b[3]<=0: continue
        active+=1
        ol,oh,o=spans(b,False)
        il,ih,i=spans(b,True)
        assert not (i&~o).any()
        nonempty+=int((oh>ol).sum()+(ih>il).sum())
        ix=np.flatnonzero(mask&(1<<j))
        if not len(ix):continue
        x,z,h,w=b
        truth=transmission(p[ix],np.array([x,.8+h,z]),w)
        full[ix]*=truth
        col,row=np.floor((p[ix][:,[0,2]]-[x,z])/STEP+N/2).astype(int).T
        valid=(col>=0)&(col<N)&(row>=0)&(row<N)
        outside+=int((~valid).sum())
        # Out-of-range is always uncertain. Never silently clip to the last cell.
        def contains(lo,hi):
            zidx=np.clip(row,0,N-1)
            return ((col>=lo[:,zidx])&(col<hi[:,zidx])).T
        maybe=contains(ol,oh)|~valid[:,None]
        black=contains(il,ih)&valid[:,None]
        assert not ((~maybe&(truth!=1))|(black&(truth!=0))).any()
        dark[ix]|=black
        pending[ix]+=maybe&~black
        total+=truth.size
        potential+=int(maybe.sum())
        blocked+=int(black.sum())
    assert not (dark&(full!=0)).any()
    return dict(balls=active,pixels=len(p),gridBallChecks=active*N*N*64,
                input=total,maybe=potential,black=blocked,outsideSlots=outside,
                nonemptySpans=nonempty,uncertain=int(pending[~dark].sum()),fullDark=int(dark.sum()))
if __name__=="__main__":
    scenes={Path(k).parent.name:check(k) for k in audit['inputs'] if k.endswith('/samples.bin')}
    summary={k:sum(v[k] for v in scenes.values()) for k in next(iter(scenes.values()))}
    assert summary['pixels']==45157 and summary['balls']==38
    out=dict(summary=summary,scenes=scenes,step=STEP,side=N,
             per16=dict(cellDirectionCount=N*N*64*16,spanPairs=N*64*16,intervals=2*N*64*16,
                        packedSpanBytes=4*N*64*16,expandedBytes=16*N*N*16))
    print(json.dumps(out,indent=2))
    (here/'rows.json').write_text(json.dumps(out,indent=2,allow_nan=False)+'\n')
