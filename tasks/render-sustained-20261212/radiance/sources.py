"""Generate deltas against two exact production surface identities."""
from pathlib import Path
import hashlib,json
here=Path(__file__).resolve().parent
def digest(b):return hashlib.sha256(b).hexdigest()
def sealed(file,job='0fd93f516fc5465eb24727bc8407c362'):
    p=Path('output/local-test-runs')/job
    x=(p/'evidence'/file).read_bytes()
    assert digest(x)==json.loads((p/'run.json').read_bytes())['evidence_sha256'][file]
    return x

def once(s,a,b):
    assert s.count(a)==1, a
    return s.replace(a,b)

def separate(base,route):
    if route=='W30':
        start=base.index('for(int panel=0;panel<2;++panel) {\n // 64 samples')
        end=base.index('E=v62PanelDiffuse(p,n)*')
    else:
        start=base.index('if(clothLTCCloseView &&')
        end=base.index('// S: fixed-light field')
    # n.y >= .94, v.y>=0 and z extent of each *sample centre*, not lamp corner.
    test='''if(!shadowPossible && n.y>=.94f && v.y>=0.f && a2>=.0625f &&
              abs(p.x)<=1.4f && abs(p.z)<=.78f && abs(p.y-.8f)<=.1f) {
'''
    return base[:start]+test+(here/'separate.metal').read_text()+'} else {\n'+base[start:end]+'\n}\n'+base[end:]

def fused(s,mask):
    a=s.index('float4 contactBall0 =')
    b=s.index('_surface.ambientOcclusion = contactVisibility;',a)
    c=s.index('bool shadowPossible=false;',b)
    d=s.index('bool diagnosticConeEligible=',c)
    e=s.index('if(contactBall0.w>0.0)',d)
    f=s.index('if(top>=2.2 || dot(offset,offset)<=bound*bound || (belowBed',e)
    g=s.index('}',s.index('shadowMask |= (1u<<15);',f))+1
    inside=s[a:s.index('}',a)].split('if (contactBall0.w > 0.0) {')[1].replace('contactBall0','ball15')
    bound=s[s.index('    float top=',c):s.index('    float2 offset=',c)].replace('contactBall0','ball15')
    if mask:
        setup='uint active15=0u;\n'+''.join(f'active15 |= (uint(contactUniforms.contactBalls[{i}].w>0.f)<<{i});\n' for i in range(16))
        head='uint live15=active15;while(live15!=0u){uint i15=ctz(live15);live15&=live15-1u;float4 ball15=contactUniforms.contactBalls[i15];\n'
    else:
        setup=''
        head='for(uint i15=0u;i15<16u;++i15){float4 ball15=contactUniforms.contactBalls[i15]; if(!(ball15.w>0.f))continue;\n'
    body=setup+'uint close15=0u;\n'+head+inside+bound+'''    if(top>=2.2 || dot(offset,offset)<=bound*bound)close15|=1u<<i15;
}
'''
    late='''shadowMask=close15;
if(belowBed){
'''+head+'''if(!diagnosticConeEligible || !receiverCanPrune || height_safe_ball_mask(p,ball15))shadowMask|=1u<<i15;
}
}
'''
    return s[:a]+body+s[b:c]+'bool shadowPossible=close15!=0u;\n'+s[d:e]+late+s[g:]

def residual(s):
    prior=sealed('joint14.surface').decode()
    s=once(s,'float contactVisibility = 1.0;','float3 residual14=0;float contactVisibility = 1.0;')
    s=once(s,'_surface.ambientOcclusion *= bakedRailAO.sample(railSampler, railUV).r;',prior[prior.index('float4 joint14='):prior.index('\n}',prior.index('float4 joint14='))])
    patch=prior[prior.index('float3 flux14;'):prior.index('E=flux14*')]
    patch=once(patch,'v62PanelDiffuse(p,n)','temporalFieldDiffuse(p,n,temporalField0,temporalField1)')
    return once(s,'float3 clothStaticIrradiance=temporalFieldDiffuse(p,n,temporalField0,temporalField1);',patch+'float3 clothStaticIrradiance=flux14;')

def variants(route):
    data=sealed('W30-W.surface') if route=='W30' else Path('output/static-cloth-20261126/B3.surface').read_bytes()
    assert digest(data)==dict(W30='8c41d7918fad9bff1a6a4c8d85fd4084bfd73035fca38c216dfcd9307060d2d6',B3='8f4324d0bc1fc7f93e2aea3b0ecf94b4e2488cffce7d309cb5eb115f6767a3a1')[route]
    s=data.decode()
    return {'W':s,'G':separate(s,route),'K':fused(s,True),**({'U':fused(s,False)} if route=='W30' else {'R':residual(s)})}
if __name__=='__main__':
    for route in ['W30','B3']:
        for key,code in variants(route).items():
            assert code.count('{')==code.count('}')
            print(route,key,len(code),digest(code.encode())[:12])
