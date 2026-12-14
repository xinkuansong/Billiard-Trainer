"""Independent, reversible Metal changes on the archived W/M/J."""
def sub(s,a,b):
    assert s.count(a)==1,a
    return s.replace(a,b)
def homogeneous(s,poly=True):
    s=sub(s,'float2 clearSum=0,liveSum=0,specSum=0;', '''float2 clearSum=0,liveSum=0,specSum=0;
const float rawNV=dot(n,v);
const bool useKernel=abs(p.x)<=1.42f && abs(p.z)<=.8f && p.y<=.9f && v.y>=-.1f && rough>=.75f && rough<=.90f;''')
    i=s.index('      float2 x=lx+v.x')
    end=s.index('      float2 weight=',i)
    old=s[i:end]
    coef='''float2 f=(((.0329653680073f*q-.0244569299716f)*q+.00795652847937f)*q+.0000306283632584f)*q-1.58730904478e-7f;
         float2 Q=((q+.138657471723f)*q+.223297779137f)*q+.0137000734508f;''' if poly else '''float2 f=q*q*(.012f+.988f*pow(1.f-sqrt(q),float2(5.f)));
         float2 Q=1.f;'''
    s=s[:i]+s[end:]
    return sub(s,'      specSum+=weight*vis*D*F/lightDen;', '''      if(useKernel){
         float2 q=.5f*(1.f+v.x*lx+v.y*ly+v.z*lz);
         float2 t=max(float2(0.f),rawNV+raw);
         float2 d=q+(.25f*(a2-1.f))*t*t;
         float2 lightDen=nl+sqrt(a2+(1.f-a2)*nl*nl);
         '''+coef+'''
         specSum+=(weight*vis*f)*(a2/3.14159265f)/(d*d*lightDen*Q);
      } else {
'''+old+'''      specSum+=weight*vis*D*F/lightDen;
      }''')
def columns_only(s):
    # The column incidence already bounds the rays. Keep the old cone off-domain.
    a=s.index('bool domain=')
    b=s.index('float total=',a)
    domain=s[a:b]
    s=s[:a]+s[b:]
    s=sub(s,'bool diagnosticGlobalQuality=shadowPossible && !diagnosticConeEligible;',domain+'''
bool diagnosticGlobalQuality=shadowPossible && (domain || !diagnosticConeEligible);''')
    return sub(s,'if(shadowPossible && diagnosticConeEligible) {','if(!domain && shadowPossible && diagnosticConeEligible) {')
def shared_mask(s):
    # Reuse the exact near-disc test and keep the supplemental below-bed pass.
    a=s.index('bool shadowPossible=false;')
    b=s.index('bool diagnosticConeEligible=',a)
    c=s.index('bool belowBed=',b)
    d=s.index('bool diagnosticGlobalQuality=',c)
    early=s[a:b].replace('bool shadowPossible=false;','uint discs=0u;')
    for j in range(16):
        early=early.replace('shadowPossible=shadowPossible || top>=2.2 || dot(offset,offset)<=bound*bound;',
            f'if(top>=2.2 || dot(offset,offset)<=bound*bound)discs|=1u<<{j};',1)
    middle=s[b:c].replace('uint shadowMask=0u;', 'uint shadowMask=discs;').replace('if(shadowPossible) {','if(shadowPossible && p.y<.8f){')
    assert early.count('discs|=')==16
    return s[:a]+early+'bool shadowPossible=discs!=0u;\n'+middle+s[c:]
def fused_contact(s):
    # Generate the exact near disk during contact falloff using the same slot data.
    s=shared_mask(s)
    a=s.index('uint discs=0u;')
    b=s.index('bool shadowPossible=discs')
    s=sub(s[:a]+s[b:],'float contactVisibility = 1.0;','float contactVisibility = 1.0;uint discs=0u;')
    for k in range(16):
        marker=f'float2 offset = contactWorld.xz - contactBall{k}.xy;'
        s=sub(s,marker,marker+f'''
    float top=contactBall{k}.z+0.028575;
    float bound=0.028575+top/max(0.01,2.2-top)*(length(contactBall{k}.xy)+3.0931346330254206);
    if(top>=2.2 || dot(offset,offset)<=bound*bound)discs|=1u<<{k};''')
    return s

def penumbra(s):
    a=s.index('               float2 dist=sqrt(max(float2(0.f),dot(c,c)-t2));')
    b=s.index('               vis*=',a)
    return s[:a]+'''               float2 d2=max(float2(0.f),dot(c,c)-t2);
               float2 lo=.028575f-width,hi=.028575f+width;
               bool2 clear=(t<=0.f)|(t2>=r2)|(d2>hi*hi+1.e-9f);
               bool2 full=(lo>0.f)&(d2<lo*lo-1.e-9f);
               float2 block;
               if(all(clear|full))block=select(float2(1.f),float2(0.f),clear);
               else block=1.f-smoothstep(lo,hi,sqrt(d2));
'''+s[b:]
