"""Count duplicates with a free oracle. Limit to partial transmission, same frame."""
from pathlib import Path
import sys,json,hashlib
base=Path(__file__).resolve().parent.parent
sys.path.insert(0,str(base/'share'))
from shadow import np,read,rows,audit,transmission
def count(p,b,mask):
    v=np.ones((len(p),64))
    for j,(x,z,h,w) in enumerate(b):
        ok=(mask&(1<<j))!=0
        if not ok.any():continue
        v[ok]*=transmission(p[ok],[x,.8+h,z],w)
    u=v.astype('<f4')
    def dup(key):
        return len(key)-len(np.unique(key,axis=0))
    out=dict(near=len(p),opaque=int((u==0).sum()))
    for d in (1,4,8,32,64):
        a=u.reshape(-1,d)
        a=a[((a>0)&(a<1)).any(1)]
        out[str(d)]=[len(a),dup(a)]
    i,k=np.where((u>0)&(u<1))
    bits=u[i,k].view('<u4').astype('u8')
    key=bits|(k.astype('u8')<<32)
    out['sameDir']=dup(key)
    for mm in [4,8,16]:
        q=np.floor((p[i][:,[0,2]]+[1.27,.635])*1000/mm).astype('u8')
        assert q.max()<2048
        out[str(mm)+'mm']=dup(key|(q[:,0]<<38)|(q[:,1]<<49))
    return out
old={}
for key in audit['inputs']:
    if not key.endswith('/samples.bin'):continue
    root=Path(key).parent
    a=rows(key,12);p,n=a[:,:3],a[:,4:7].copy()
    n/=np.linalg.norm(n,axis=1)[:,None]
    y=rows(next(f for f in audit['inputs'] if f.endswith(root.name+'/aa/reference-diagnostic.bin')),16)
    ok=(abs(p[:,1]-.8)<.00002)&(abs(p[:,0])<=1.27)&(abs(p[:,2])<=.635)&(n[:,1]>=.97)&(y[:,3]==1)
    old[root.name]=count(p[ok],rows(root/'balls.bin',4),y[ok,7].astype(int))
out={'old':old,'sum':{k:np.sum([v[k] for v in old.values()],axis=0).tolist() for k in next(iter(old.values()))}}
src=Path('output/local-test-runs/ebffee573e61491fa5bcc3a20ba81b78')
def load(k):
    data=(src/'evidence'/k).read_bytes()
    assert hashlib.sha256(data).hexdigest()==json.loads((src/'run.json').read_bytes())['evidence_sha256'][k]
    return np.frombuffer(data,'<f4').reshape(-1,4).astype(float)
c=load('camera.bin')
b=load('balls.bin')
b=b[b[:,3]>0]
assert len(b)==5
def mask(x,z,balls):
    m=np.zeros(x.shape,'u2')
    for j,(a,t,h,w) in enumerate(balls):
        top=h+.028575
        rad=.028575+top/(2.2-top)*(np.hypot(a,t)+3.0931346330254206)
        m|=(((x-a)**2+(z-t)**2)<=rad**2).astype('u2')<<j
    return m
u=(2*np.arange(.5,2360)/2360-1)/c[4,0]
v=(1-2*np.arange(.5,1640)[:,None]/1640)/c[5,1]
def d(j):return u*c[0,j]+v*c[1,j]-c[2,j]
f=(.8-c[3,1])/d(1)
x0,z0=(c[3,j]+d(j)*f for j in [0,2])
keys=[];out['yaw']=[]
for i in range(13):
    a=.025*i
    x=x0*np.cos(a)+z0*np.sin(a)
    z=z0*np.cos(a)-x0*np.sin(a)
    valid=(f>0)&(abs(x)<=1.27)&(abs(z)<=.635)
    x=x[valid];z=z[valid]
    m=mask(x,z,b)
    p=np.c_[x[m!=0],np.full((m!=0).sum(),.8),z[m!=0]]
    keys.append(p[:,[0,2]].astype('<f4').copy().view('<u8').ravel())
    out['yaw'].append([len(m),len(p)])
    if i==0:
        out['five']=count(p,b,m[m!=0])
        out['directions']=8*len(m)+56*len(p)
        out['fixed']=[]
        for j in range(13):
            moved=b.copy();moved[0,0]+=.018*j
            flags=mask(x,z,moved)
            stationary=(flags>>1)!=0
            out['fixed'].append([int(stationary.sum()),int((stationary&((flags&1)>0)).sum())])
out['repeatXZ']=sum(len(np.unique(k)) for k in keys)-len(np.unique(np.concatenate(keys)))
print(json.dumps(out,indent=2))
