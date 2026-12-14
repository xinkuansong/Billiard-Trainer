"""Source transformations limited to the frozen W reference."""
from pathlib import Path
import json
folder=Path(__file__).resolve().parent
def sub(s,x,y):
    assert s.count(x)==1,x
    return s.replace(x,y)
def directParts(w):
    start=w.index('// Lanes correspond')
    end=w.index('// v64ClothNap:')
    return w[:start],w[start:end],w[end:]
def divide(w,compact):
    from rational import code
    # In this branch every discrete lamp has positive dot(n,l).
    h=code(json.loads((folder/'block.json').read_bytes())['3']['coeff'])
    h='float discrete(float3 p,float3 n){\n'+h[h.index('    float x=p.x*p.x'):h.index('    return float3(1,.985f')]+'''    return dot(v.xyz,float3(p.x,1,p.z)*n)/v.w;
}
'''
    w=sub(w,'fragment float4 cloth',h+'fragment float4 cloth')
    head,loop,tail=directParts(w)
    head=sub(head,'if(!diagnosticGlobalQuality &&  abs(p.y','bool domain=(abs(p.y')
    head=sub(head,'length(eye-p)>=.5f) {','''length(eye-p)>=.5f);
float total=0.f;
if(domain){''')
    head=head[:head.index('    E=compressed(p,n);')]+'''    total=red;
}
if(domain && !diagnosticGlobalQuality) {
    E=compressed(p,n);S=float3(1,.985f,.96f)*total;
} else {
'''
    col='''
        uint pending=shadowMask;
        bool contributes=false;
        while(pending!=0u) {
            float4 ball=contactUniforms.contactBalls[ctz(pending)];
            pending&=pending-1u;
            float3 d=float3(ball.x,.8f+ball.z,ball.y)-p;
            float r=.028675f,K=.253329f;
            float J=planar-K*K;
            float B=d.x*dx+d.y*height+r*K;
            float z=abs(d.z),t=1.111251f-sign(d.z)*p.z;
            float q=d.x*d.x+d.y*d.y-r*r;
            bool clipped=z*J>B*t;
            J+=clipped?t*t:0.f;
            B=max(0.f,B+(clipped?z*t:0.f));
            q+=clipped?z*z:0.f;
            contributes=contributes || q*J<=B*B+1.e-7f;
        }
'''
    start=loop.index('for(int ix=0;')
    end=loop.index('   for(int band=',start)
    if compact:
        pre='''uint activeCols=(1u<<uint(columns))-1u;
if(domain){
    activeCols=0u;
    for(int ix=0;ix<8;++ix){
        float dx=2.5399999618530273f*(2.f*(float(ix)+.5f)/8.f-1.f)-p.x;
        float planar=dx*dx+height*height;
'''+col+'''
        activeCols|=uint(contributes)<<uint(ix);
    }
    seen=activeCols!=255u;
}
while(activeCols!=0u){
   int ix=int(ctz(activeCols));activeCols&=activeCols-1u;
'''+loop[loop.index('   float dx=',start):end]
    else:
        pre=loop[start:end]+'''   if(domain) {
'''+col+'''        if(!contributes){seen=true;continue;}
   }
'''
    loop=loop[:start]+'bool seen=false;\n'+pre+loop[end:]
    loop=sub(loop,'      float2 raw=n.x','''      seen=seen || any(vis>0.f);
      if(domain && all(vis==1.f))continue;
      float2 raw=n.x''')
    loop=sub(loop,'      clearSum+=weight;', '''      if(domain)vis=1.f-vis;
      clearSum+=weight;''')
    i=loop.index('E=compressed(p,n)')
    loop=loop[:i]+'''if(domain) {
   float uncovered=discrete(p,n);
   float loss=dot(liveSum,float2(1.f));
   E=seen?compressed(p,n)*saturate(1.f-loss/uncovered):float3(0);
   S=seen?spectrum*max(0.f,total-dot(specSum,float2(1.f))/viewDen):float3(0);
} else {
'''+loop[i:]+'}\n'
    return head+loop+tail
