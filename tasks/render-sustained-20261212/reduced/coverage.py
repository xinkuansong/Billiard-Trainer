from support import *
names=['pos','mat','extra','mask']
poses=['low','height0.953','height1.1','base','high']
source=frozen('F.metal')
source=source[:source.index('float3 E,S;\nif(!diagnosticGlobalQuality')]
for k,r in zip(names,['p.x,p.y,p.z,2','n.y,rough,nv,v.y','abs(p.y-.8f)*1000.f,length(eye-p),float(diagnosticGlobalQuality),float(shadowPossible)','float(abs(p.y-.8f)<.00002f),float(abs(p.x)<=1.27f && abs(p.z)<=.635f),float(n.y>=.985f && abs(rough-.8f)<=.05f),float(v.y>=.05f && nv>.001f && length(eye-p)>=.5f)']):
    (ev/(k+'.metal')).write_text(source+'return float4('+r+');\n}')
validate(camera(host(names),poses),names)
out={}
for p in poses:
    x,y,z,alpha=readImage(p,'pos')
    n,r,nv,vy=readImage(p,'mat')
    diff,d,ball,near=readImage(p,'extra')
    plane,edges,metal,view=readImage(p,'mask')
    full=alpha==2
    test=dict(plane=plane==1,edges=edges==1,shadow=ball==0,material=metal==1,view=view==1)
    ok=full.copy();row={}
    for k,t in test.items():
        row[k]=[int((full&~t).sum()),int((ok&~t).sum())]
        ok &= t
    raw=full&(plane==1)&(edges==1)&(ball==0)
    for k,t in dict(tooClose=d<.5,grazing=vy<.05,clamp=nv<=.001,ny=n<.985,rough=abs(r-.8)>.05,near=near==1).items():
        row[k]=int((raw&t).sum())
    row['quantiles']={k:np.quantile(t[raw],[0,.05,.5,.95,1]).tolist() for k,t in dict(x=x,z=z,d=d,n=n,vy=vy,r=r).items()}
    out[p]=dict(full=int(full.sum()),eligible=int(ok.sum()),diagnostics=row)
    (ev/'coverage.json').write_text(json.dumps(out,indent=1))
