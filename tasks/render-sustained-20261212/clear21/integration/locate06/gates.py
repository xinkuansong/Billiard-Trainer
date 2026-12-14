"""CPU re-projection of the 33 native W73 differences. No renderer, masking or app changes."""
import re,sys,json,hashlib,subprocess,zipfile,struct
from pathlib import Path
import numpy as np
from PIL import Image
if not __debug__:raise RuntimeError('assertions required')
here=Path(__file__).resolve().parent
group=here.parents[2]
sys.path.insert(0,str(group/'radiance'))
from sources import sealed,digest
root=Path('output/performance-daily-wave73-20261214/device')
research=Path('tasks/performance-control/research')
read=lambda f:json.loads(f.read_bytes())
sha=lambda f:digest(f.read_bytes())
bits=lambda b:np.array(b,'<u4').view('f').astype(float)
matrix=lambda b:bits(b).reshape(4,4).T
norm=lambda a:np.linalg.norm(a,axis=-1)
unit=lambda a:a/norm(a)[...,None]
r=.028575
q=np.sqrt(6.45159980621338/(32*np.pi))
def programs():
    src=json.loads(sealed('ResponseProbe.bin','1efc32fbb17f49d9aac2a8a581c5ab4b'))['shaders']
    assert 'diagnosticGlobalQuality' in src['N'] and 'bool clear21=!diagnosticGlobalQuality' in src['B']
    assert src['B'].count('float4 contactBall')==src['N'].count('float4 contactBall')
    for i in ['N','B']:
        assert src[i].split('bool shadowPossible=false;')[1].startswith(src['B'].split('bool shadowPossible=false;')[1].split('float vn21=dot(n,v);')[0])
    return {t:digest(src['B' if t=='B' else 'N'].encode()) for t in ['N','same','B','restore']}

def bed():
    path=Path('CuePhys/Resources/ModelTrial20261010_TaiQiuZhuo.usdz')
    original=json.loads(sealed('before.json','c7014b0e9e2f49628e9e3fd623bd685e'))
    assert sha(path)==original[str(path)]['sha256']
    src=subprocess.check_output(['usdcat',str(path)],text=True)
    mesh=src.split('def Xform "TaiQiuZhuo"')[1].split('\n    }')[0]
    assert 'upAxis = "Z"' in src[:200] and 'xformOp:scale = (1.0000012, 1, 1)' in mesh
    def vals(key,dtype=int,s=mesh):
        raw=s.split('[] '+key+' = [')[1].split(']')[0].replace('(','').replace(')','')
        return np.fromstring(raw,sep=',',dtype=dtype)
    counts=vals('faceVertexCounts')
    points=vals('points',float).reshape(-1,3)[:,[0,2,1]]*[1.0000012,1,-1]
    faces=vals('indices',int,mesh.split('def GeomSubset "TaiNi"')[1])
    starts=counts.cumsum()-counts
    F=np.repeat(faces,counts[faces]-2)
    n=counts[faces]-2
    i=starts[F];j=i+1+np.arange(len(i))-np.repeat(n.cumsum()-n,n)
    ix=np.stack([i,j,j+1],1)
    verts=points[vals('faceVertexIndices')[ix]]
    ns=vals('normals',float).reshape(-1,3)[ix][:,:,[0,2,1]]*[1,1,-1]
    geom=read(group/'partition/aligned.json')['first']['geometry']
    assert '0.7947277' in geom and '0.79999' in geom and '0.005279236' in geom
    textures={}
    with zipfile.ZipFile(path) as z:
        for k in ['normal','roughness']:
            name='textures/TaiNi_'+k+'.png'
            f=z.getinfo(name)
            with path.open('rb') as stream:
                stream.seek(f.header_offset+26)
                offset=f.header_offset+30+sum(struct.unpack('<HH',stream.read(4)))
            rgb=np.asarray(Image.open(z.open(name))).astype('f')/255
            item=dict(offset=offset,size=f.file_size,min=float(rgb.min()),max=float(rgb.max()))
            if k=='normal':
                decoded=rgb*2-1
                item['angleMaxRaw']=float(np.degrees(np.arctan2(norm(decoded[:,:,:2]),decoded[:,:,2])).max())
            textures[k]=item
    return verts,ns,F,digest(geom.encode()),textures

