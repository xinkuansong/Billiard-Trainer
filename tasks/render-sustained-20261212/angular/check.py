"""Per-pixel reference and candidate inside the same visible cloth fragment."""
from host10 import *
def inspect(k,v):
    cut='// v64ClothNap:'
    ref=parent[parent.index('float3 E,S;'):parent.index(cut)]
    head=v[:v.index(cut)]
    head=once(head,'float3 E,S;','uint skipped=0u;float saved=0.f;bool miss=false;float3 E,S;')
    if k=='A':
        head=once(head,'if(!contributes){seen=true;continue;}','if(!contributes){seen=true;skipped|=1u<<uint(ix);continue;}')
        ref=once(ref,'      float2 raw=n.x','''      miss=miss || (((skipped>>uint(ix))&1u)!=0u && any(vis<1.f));
      float2 raw=n.x''')
        head+='saved=float(popcount(skipped))*8.f;\n'
    if k in ['B','F']:
        head=once(head,'   float2 a=0,b=0;', '   if(reduce) saved+='+('4.f;' if k=='B' else '2.f;')+'float2 a=0,b=0;')
    if k in ['I','Q']:
        head=once(head,'    constexpr sampler linearField','''    if(v.y<.05f) saved=shadowPossible?64.f:8.f;
    constexpr sampler linearField''')
    if k=='E':
        head=once(head,'{ E=0;S=0; }','{ E=0;S=0;saved=8; }')
        head=once(head,'<-.0001f))continue;','<-.0001f)){saved+=2.f;continue;}')
    return head+'''
    float3 newE=E,newS=S;
    {
'''+ref+'''
      float2 err=min(float2(60000.f),abs(float2(newE.x-E.x,newS.x-S.x))*1.e5f);
      return float4(err,miss?-4096.f:saved,any(newS<0.f)?10.f:2.f);
    }
}'''
test={k:inspect(k,v) for k,v in shaders().items() if k!='M'}
cases=['low','fp','rack','crowd','base','soft','lift','tilt','rail','move','deep','restore']
s=once(swift(test),'mode=="validate" ? ["base"]:["high","rack","fp"]',json.dumps(cases))
src=(here9/'diagnose.py').read_text()
exec(src[src.index('s=once(s,\'let balls='):src.index('out={}')])
out={}
for pose in cases:
    row=out[pose]={}
    for k in test:
        e,s,saved,a=readImage(pose,k)
        assert e.min()>=0 and s.min()>=0
        ok=a==2
        t=row[k]=dict(full=int(ok.sum()),miss=int((saved<0).sum()),negative=int((a>2).sum()),
            affected=int(((saved>0)&ok).sum()),saved=int(saved[ok].astype('d').sum()))
        for name,x in [('E',e),('S',s)]:
            t[name]=dict(peak=float(x.max())*1e-5,over=int((x>10).sum()))
    (ev/'audit.json').write_text(json.dumps(out,indent=1))
assert out['base']==out['restore']
assert json.loads((ev/'base-validate.json').read_bytes())['images']==json.loads((ev/'restore-validate.json').read_bytes())['images']
