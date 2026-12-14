"""Offline, one proposal: remove exact zero terms from the existing satin specular loop."""
import sys,subprocess,json,re,hashlib,textwrap
from pathlib import Path
import numpy as np
if not __debug__:raise RuntimeError('assertions required')
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'radiance'))
from sources import sealed,once,digest
read=lambda p:json.loads(p.read_bytes())
mat=here.parent/'material19'
scene=Path('CuePhys/Core/Scene')
job='5602e55c7d1843aeafb6f877ff14be9b'
other='57674fc4b0364531a0e3b23a80861dac'
def candidate():
    rows=json.loads(sealed('Lamps/third-inventory.json',job))['materials']
    rows=[r for r in rows if r['cue'] and r['name']!='copp']
    assert sorted(r['name'] for r in rows)==['PiTou','White_Wood','black_2']
    base=rows[0]['originalText']
    h=digest(base.encode())
    assert h=='7be9ca7047010e3df2d9b7b51595594de9e255861bf3daa0e9264e0088aee438'
    assert all(r['source']==h==digest(r['originalText'].encode()) for r in rows)
    for view in ['first','third']:
        original=json.loads(sealed('Lamps/'+view+'-inventory.json',other))['materials']
        assert sorted(r['name'] for r in original if r['cue'] and r['source']==h)==['PiTou','White_Wood','black_2']
    src=(scene/'MobileReferenceLighting.swift').read_text()
    body=textwrap.dedent(src.split('private static let satinShader = analyticPanelDiffuse + "\\n" + rig.shader("""\n')[1].split('    """)')[0])
    assert base.endswith(body.strip().replace('{{PANEL_COUNT}}','2').replace('{{RADIANCE}}','12.96944123374527'))
    anchor='float nl=max(0.001,dot(n,l));'
    # Only skip the specular tail. Keep old arithmetic on all contributing samples.
    b=once(base,anchor,'''float raw24=dot(n,l);
        if(raw24 < -0.00001 && l.y > 0.1 && v.y >= 0.0) continue;
        float nl=max(0.001,raw24);''')
    b=once(b,'*max(0.0,dot(n,l))*','*max(0.0,raw24)*')
    assert b.split('#pragma body')[0]==base.split('#pragma body')[0]
    assert b.split('_surface.diffuse.rgb=')[-1]==base.split('_surface.diffuse.rgb=')[-1]
    (here/'satin24.surface').write_text(b)
    return {'original':h,'trial':digest(b.encode()),'production':digest(src.encode())}

def geometry():
    path=Path('CuePhys/Resources/ModelTrial20261010_TaiQiuZhuo.usdz')
    assert digest(path.read_bytes())=='73e43df002f07637656b767fdc105033d10f0d764f6d91aa7a5276cf1c885fb6'
    src=subprocess.check_output(['usdcat',str(path)],text=True)
    assert 'upAxis = "Z"' in src[:260]
    mesh=src.split('def Xform "QiuGan"')[1].split('\n    }')[0]
    assert 'xformOp:' not in mesh and 'subdivisionScheme = "none"' in mesh
    def values(key,s=mesh,dtype=float):
        a=s.split('[] '+key+' = [')[1].split(']')[0].replace('(','').replace(')','')
        return np.fromstring(a,sep=',',dtype=dtype)
    # QiuGan has no local transforms. Z-up to Y-up at the imported scene root.
    def yUp(key):
        v=values(key).reshape(-1,3)
        return v[:,[0,2,1]]*[1,1,-1]
    points=yUp('points')
    normals=yUp('normals')
    idx=values('faceVertexIndices',dtype=int)
    n=values('faceVertexCounts',dtype=int)
    assert n.sum()==len(idx)==len(normals) and min(n)>=3
    ids=np.full(len(n),-1)
    for i,name in enumerate(['White_Wood','black_2','PiTou','copp']):
        ids[values('indices',mesh.split('def GeomSubset "'+name+'"')[1],int)]=i
    assert min(ids)>=0
    f=np.repeat(np.arange(len(n)),n-2)
    a=(n.cumsum()-n)[f]
    b=a+1+np.arange(len(f))-(n-2).cumsum()[f]+n[f]-2
    tri=np.stack([a,b,b+1],1)
    return points[idx[tri]],normals[tri],ids[f]

def matrix(b):return np.asarray(b,'<u4').view('<f4').reshape(4,4).T.astype(float)
def unit(v):return v/np.linalg.norm(v,axis=-1,keepdims=True)

