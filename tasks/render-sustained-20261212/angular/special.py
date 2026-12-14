"""Independent low-angle and column execution experiments, do not combine them."""
from angular_variants import sub,directParts

def separate(w):
    # Dedicated 8-ray shader branch, no lane depends on dynamic shadow parameters.
    head,loop,tail=directParts(w)
    far=loop.replace('shadowPossible','false').replace('diagnosticGlobalQuality','false')
    far=sub(far,'for(int ix=0;', '#pragma unroll\nfor(int ix=0;')
    far=sub(far,'   for(int band=', '   #pragma unroll\n   for(int band=')
    near=loop.replace('shadowPossible','true')
    return head+'if(!shadowPossible){\n'+far+'else{\n'+near+'}\n'+tail

def fastColumns(s):
    # Transpose M: project each selected ball once across all eight columns,
    # then enumerate the union in the original order.
    i=s.index('    activeCols=0u;')
    j=s.index('    seen=activeCols',i)
    s=s[:i]+'''    activeCols=0u;
    uint pending=shadowMask;
    while(pending!=0u){
        float4 ball=contactUniforms.contactBalls[ctz(pending)];
        pending&=pending-1u;
        float3 d=float3(ball.x,.8f+ball.z,ball.y)-p;
        float r=.028675f,K=.253329f;
        float z=abs(d.z),t=1.111251f-sign(d.z)*p.z;
        float q=d.x*d.x+d.y*d.y-r*r;
        #pragma unroll
        for(uint halfIndex=0u;halfIndex<2u;halfIndex++){
            float4 dx=2.5399999618530273f*(float4(-.875f,-.625f,-.375f,-.125f)+float(halfIndex))-p.x;
            float4 J=dx*dx+height*height-K*K;
            float4 B=d.x*dx+d.y*height+r*K;
            float4 hit=float4(z*J>B*t);
            float4 root=max(0.f,B+hit*(z*t));
            bool4 possible=(q+hit*(z*z))*(J+hit*(t*t))<=root*root+1.e-7f;
            uint bits=uint(possible.x)|(uint(possible.y)<<1u)|(uint(possible.z)<<2u)|(uint(possible.w)<<3u);
            activeCols|=bits<<(4u*halfIndex);
        }
    }
'''+s[j:]
    return s

def isolate(w,p):
    # Keep the original off-domain loop entirely free from mask enumeration.
    pre,mid,tail=directParts(p)
    pre=sub(pre,'if(domain && !diagnosticGlobalQuality) {','if(!domain){\n'+directParts(w)[1]+'else if(!diagnosticGlobalQuality){')
    return pre+mid.replace('shadowPossible','true').replace('diagnosticGlobalQuality','true').replace('domain','true')+tail