def triangles(f,mesh):
    pts,ns,faces,gh,tex=mesh
    assert f['geometry']==gh
    for i,k in enumerate(['normal','roughness'],1):
        assert ('offset=%s&size=%s'%(tex[k]['offset'],tex[k]['size'])) in f['properties'][i][1]
    t=matrix(f['table'])
    w=pts@t[:3,:3].T+t[:3,3]
    mask=(w[:,:,1]>=.7947277)&(w[:,:,1]<.79999)
    w[mask]+=np.array([0,.005279236,-3.9857123e-10])@t[:3,:3].T
    return w,ns,faces

def hit(tris,eye,ray):
    p,n,face=tris
    a=p[:,0];u=p[:,1]-a;v=p[:,2]-a
    cross=np.cross(ray,v);det=(u*cross).sum(1)
    inv=np.divide(1,det,out=np.zeros_like(det),where=abs(det)>1e-12)
    t=eye-a
    b=(cross*t).sum(1)*inv
    c=np.cross(t,u)
    d=(c*ray).sum(1)*inv
    z=(c*v).sum(1)*inv
    z[(b<0)|(d<0)|(b+d>1)|(z<=0)]=np.inf
    k=z.argmin()
    assert np.isfinite(z[k])
    return eye+ray*z[k],unit(np.array([1-b[k]-d[k],b[k],d[k]])@n[k]),int(face[k])

def evaluate(p,balls):
    # First stage horizontal radius. Second stage cone tested for ALL active slots
    # as well, so an extra below-bed candidate cannot go unnoticed.
    top=balls[:,2]+r
    bound=r+top/np.maximum(.01,2.2-top)*(norm(balls[:,:2])+3.0931346330254206)
    dist=norm(balls[:,:2]-p[[0,2]])-bound
    near=bool(np.any(dist<=0))
    b=balls[:,[0,2,1]].copy();b[:,1]+=.8
    h=3-p[1];off=b-p
    assert h>q and np.all(top<2.2) and np.all(balls[:,2]>=np.float32(r))
    assert (abs(balls[:,:2])<=[2.54,1.27]).all() and 0<p[1]<=.9 and abs(p[0])<2.54 and abs(p[2])<1.27
    mask=dist<=0
    if p[1]<np.float32(.8):
        radius=.028576001524925232
        q0=.2533283829689026
        gap=3-b[:,1]-radius-q0
        mask|=norm(balls[:,:2]-p[[0,2]])<=radius+(off[:,1]+radius)/gap*(norm(balls[:,:2])+2.484830617904663+q0+radius)
    gaps=[]
    for side in [-1,1]:
        x0=-2.54*.875-p[0];x1=2.54*.875-p[0]
        z0=.635*(side-.75)-p[2];z1=.635*(side+.75)-p[2]
        normals=unit(np.array([[-h,x0,0],[h,-x1,0],[0,z0,-h],[0,-z1,h]]))
        margin=r+1e-6+q*np.clip((off[:,1]+r+1e-6)/(h-q),0,1)+64*2**-23*np.maximum(norm(b),max(1,norm(p),norm(np.array([0,3,.635]))))
        gaps.append((off@normals.T).max(1)-margin)
    gap=np.min(gaps,axis=0)
    active=near and bool(np.any((gap<=0)&mask))
    return ('fallback' if active else '64' if near else '8'),float(dist.min()),float(gap.min())

def shadow(p,balls,nx):
    nz=nx//2
    L=np.array([[2.54*(2*(i+.5)/nx-1),3,.635*(side+2*(j+.5)/nz-1)] for side in [-1,1] for i in range(nx) for j in range(nz)])
    d=L-p
    b=balls[:,[0,2,1]].copy();b[:,1]+=.8
    offset=b-p
    t=offset@unit(d).T
    perp=np.sqrt(np.maximum(0,norm(offset)[:,None]**2-t*t))
    rho=np.sqrt(6.45159980621338/(nx*nz*np.pi))
    margin=perp-r-np.maximum(1e-6,rho*t/norm(d))
    valid=(t>0)&(t<norm(d))
    return float(margin[valid].min()) if valid.any() else None