def visible(mesh,event,fov):
    points,normals,ids=mesh
    eye=matrix(event['p']);shaft=matrix(event['poses'][17])
    assert not event['hidden'] and len(event['poses'])==18
    rot=shaft[:3,:3]; assert np.allclose(rot.T@rot,np.eye(3)*np.linalg.det(rot)**(2/3),atol=1e-5)
    world=points@rot.T+shaft[:3,3];nor=normals@rot.T
    camera=(world-eye[:3,3])@eye[:3,:3]
    depth=-camera[:,:,2]
    scale=1180/np.tan(np.deg2rad(fov/2))
    screen=camera[:,:,:2]/depth[:,:,None]*[scale,-scale]+[820,1180]
    # Reject whole triangles behind the near plane only if also outside a side plane.
    planes=np.stack([camera[:,:,0]*scale+820*depth,820*depth-camera[:,:,0]*scale,
                     camera[:,:,1]*scale+1180*depth,1180*depth-camera[:,:,1]*scale,depth-.01],2)
    keep=(planes.max(1)>=0).all(1)
    assert depth[keep].min()>.01
    lo=np.maximum(0,np.ceil(screen.min(1)-.5)).astype(int)
    hi=np.minimum([1640,2360],np.floor(screen.max(1)-.5)).astype(int)
    keep &= (hi>=lo).all(1)
    samples=[]
    # Triangle fan, centre samples, perspective correct smooth normals, local depth test only.
    for i in np.where(keep)[0]:
        x,y=lo[i];r,t=hi[i]
        yy,xx=np.mgrid[y:t+1,x:r+1]
        a,u,v=screen[i];u=u-a;v=v-a
        den=u[0]*v[1]-u[1]*v[0]
        if abs(den)<1e-10:continue
        X=xx+.5-a[0];Y=yy+.5-a[1]
        p=(X*v[1]-Y*v[0])/den;q=(Y*u[0]-X*u[1])/den
        ok=(p>=0)&(q>=0)&(p+q<=1)
        if not ok.any():continue
        weights=np.stack([(1-p-q)[ok],p[ok],q[ok]],1)/depth[i]
        z=1/weights.sum(1)
        weights*=z[:,None]
        samples.append(np.column_stack([yy[ok]*1640+xx[ok],z,weights@world[i],weights@nor[i],np.full(len(z),ids[i])]))
    a=np.concatenate(samples)
    a=a[np.lexsort((a[:,1],a[:,0]))]
    a=a[np.r_[True,np.diff(a[:,0])!=0]]
    total=len(a);a=a[a[:,8]!=3]
    P,N=a[:,2:5],unit(a[:,5:8]);V=unit(eye[:3,3]-P)
    return a[:,0].astype(int),P,N,V,total,np.bincount(a[:,8].astype(int),minlength=3).tolist()

