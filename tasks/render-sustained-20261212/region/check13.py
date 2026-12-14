"""No timers. Check sample membership and raw radiance within one invocation."""
from moment13 import *
def guard():
    s=once(parent,'fragment float4 cloth(','''fragment float4 cloth(constant uint *mask13 [[buffer(2)]],constant int2& cut13 [[buffer(3)]],''')
    return s[:s.index('bool diagnosticConeEligible=')]+'''
    int2 tile=int2(floor((p.xz+float2(2,1))*16.f));
    bool grid=all(tile>=0)&&all(tile<int2(64,32))&&(mask13[tile.y*2+(tile.x>>5)]&(1u<<(tile.x&31)))==0u;
    bool stripe=vert.clip.y<float(cut13.x)||vert.clip.y>=float(cut13.y);
    return float4((stripe&&shadowPossible?1000.f:float(stripe)),(grid&&shadowPossible?1000.f:float(grid)),float(shadowPossible),2.f);
}'''
def raw(w):
    cut='// v64ClothNap:'
    ref=parent[parent.index('float3 E,S;'):parent.index(cut)]
    ref=once(ref,'if(!diagnosticGlobalQuality &&  abs(p.y','if(false &&  abs(p.y')
    return w[:w.index(cut)]+'''
    float3 a13=E,b13=S;
    {
'''+ref+'''
        float2 err=min(float2(60000.f),1.e5f*abs(float2(a13.x-E.x,b13.x-S.x)));
        return float4(err,domain&&diagnosticGlobalQuality?1.f:0.f,any(b13<0.f)?10.f:2.f);
    }
}'''
def patch(s):
    s=once(s,'var pipes=[String:MTLRenderPipelineState]()',archive('region.swift')+'\nvar pipes=[String:MTLRenderPipelineState]()')
    mark='balls.withUnsafeBytes{e.setFragmentBytes($0.baseAddress!,length:256,index:1)}'
    return once(s,mark,mark+'''
    bind13(e,balls)
    var cut13=bounds13(live[4],live[2],balls)
    e.setFragmentBytes(&cut13,length:8,index:3)''')
states={}
for tag,y in [('rows',inputs()),('cards',cards())]:
    for i in range(24):
        if tag=='cards' and i%12 not in [0,3,6,9,11]:continue
        states[tag+str(i)]=(True,i%12,y[i])
for j in [0,12]:
    states['normal'+str(j)]=(False,5,cards()[j])
labels=snapshot(dict(I=guard(),B=raw(vector(R,True)),O=raw(vector(R,False))),states,patch)
data={}
for name in labels:
    x,y,z,a=readImage(name,'I')
    ok=a==2
    r=data[name]=dict(full=int(ok.sum()),maxStrip=float(x.max()),maxGrid=float(y.max()),near=int((z[ok]==1).sum()),stripe=int((x[ok]==1).sum()),grid=int((y[ok]==1).sum()))
    for k in 'BO':
        e,s,h,a=readImage(name,k)
        hit=(a==2)&(h==1)
        r[k]=dict(negative=int((a>2).sum()),accepted=int(hit.sum()),peakE=float(e.max())*1.e-5,peakS=float(s.max())*1.e-5,hitS=float(s[hit].max(initial=0))*1.e-5,over=int(((s>10)|(e>10)).sum()))
    (ev/'raw13.json').write_text(json.dumps(data,indent=1,allow_nan=False))