def witnesses(p,balls,names):
    hits=[]
    for k,b in zip(names,balls):
        center=b[[0,2,1]].copy()
        center[1]+=.8
        for panel in [-1,1]:
            for i in range(8):
                for j in range(4):
                    d=np.array([2.54*(2*(i+.5)/8-1),3,.635*(panel+2*(j+.5)/4-1)])-p
                    t=(center-p)@unit(d)
                    if not 0<t<norm(d):continue
                    rho=max(1e-6,q*t/norm(d))
                    radius=norm(center-p-t*unit(d))
                    u=np.clip((radius-r+rho)/(2*rho),0,1)
                    if u<1:hits.append(dict(ball=k,panel=int(panel>0),ix=i,iz=j,
                        radialMM=1000*radius,diskMM=1000*rho,visibility=u*u*(3-2*u)))
    return hits

def alignment(cam,focal,center,im):
    # Project the tangent circle and inspect the original PNG along radial spokes.
    c=cam[:3,:3].T@(center-cam[:3,3]);l=norm(c)
    u=unit(np.cross(c,[0,1,0]));v=unit(np.cross(u,c))
    theta=np.arange(128)*np.pi/64
    edge=c*(1-r*r/l**2)+r*np.sqrt(1-r*r/l**2)*(np.outer(np.cos(theta),u)+np.outer(np.sin(theta),v))
    def pixel(z):return z[...,:2]*[focal,-focal]/-z[...,2,None]+[820,1180]
    pts=pixel(edge);direction=unit(pts-pixel(c))
    offsets=np.arange(-5,5.05,.25)
    coords=pts[:,None,:]+direction[:,None,:]*offsets[None,:,None]-.5
    x,y=np.floor(coords).astype(int).transpose(2,0,1)
    assert x.min()>=0 and x.max()<1639 and y.min()>=0 and y.max()<2359
    dx,dy=(coords-np.floor(coords)).transpose(2,0,1)
    values=sum(im[y+j,x+i,:3]*((dx if i else 1-dx)*(dy if j else 1-dy))[:,:,None] for i in range(2)for j in range(2))
    grad=norm(values[:,4:]-values[:,:-4])
    err=offsets[2:-2][grad.argmax(1)]
    return dict(spokes=len(err),predictedCenter=pixel(c).tolist(),maxAbs=float(abs(err).max()),
        median=float(np.median(err)),absP95=float(np.percentile(abs(err),95)),within1px=int((abs(err)<=1).sum()))

