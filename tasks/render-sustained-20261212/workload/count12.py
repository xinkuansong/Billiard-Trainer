"""Only a counter pass, no timings, fixed archived camera and ball streams."""
from base12 import *
def counters(s):
    s=once(s,'float3 E,S;', 'float3 E,S;int rays=0;int pairs=0;')
    s=once(s,'            uint index=ctz(remaining);','            pairs+=2;uint index=ctz(remaining);')
    s=once(s,'      float2 raw=n.x','      rays+=2;float2 raw=n.x')
    return s[:s.index('// v64ClothNap:')]+'''
    bool direct=!domain || diagnosticGlobalQuality;
    int baseCount=direct?(shadowPossible?64:8):0;
    int visits=diagnosticGlobalQuality?64*int(popcount(shadowMask)):0;
    float u=n.y*(3.f-p.y)-dot(n.xz,p.xz);
    bool wall=abs(p.x)>1.27f || abs(p.z)>.635f;
    int kind=domain?(diagnosticGlobalQuality?2:(shadowPossible?1:0)):(shadowPossible?3:
        (u+1.27f*abs(n.x)+.9525f*abs(n.z)<-.0002f?4:
        (u-1.27f*abs(n.x)+.9525f*abs(n.z)<-.0002f?5:6)));
    return float4(float(visits-pairs),float(baseCount-rays),float(kind+(wall?8:0)),2);
}'''
states={}
for tag in ('break','mixed','turn','late','straight'):
    y=json.loads((here11/(tag+'.json')).read_bytes())['balls']
    for i in [0,5,10,12,17,22]:
        low=tag in ('turn','late','straight') or (tag=='break')==(i<12)
        states[tag+str(i)]=low,i%12,y[i]
test={'I':counters(R)}
labels=snapshot(test,states)
out={}
for name in labels:
    a,b,c,alpha=readImage(name,'I')
    valid=alpha==2
    av=a[valid];bv=b[valid];cv=c[valid]
    assert av.min()>=0 and bv.min()>=0
    out[name]=dict(full=int(valid.sum()),slots=int(av.sum(dtype='d')),lights=int(bv.sum(dtype='d')),
        classes=np.bincount(cv.astype(int),minlength=16).tolist(),fractional=int((cv!=np.rint(cv)).sum()))
    (ev/'work.json').write_text(json.dumps(out,indent=1))
