from lib9 import *
test={}
for k,expr in dict(xyz='p.x,(p.y-.8f)*1000.f,p.z,2.f',dir='n,rough',plane='m-e,m+e,nv,v.y',flags='float(shadowPossible),float(diagnosticGlobalQuality),float(front),length(eye-p)').items():
    test[k]=y8[:y8.index('float3 E,S;')]+'''
float m=n.y*(3.f-p.y)-dot(n.xz,p.xz), e=dot(abs(n.xz),float2(2.54f,1.27f));
return float4('''+expr+''');}'''
poses=['low','fp','base','turn']
validate(host9(test,poses),list(test))
out={}
for pose in poses:
    x,h,z,c=readImage(pose,'xyz')
    nx,ny,nz,r=readImage(pose,'dir')
    lo,hi,nv,vy=readImage(pose,'plane')
    near,lit,front,dist=readImage(pose,'flags')
    full=c==2
    old=(abs(h)<=.02)&(abs(x)<=1.27)&(abs(z)<=.635)&(lo>.0001)
    samples=np.stack([x,h,z,nx,ny,nz,r,lo,hi,nv,vy,near,lit,front,dist],axis=2)[full][::41]
    np.save(ev/(pose+'-geom.npy'),samples)
    row=out[pose]={}
    for k,t in dict(all=full,old=old,new=(~old)&(lo>.0001),litPartial=(lo<=.0001)&(hi>0),back=hi<=0).items():
        t=full&t
        info=row[k]=dict(count=int(t.sum()),shadow=int((t&(lit>0)).sum()),near=int((t&(near>0)).sum()))
        if t.any():
            info.update({n:np.percentile(v[t],[0,5,50,95,100]).round(5).tolist() for n,v in dict(x=x,h=h,z=z,ny=ny,rough=r,vy=vy,nv=nv,dist=dist).items()})
    (ev/'geometry.json').write_text(json.dumps(out,indent=1))
