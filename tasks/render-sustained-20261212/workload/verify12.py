from base12 import *
from strip12 import install,extend
from candidates import anti
def test(w,mark):
    cut='// v64ClothNap:'
    prefix=w[:w.index(cut)]
    ref=parent[parent.index('float3 E,S;'):parent.index(cut)]
    ref=once(ref,'if(!diagnosticGlobalQuality &&  abs(p.y','if(false &&  abs(p.y')
    return prefix+'''
    float3 newE=E,newS=S;
    bool affected='''+mark+''';
    {
'''+ref+'''
        float2 errors=min(float2(60000.f),1.e5f*abs(float2(newE.x-E.x,newS.x-S.x)));
        return float4(errors,affected?1.f:0.f,any(newS<0.f)?10.f:2.f);
    }
}'''
states={}
for tag in ('entry','rolling'):
    a=json.loads(keep(tag+'.json'))['balls']
    for i in [0,6,11,12,18,23]:
        states[tag+str(i)]=(True,i%12,a[i])
    states[tag+'normal']=(False,5,a[17])
B=anti(parent)
B=once(B,'float3 E,S;', 'bool hit4=false;float3 E,S;')
B=once(B,'      float4 direction=', '      hit4=true;float4 direction=')
tests=dict(B=test(B,'hit4'),H=test(extend(parent),'rail && eligible'))
labels=snapshot(tests,states,lambda s:install(s,ev,('H',)))
out={}
for label in labels:
    row=out[label]={}
    for k in tests:
        e,s,h,a=readImage(label,k)
        ok=(a==2)&(h==1)
        r=row[k]=dict(full=int((a==2).sum()),accepted=int(ok.sum()),negative=int((a>2).sum()))
        for name,v in [('E',e),('S',s)]:
            r[name]=dict(allPeak=float(v.max())*1e-5,hitPeak=float(v[ok].max(initial=0))*1e-5,over=int((v>10).sum()))
    (ev/'audit12.json').write_text(json.dumps(out,indent=1))