def frames(tag):
    low=tag=='low'
    path=Path('output/performance-daily-wave'+('71-20261214/device/B1' if low else '66-20261214/device/shot'))
    sha=read(Path('tasks/performance-audit-20261209/implementation/w71/result.json'))['runs']['B1']['sources'] if low else {
        'block.json':'52ce36245788dd80284e5e0cd06d247cd0b85cac3b8fb7b7399f6196fb3110e3',
        'state.json':'7956f4a835972a9a35be54dd86c1003430606b5fe84aeb4d0b3715cd55c40a85'}
    for k in ('state.json','block.json'):assert digest((path/k).read_bytes())==sha[k]
    b,s=read(path/'block.json'),read(path/'state.json')
    assert s['children']==['cueStickModel'] and s['size']==[1640,2360]
    w,d,g=[sorted([e for e in b['events'] if e['event']==k],key=lambda x:x['start']) for k in ('will','did','get')]
    times={e['id']:e['time'] for e in b['events'] if e['event']=='shown'}
    assert len(w)==len(d)==len(g)==len(times)
    if low:
        since=s['steps'][0]['arrival']+.3
        ok=[i for i,x in enumerate(w) if since<=x['start']<times[g[i]['id']]<s['lift']]
        idx=[ok[0],ok[len(ok)//2],ok[-1]]
    else:idx=[2,29,42]
    for i in idx:
        assert w[i]['p']==d[i]['p'] and w[i]['thread']==d[i]['thread']==g[i]['thread']
        assert w[i]['start']<=g[i]['start']<w[i+1]['start'] and times[g[i]['id']]>0
        yield i,w[i],s['cameraFOV']

def lamps():
    # Same panel, ix, iz order as the locked 16 sample shader.
    return np.array([[2.54*((ix+.5)/2-1),3,.635*(side+iz-.5)]
        for side in [-1,1] for ix in range(4) for iz in range(2)],dtype=np.float32)

def compare(p,n,v):
    # Binary32 check only. No sampling, uniforms, shader compiler or device approximation.
    dot=lambda a,b:(a*b).sum(1)
    rgb=np.array([1,.985,.96],dtype='f')*(np.float32(12.96944123374527)/np.float32(3.14159265))
    nv=np.maximum(.001,dot(n,v))
    counts=[]
    for rough in [.48,.85]:
        a2=np.float32(rough)**np.float32(4.)
        a=np.zeros_like(p);b=a.copy();count=0
        for lp in lamps():
            d=lp-p;r2=dot(d,d);l=d/np.sqrt(r2[:,None])
            raw=dot(n,l)
            skip=(raw<-.00001)&(l[:,1]>.1)&(v[:,1]>=0)
            nl=np.maximum(.001,raw)
            h=unit(l+v);nh=np.maximum(0,dot(n,h));vh=np.maximum(0,dot(v,h))
            denom=nh*nh*(a2-1)+1
            D=a2/(np.float32(3.14159265)*denom*denom)
            G=2*nv/(nv+np.sqrt(a2+(1-a2)*nv*nv))*2*nl/(nl+np.sqrt(a2+(1-a2)*nl*nl))
            F=.04+.96*(1-vh)**5
            term=rgb*np.maximum(0,raw[:,None])*np.maximum(0,l[:,1:2])/r2[:,None]*np.float32(6.45159980621338/8)
            term=term*D[:,None]*G[:,None]*F[:,None]/(4*nv*nl)[:,None]
            assert term.dtype==np.float32 and np.isfinite(term).all() and np.all(term[skip]==0)
            a+=term;b[~skip]+=term[~skip];count+=int(skip.sum())
        assert np.array_equal(a.view('u4'),b.view('u4'))
        counts.append(count)
    return dict(pixelsPerRoughness=len(p),skippedPerRoughness=counts,bitMismatch=0)

def measure(mesh,i,e,f):
    keys,p,n,v,total,c=visible(mesh,e,f)
    ix=np.arange(0,len(p),31)
    check=compare(*(a[ix].astype('f') for a in (p,n,v)))
    # Margin for orientation and shading perturbations. A unit N moved by theta
    # can only flip a front direction when N.L <= sin(theta).
    z=np.stack([(n*unit(lp-p)).sum(1) for lp in lamps()],1)
    assert v[:,1].min()>0 and max(np.linalg.norm(lp-p,axis=1).max() for lp in lamps())*.1<3-p[:,1].max()
    mask=z<-.00001
    # Upper bound on joint omission for hypothetical spatial groups of active samples only.
    grid={}
    for w,h in ((2,2),(8,4)):
        tile=keys//1640//h*((1640+w-1)//w)+(keys%1640)//w
        _,back,hits=np.unique(tile,return_inverse=True,return_counts=True)
        omit=np.ones((len(hits),16),dtype=bool)
        np.logical_and.at(omit,back,mask)
        grid[str(w)+'x'+str(h)]=float((hits*omit.sum(1)).sum()/mask.size)
    # Treat every normal facing away from the eye as arbitrary for a sensitivity check.
    back=(n*v).sum(1)<=0
    def generous(theta):
        return float(((z<=np.sin(np.deg2rad(theta)))|back[:,None]).mean())
    return dict(will=i,verticalFOV=f,allCue=total,satin=len(p),byMaterial=c,
        samplePairs=mask.size,skips=int(mask.sum()),skipShare=float(mask.mean()),
        oneWholePanel=int(mask.reshape(-1,2,8).all(2).sum()),grid=grid,
        upperOneDegree=generous(1),upperFiveDegrees=generous(5),
        binary32=check)

def main():
    result=dict(shader=candidate())
    inputs=json.loads(sealed('before.json',other))
    for name in ('MobileReferenceLighting','TableModelLoader','CueStick'):
        path=scene/(name+'.swift')
        assert digest(path.read_bytes())==inputs[str(path)]['sha256']
    import zipfile
    from PIL import Image
    model=Path('CuePhys/Resources/ModelTrial20261010_TaiQiuZhuo.usdz')
    assert digest(model.read_bytes())==inputs[str(model)]['sha256']
    with zipfile.ZipFile(model) as z:
        for name in ['White_Wood','PiTou']:
            im=Image.open(z.open('textures/'+name+'_normal.png'))
            assert im.size==(1,1) and im.getpixel((0,0))[:3]==(128,128,255)
    result['model']=inputs[str(model)]['sha256']
    mesh=geometry()
    r=read(mat/'other.json')
    assert r['job']==other
    for t,k in [('low','first'),('stroke','third')]:
        a=r[k]['timings']['U']
        records=[measure(mesh,*v) for v in frames(t)]
        assert len(records)==3
        result[t]=dict(poses=records,priorU={x:a[x] for x in ['savedMs','gain','other','late','win']},
            requiredFractionOfPriorUAt5Pct=.05/a['gain'],
            maxSkippedFraction=max(row['skipShare'] for row in records),
            maxFiveDegreeEnvelope=max(row['upperFiveDegrees'] for row in records))
    (here/'result.json').write_text(json.dumps(result,indent=2,allow_nan=False)+'\n')
    for t in ['low','stroke']:
        print(t)
        for a in result[t]['poses']:
            print(a['will'],a['satin'],a['skips'],a['skipShare'],a['grid'],a['upperOneDegree'],a['upperFiveDegrees'],a['binary32'])
if __name__=='__main__':main()