def lobes(w,six):
    head,loop,tail=directParts(w)
    gate='.2f' if six else '.55f'
    loop=sub(loop,'for(int ix=0;', '''bool reduce=shadowPossible && n.y>=.985f && rough>=.75f && rough<=.9f &&
    v.y+2.f*(rough-.75f)>='''+gate+''' && abs(p.y-.8f)<=.1f && abs(p.x)<=1.42f && abs(p.z)<=.8f;
for(int ix=0;''')
    loop=sub(loop,'   for(int band=', '''   float2 a=0,b=0;
   for(int band=''')
    order=['.476249992847f','1.111249923706f','.793749988079f','.158749997616f'] if six else ['.793749988079f','.158749997616f','1.111249923706f','.476249992847f']
    loop=sub(loop,'      dz-=p.z;', '''      if(reduce) {
         float offset=band==0?'''+order[0]+''':band==1?'''+order[1]+''':band==2?'''+order[2]+':'+order[3]+''';
         dz=float2(-offset,offset);
      }
      dz-=p.z;''')
    a=loop.index('      float2 nl=max')
    b=loop.index('      float2 weight=',a)
    c=loop.index('      specSum+=',b)
    d=loop.index('\n',c)
    coef='''         if(band==0){a=u;continue;}
         u+=band==1?-(5.f*a+2.f*a.yx)/63.f:band==2?(4.f*a+a.yx)/9.f:(10.f*a-5.f*a.yx)/9.f;''' if six else '''         if(band==0){a=u;continue;}
         if(band==1){b=u;continue;}
         u+=band==2?(12.f*a+2.f*a.yx-4.f*b-3.f*b.yx)/35.f:.8f*(a+b)-.2f*a.yx+.4f*b.yx;'''
    loop=loop[:a]+loop[b:c]+'''      float2 u=weight*vis;
      if(reduce){
'''+coef+'\n      }\n'+loop[a:b]+'      specSum+=u*D*F/lightDen;'+loop[d:]
    return head+loop+tail
def grazing(w):
    return sub(w,'v.y>=.05f','(v.y>=.05f || (v.y>=.034f && length(eye-p)>=2.15f && (1.f-n.y)+4.f*(rough-.8f)*(rough-.8f)<=.004f))')
def support(w):
    # Outside of the shadow disk, exploit the support of the *discrete*
    # 2 by 4 grid. Keep the original normalization in the epsilon strip.
    head,loop,tail=directParts(w)
    loop=sub(loop,'for(int ix=0;ix<columns;++ix) {','''float support=n.y*height-dot(n.xz,p.xz)+dot(abs(n.xz),float2(1.27f,.9525f));
bool wide=!shadowPossible && abs(p.x)<=1.45f && abs(p.z)<=.8f && height>=2.12f && height<=2.3f;
bool lit=wide && support>.0002f;
if(wide && support<-.0002f) { E=0;S=0; } else {
for(int ix=0;ix<columns;++ix) {''')
    loop=sub(loop,'      float2 r2=planar','''      if(lit && all((n.x*dx+n.y*height+n.z*dz)<-.0001f))continue;
      float2 r2=planar''')
    loop=sub(loop,'E=compressed(p,n)*((', 'E=lit?compressed(p,n):compressed(p,n)*((')
    return head+loop+'}\n'+tail
def uniformGate(w):
    x='float3 E,S;'
    w=sub(w,x,'''float2 maxD=abs(eye.xz)+float2(1.27f,.635f);
float minH=eye.y-.80002f;
bool complete=minH>=.10751f && minH*minH>=.03401f*.03401f*(dot(maxD,maxD)+minH*minH);
'''+x)
    return sub(w,'v.y>=.05f','(complete || v.y>=.05f)')
