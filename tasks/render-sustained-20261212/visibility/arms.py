"""Separate fragment interventions on the archived seventh-round B."""
def once(x,a,b):
    assert x.count(a)==1,a
    return x.replace(a,b)

def hinge(x):
    a=x.index('for(int panel=0;panel<2;++panel)')
    b=x.index('float3 E,S;',a)
    return x[:a]+'''
if(shadowPossible && diagnosticConeEligible && abs(p.x)<=1.27f && abs(p.z)<=.635f && abs(p.y-.8f)<.00002f){
    float H=3.f-p.y,K=.253329f,R=.028675f;
    float V=H*H-K*K;
    uint todo=shadowMask;
    while(todo!=0) {
        float4 ball=contactUniforms.contactBalls[ctz(todo)];
        todo&=todo-1;
        float2 d=ball.xy-p.xz;
        float h=.8f+ball.z-p.y;
        float2 a=abs(d),u=float2(2.222501f,1.111251f)-sign(d)*p.xz;
        float T=h*H+R*K;
        float crossValue=a.x*u.y-a.y*u.x;
        bool2 live=a*V+u.yx*min(float2(0.f),float2(crossValue,-crossValue))>u*T;
        a=select(float2(0.f),a,live);
        u=select(float2(0.f),u,live);
        float B=T+dot(a,u);
        diagnosticGlobalQuality |= (h*h-R*R+dot(a,a))*(V+dot(u,u))<=B*B+.0000001f;
    }
} else {
'''+x[a:b]+'}\n'+x[b:]

def losses(x):
    x=once(x,'if(!diagnosticGlobalQuality &&  abs(p.y','bool smoothDomain=(abs(p.y')
    x=once(x,'length(eye-p)>=.5f) {','''length(eye-p)>=.5f);
float total=0.f;
if(smoothDomain) {''')
    x=once(x,'''    E=v62PanelDiffuse(p,n);
    S=float3(1,.985f,.96f)*red;
}else{''','''    total=red;
}
if(smoothDomain && !diagnosticGlobalQuality) {
    E=v62PanelDiffuse(p,n);
    S=float3(1,.985f,.96f)*total;
}else{''')
    a=x.index('      float2 nl=max',x.index('// Lanes correspond'))
    b=x.index('      float2 weight=',a)
    c=x.index('      specSum+=',b)
    d=x.index('\n',c)
    x=x[:a]+x[b:c]+'''      float2 factor=smoothDomain ? (1.f-vis):vis;
      if(any(factor>0.f)){
'''+x[a:b]+x[c:d].replace('weight*vis','weight*factor')+'\n      }'+x[d:]
    return once(x,'S=spectrum*(dot(specSum,float2(1.f))/viewDen);','''float term=dot(specSum,float2(1.f))/viewDen;
S=spectrum*(smoothDomain?(any(liveSum>0.f)?max(0.f,total-term):0.f):term);''')

def firstBall(x):
    start=x.index('for(int ix=0;ix<columns;')
    a=x.index('         uint remaining=shadowMask;',start)
    b=x.index('         while(remaining!=0u)',a)
    c=x.index('               float2 t=c.x',b)
    d=x.index('\n            }',c)
    return x[:start]+'''uint slot=shadowMask==0u?0u:ctz(shadowMask);
float4 firstBall=contactUniforms.contactBalls[slot];
float3 firstCenter=float3(firstBall.x,.8f+firstBall.z,firstBall.y)-p;
uint rest=shadowMask&(shadowMask-1u);
'''+x[start:a]+'''         if(shadowMask!=0u && firstBall.w>0.f) {
             float3 c=firstCenter;
'''+x[c:d].replace('ball.w','firstBall.w')+'''
         }
         uint remaining=rest;
'''+x[b:]

def queues(x):
    a=x.index('kernel void')
    pre=x[:a]
    code=x[a:]
    tag='uint3 pt [[thread_position_in_grid]]) {'
    new='uint job [[thread_position_in_grid]]) {\n'
    def fn(name,head):
        return once(once(code,'void coefficients','void '+name),tag,head)
    return pre+fn('masked','constant float4* balls [[buffer(1)]],'+tag+'''
    if(pt.z==1 && !required(pt.y*65+pt.x,camera,balls)) return;''')+fn('dense',new+'''
    uint id=job%2145;
    uint3 pt=uint3(id%65,id/65,job/2145);''')+fn('sparse','device const ushort* list [[buffer(2)]],'+new+'''
    if(job>=2145u+uint(list[0])) return;
    uint id=job<2145u?job:uint(list[job-2144u]);
    uint3 pt=uint3(id%65,id/65,job/2145);''')
