"""Full archived far-domain audit against existing Metal reference outputs, no rendering."""
import hashlib, itertools, json
from pathlib import Path
import numpy as np

if not __debug__:
    raise RuntimeError("assertions required")
here = Path(__file__).resolve().parent
root = here.parents[2]
scale = json.loads((here/"scale_signal.json").read_bytes())
def load(path,dtype,width):
    f = root/path
    assert hashlib.sha256(f.read_bytes()).hexdigest()==scale["inputs"][path]
    return np.fromfile(f,dtype).reshape(-1,width).astype(np.float64)

def unit(v):
    return v/np.linalg.norm(v,axis=-1,keepdims=True)

# Same 4-dimensional grid as static_response.py. Vectorized construction.
def build():
    t = np.pi
    i,j,k,l = np.ogrid[:33,:17,:32,:17]
    x,z,phi,theta = (i/16-1)*1.27,(j/8-1)*.635,k*t/16,l*t/32
    vx,vy,vz = np.sin(theta)*np.cos(phi),np.cos(theta),np.sin(theta)*np.sin(phi)
    total = np.zeros((33,17,32,17,4))
    step = 1e-4
    for center,lx,dz in itertools.product([-.6349999904632568,.6349999904632568],
             [-1.2699999809265137,1.2699999809265137],[-.3174999952316284,.3174999952316284]):
        a,c = lx-x,center+dz-z
        r2 = a*a+2.2**2+c*c
        a,b,c = a/np.sqrt(r2),2.2/np.sqrt(r2),c/np.sqrt(r2)
        norm = np.sqrt((a+vx)**2+(b+vy)**2+(c+vz)**2)
        hx,hy,hz = (a+vx)/norm,(b+vy)/norm,(c+vz)/norm
        fresnel = .012+.988*(1-np.maximum(0,hx*vx+hy*vy+hz*vz))**5
        weight = .35*fresnel*(12.96944123374527/3.14159265)*b/r2*6.45159980621338/4
        def evaluate(nx=0,nz=0,r=.8):
            ny = np.sqrt(1-nx*nx-nz*nz)
            nv = np.maximum(.001,nx*vx+ny*vy+nz*vz)
            nl = np.maximum(.001,nx*a+ny*b+nz*c)
            nh = np.maximum(0,nx*hx+ny*hy+nz*hz)
            a2 = r**4
            d = a2/(3.14159265*(nh*nh*(a2-1)+1)**2)
            return weight*d*nl/((nv+np.sqrt(a2+(1-a2)*nv*nv))*(nl+np.sqrt(a2+(1-a2)*nl*nl)))
        total[...,0] += evaluate()
        for idx,delta in enumerate([dict(nx=step),dict(nz=step),dict(r=.8+step)],1):
            minus = [dict(nx=-step),dict(nz=-step),dict(r=.8-step)][idx-1]
            total[...,idx] += (evaluate(**delta)-evaluate(**minus))/(2*step)
    return total.astype('<f2')

def predict(x):
    n,v = unit(x[:,4:7]),unit(x[:,8:11])
    assert np.all(v[:,1]>=0) and np.all(n[:,1]>0)
    coords = np.stack(((x[:,0]/1.27+1)*16,(x[:,2]/.635+1)*8,
                       np.arctan2(v[:,2],v[:,0])*16/np.pi,np.arccos(v[:,1])*32/np.pi),axis=1)
    base = np.floor(coords).astype(int)
    frac = coords-base
    coeff = np.zeros((len(x),4))
    for bits in itertools.product([0,1],repeat=4):
        a,b,c,d = (base+bits).T
        wt = np.where(bits,frac,1-frac).prod(axis=1)
        coeff += table[a.clip(0,32),b.clip(0,16),c%32,d.clip(0,16)]*wt[:,None]
    return coeff[:,0]+coeff[:,1]*n[:,0]+coeff[:,2]*n[:,2]+coeff[:,3]*(x[:,11]-.8)

table = build()
rows = []
for row in scale["scenes"]:
    name = row["scene"]
    x = load(f"output/render-lowdim-20261113/pixel-lowk-r3/{name}/samples.bin","<f4",12)
    y = load(f"output/render-activity-20261113/b3/benchmark-results/{name}/aa/reference-diagnostic.bin","<f4",16)
    bed = (np.abs(x[:,1]-.8)<=.0005)&(np.abs(x[:,0])<=1.27)&(np.abs(x[:,2])<=.635)
    keep = bed & (y[:,3]==0)
    assert np.all(y[keep,:3]==y[keep,4:7]) and np.min(y[keep,:3])>1e-6
    pass_normal = unit(x[keep,4:7])[:,1]>=.9
    pred = predict(x[keep])
    err = np.abs(pred[:,None]*np.array([1,.985,.96])-.35*y[keep,12:15]).max(axis=1)
    # Conditional bound for [0,1], training brightness and continuous sRGB, no HDR.
    proxy = 255*12.92*1.7*err
    rows.append(dict(scene=name,far=int(keep.sum()),samples=len(keep),normalPass=int(pass_normal.sum()),minimumU=float(y[keep,:3].min()),
                     negative=int((pred<0).sum()),peak=float(err.max()),p99=float(np.quantile(err,.99)),
                     proxyPeak=float(proxy.max()),proxyP99=float(np.quantile(proxy,.99)),overOne=int((proxy>1).sum())))
print(json.dumps(dict(tableBytes=table.nbytes,sha=hashlib.sha256(table.tobytes()).hexdigest(),rows=rows),indent=2))
