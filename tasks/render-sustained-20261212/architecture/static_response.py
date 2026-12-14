"""CPU-only far-lobe sensitivity from archived fragment inputs. No GPU, build or device."""
from pathlib import Path
import hashlib, math, json, struct
manifest=Path("output/local-test-runs/6afd9da8d4d94a03ab24c542c8b11de0/evidence/manifest.json")
programs=Path("output/local-test-runs/ebffee573e61491fa5bcc3a20ba81b78/evidence")
def sha(b):return hashlib.sha256(b).hexdigest()
def unit(x,y,z):
    r=math.sqrt(x*x+y*y+z*z)
    return x/r,y/r,z/r
meta=json.loads(manifest.read_bytes())
summary={'manifest':sha(manifest.read_bytes()),'programs':{}, 'stride':31, 'statistics':[]}
for tag,key in [('W30','W29'),('B3','B3')]:
    src=(programs/(tag+'-base.surface')).read_bytes()
    assert sha(src)==meta['sources'][key][1]
    assert all(k in src for k in [b'12.96944123374527',b'3.0931346330254206',b'0.012+0.988*pow',b'shadowPossible?8:2'])
    summary['programs'][tag]=sha(src)
PI=3.14159265
def response(p,v):
    rows=[]
    for zc in (-.6349999904632568,.6349999904632568):
        for x in (-1.2699999809265137,1.2699999809265137):
            for dz in (-.3174999952316284,.3174999952316284):
                d=(x-p[0],3-p[1],zc+dz-p[2])
                a,b,c=unit(*d)
                j,k,m=unit(a+v[0],b+v[1],c+v[2])
                F=.012+.988*(1-max(0,v[0]*j+v[1]*k+v[2]*m))**5
                rows.append((a,b,c,j,k,m,F*(12.96944123374527/PI)*b/sum(i*i for i in d)*6.45159980621338/4))
    def f(nx,ny,nz,r):
        nv=max(.001,nx*v[0]+ny*v[1]+nz*v[2])
        a2=max(.01,r*r)**2
        g=2*nv/(nv+math.sqrt(a2+(1-a2)*nv*nv))
        s=0
        for a,b,c,j,k,m,w in rows:
            nl0=nx*a+ny*b+nz*c
            nl=max(.001,nl0)
            nh=max(0,nx*j+ny*k+nz*m)
            D=a2/(PI*(nh*nh*(a2-1)+1)**2)
            G=g*2*nl/(nl+math.sqrt(a2+(1-a2)*nl*nl))
            s+=w*max(0,nl0)*D*G/(4*nv*nl)
        return .35*s
    return f
def stats(vals):
    a=sorted(vals)
    return dict(mean=sum(a)/len(a),p99=a[math.ceil(len(a)*.99)-1],max=a[-1])
from functools import lru_cache
@lru_cache(None)
def cell(i,j,k,l):
    phi=k*math.tau/32
    t=l*math.pi/32
    f=response(((i/16-1)*1.27,.8,(j/8-1)*.635),(math.sin(t)*math.cos(phi),math.cos(t),math.sin(t)*math.sin(phi)))
    h=.0001;y=math.sqrt(1-h*h)
    q=(f(0,1,0,.8),(f(h,y,0,.8)-f(-h,y,0,.8))/(2*h),(f(0,y,h,.8)-f(0,y,-h,.8))/(2*h),(f(0,1,0,.8+h)-f(0,1,0,.8-h))/(2*h))
    return struct.unpack('<4e',struct.pack('<4e',*q))
def bracket(value,size,wrap=False):
    base=math.floor(value);a=value-base
    return [(base%size if wrap else min(size,base),1-a),((base+1)%size if wrap else min(size,base+1),a)]
def interp(p,n,v,r):
    out=0.
    for i,wi in bracket((p[0]/1.27+1)*16,32):
        for j,wj in bracket((p[2]/.635+1)*8,16):
            for k,wk in bracket(math.atan2(v[2],v[0])*32/math.tau,32,True):
                for l,wl in bracket(math.acos(v[1])*32/math.pi,16):
                    a,b,c,d=cell(i,j,k,l)
                    out+=(a+b*n[0]+c*n[2]+d*(r-.8))*wi*wj*wk*wl
    return out
for item in meta['cases'][:5]:
    path=Path(item['path']); src=path.read_bytes()
    assert sha(src)==item['sha'] and len(src)==48*item['count']
    balls=path.with_name('balls.bin').read_bytes()
    zones=[]
    for x,z,h,w in struct.iter_unpack('<4f',balls):
        if w>0:
            t=h+.028575
            assert t<2.2
            zones.append((x,z,(.028575+t/max(.01,2.2-t)*(math.hypot(x,z)+3.0931346330254206))**2))
    table=[];ref=[];flat=[];linear=[];far=bed=0
    for i,x in enumerate(struct.iter_unpack('<12f',src)):
        p=x[:3];n=unit(*x[4:7]);v=unit(*x[8:11]);r=x[11]
        if abs(p[1]-.8)>.0005 or abs(p[0])>1.27 or abs(p[2])>.635:continue
        bed+=1
        if any((p[0]-cx)**2+(p[2]-cz)**2<=b2 for cx,cz,b2 in zones):continue
        far+=1
        if i%summary['stride']:continue
        f=response(p,v)
        truth=f(*n,r); anchor=f(0,1,0,.8)
        h=.0001;y=math.sqrt(1-h*h)
        delta=(n[0]*(f(h,y,0,.8)-f(-h,y,0,.8))+n[2]*(f(0,y,h,.8)-f(0,y,-h,.8))+(r-.8)*(f(0,1,0,.8+h)-f(0,1,0,.8-h)))/(2*h)
        assert v[1]>=0;table.append(abs(interp(p,n,v,r)-truth))
        ref.append(truth);flat.append(abs(anchor-truth));linear.append(abs(anchor+delta-truth))
    summary['statistics'].append(dict(scene=path.parent.name,sha=item['sha'],balls=sha(balls),total=item['count'],bed=bed,far=far,n=len(ref),linearRed=stats(ref),anchorError=stats(flat),firstOrderError=stats(linear),tableError=stats(table)))
print(json.dumps(summary,indent=2))