def scene(mode,ref,hashes,mesh):
    base=root/mode;folder=base/'images'
    assert sha(base/'state.json')==ref['stateSHA'] and sha(folder/'records.json')==ref['recordSHA']
    assert sha(folder/'frozen.json')==ref['frozenSHA']
    state=read(base/'state.json');f=read(folder/'frozen.json')
    assert state['status']=='quality captured' and state['msaa'] and not state['closeup']
    assert state['size']==f['size']==[1640,2360] and abs(state['surfY']-.8)<1e-6
    assert len(f['keys'])==16 and len(f['lights'])==2 and len(f['poses'])==18
    assert all(abs(l['intensity']-28159.363705094336)<.001 and not l['hidden'] for l in f['lights'])
    assert np.allclose(sorted(matrix(l['p'])[2,3] for l in f['lights']),[-.635,.635])
    images={}
    log=read(folder/'records.json')
    assert [row['tag'] for row in log]==list(hashes)
    for row in log:
        tag=row['tag']
        assert row['surface']==hashes[tag] and row['state']==ref['frozenSHA'] and row['pid']==state['pid']
        assert row['receipt']==ref['frames'][tag]['id'] and ref['frames'][tag]['shown']>row['start']
        assert sha(folder/(tag+'.png'))==row['png']==ref['frames'][tag]['sha']
        shown,=[e for e in row['events'] if e['event']=='shown' and e['id']==row['receipt']]
        assert shown['time']==ref['frames'][tag]['shown']
        a=np.asarray(Image.open(folder/(tag+'.png')))
        assert a.shape==(2360,1640,4)
        images[tag]=a
    A,B=images['N'],images['B']
    assert np.array_equal(A,images['same']) and np.array_equal(A,images['restore'])
    y,x=np.where((A!=B).any(2))
    assert [[int(i),int(j),A[j,i].tolist(),B[j,i].tolist()] for i,j in zip(x,y)]==ref['diff']['B']['points']
    cam=matrix(f['eye']);eye=cam[:3,3]
    focal=1180/np.tan(np.deg2rad(f['fov']/2))
    assert abs(float(re.search('m22: ([0-9.]+)',f['projection'])[1])-focal/1180)<1e-5
    slots=bits(f['slots']).reshape(16,4)
    balls=slots[slots[:,3]>0]
    assert np.allclose(balls[:,2:],[r,.85],rtol=0,atol=5e-6)
    pos={k:matrix(b)[:3,3] for k,b,h in zip(f['keys'],f['poses'],f['hidden']) if not h}
    assert sorted(pos)==f['visible']
    names=[]
    for ball in balls:
        name,=[k for k,v in pos.items() if np.max(abs(v-ball[[0,2,1]]-[0,.8,0]))<5e-6]
        names.append(name)
    assert sorted(names)==sorted(pos) and (slots[:,3]>=0).all()
    tris=triangles(f,mesh)
    out=dict(eye=eye.tolist(),focalPx=focal,slotOrder=names,points=[])
    if mode=='third':out['ball5Alignment']=alignment(cam,focal,pos['_5'],A)
    for X,Y,left,right in ref['diff']['B']['points']:
        def ray(dx,dy):
            return cam[:3,:3]@np.array([X+.5+dx-820,1180-Y-.5-dy,-focal])
        p,n,face=hit(tris,eye,ray(0,0))
        v=unit(eye-p)
        branch,gap,cone=evaluate(p,balls)
        corners=np.array([[a,3,b] for a in [-2.54,2.54] for b in [-1.27,1.27]])-p
        assert n@v>=0 and (corners@n).min()>.05
        tilt=min(np.degrees(np.arcsin(np.clip(n@v,-1,1))),
            np.degrees(np.arcsin(np.clip(unit(corners)@n,-1,1))-np.arcsin(.05/norm(corners))).min())
        variants=[];errs=[];faces=[]
        for dx in [-1,0,1]:
            for dy in [-1,0,1]:
                a,_,g=hit(tris,eye,ray(dx,dy))
                faces.append(g);variants.append(evaluate(a,balls)[0]);errs.append(norm(a-p))
        grid=A[Y-2:Y+3,X-2:X+3].astype('i2')
        small=np.array([(grid[:,:,1]-grid[:,:,0]).min(),(grid[:,:,1]-grid[:,:,2]).min()])
        direct=shadow(p,balls,8)
        out['points'].append(dict(x=X,y=Y,delta=(np.array(right)-left).tolist(),world=p.tolist(),
            normal=n.tolist(),meshFace=face,surface='bed' if abs(p[1]-.8)<1e-4 else 'raised',
            firstMarginMM=gap*1000,coneAllMinMM=cone*1000,branchIfMaterialEligible=branch,
            projected3x3=sorted(set(variants)),positionSpanMM=1000*max(errs),tiltSafeDegrees=tilt,
            margin64MM=None if direct is None else 1000*direct,
            blocker=witnesses(p,balls,names) if direct is not None and direct<0 else [],
            greenMargin5x5=small.tolist()))
    return out
if __name__=='__main__':
    from collections import Counter
    checks=read(research/'same.json');mesh=bed();h=programs()
    data=dict(programs=h,textures=mesh[-1])
    for k in ('low','third','sparse'):
        z=scene(k,checks[k],h,mesh); data[k]=z
        print(k,Counter(v['branchIfMaterialEligible'] for v in z['points']),
            'tilt',min(v['tiltSafeDegrees'] for v in z['points']),
            'unstable',[(v['x'],v['y'],v['projected3x3']) for v in z['points'] if len(v['projected3x3'])>1],
            'green',min(min(v['greenMargin5x5']) for v in z['points']))
    print(data['third']['ball5Alignment'],data['third']['points'][2])
    (here/'points.json').write_text(json.dumps(data,indent=2,allow_nan=False)+'\n')
