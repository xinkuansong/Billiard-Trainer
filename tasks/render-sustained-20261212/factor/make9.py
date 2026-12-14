from pathlib import Path
def rep(s,a,b):
    assert s.count(a)==1,a
    return s.replace(a,b)

def edge(y,only=False):
    code=Path(__file__).with_name('horizon.metal').read_text()
    if only:
        return rep(y,'fragment float4 cloth',code+'\nfragment float4 cloth').replace('compressed(p,n)','horizon(p,n)')
    y=rep(y,'return v62PanelDiffuse(p,n);','return horizon(p,n);')
    return rep(y,'float3 compressed(',code+'\nfloat3 compressed(')

def penumbra(y):
    a=y.index('               float2 dist=sqrt')
    b=y.index('               vis*=',a)
    return y[:a]+'''               float2 rho=max(float2(0.f),dot(c,c)-t2);
               float2 block;
               float2 beta=width/.028575f;
               if(all(beta<=.27f) && all(beta>=.005f)){
                  float2 U=beta*beta,D=rho/(.028575f*.028575f)-1.f;
                  float2 Q=16.f+12.f*D-5.f*U+(D-U)*(D-.25f*U);
                  float2 z=D*(8.f+4.f*D-2.5f*U)/(beta*Q);
                  block=1.f-smoothstep(-1.f,1.f,z);
               } else {
                  block=1.f-smoothstep(.028575f-width,.028575f+width,sqrt(rho));
               }
'''+y[b:]

def smith(y,approx):
    first='float2 clearSum=0,liveSum=0,specSum=0;'
    if approx:
        y=rep(y,first,first+'''
float scaleSmith=.86f+.14f*alpha;
float intercept=scaleSmith*alpha,slope=scaleSmith*(1.f-alpha);
float q0=intercept*intercept+a2,q1=2.f*intercept*(1.f+slope),q2=slope*slope+1.f+2.f*slope-a2;''')
    y=rep(y,'      float2 D=a2/(3.14159265f*denom*denom);','')
    y=rep(y,'      float2 lightDen=nl+sqrt(a2+(1.f-a2)*nl*nl);','')
    exact='''float2 lightDen=nl+sqrt(a2+(1.f-a2)*nl*nl);
          specSum+=weight*vis*F/(denom*denom*lightDen);'''
    y=rep(y,'specSum+=weight*vis*D*F/lightDen;',('''if(rough>=.75f){
          float2 q=(q2*nl+q1)*nl+q0;
          specSum+=weight*vis*F*(2.f*(intercept+slope*nl))/(denom*denom*q);
      }else{
          '''+exact+'\n      }') if approx else exact)
    return rep(y,'S=spectrum*(dot(specSum,float2(1.f))/viewDen);','S=spectrum*(dot(specSum,float2(1.f))*(a2/3.14159265f/viewDen));')

def project(y):
    y=rep(y,'float2 inv=rsqrt(r2);\n      float2 lx=dx*inv,ly=height*inv,lz=dz*inv;','float2 invW=1.f/r2;')
    a=y.index('               float2 t=c.x')
    b=y.index('      float2 denom=nh',a)
    y=y[:a]+'''               float2 B=c.x*dx+c.y*height+c.z*dz;
               float2 frac=B*invW;
               float2 width=max(float2(.000001f),cellR*frac);
               float2 dist=sqrt(max(float2(0.f),dot(c,c)-B*frac));
               float2 block=1.f-smoothstep(.028575f-width,.028575f+width,dist);
               vis*=select(float2(1.f),1.f-min(1.f,ball.w/.85f)*block,(B>0.f)&(B<r2));
            }
         }
      }
      float2 len=sqrt(r2);
      float2 raw=n.x*dx+n.y*height+n.z*dz;
      float2 nl=max(.001f*len,raw);
      float2 x=dx+v.x*len,y=height+v.y*len,z=dz+v.z*len;
      float2 hi=rsqrt(x*x+y*y+z*z);
      x*=hi; y*=hi; z*=hi;
      float2 nh=max(float2(0.f),n.x*x+n.y*y+n.z*z);
      float2 vh=max(float2(0.f),v.x*x+v.y*y+v.z*z);
'''+y[b:]
    y=rep(y,'nl+sqrt(a2+(1.f-a2)*nl*nl)','nl+sqrt(a2*r2+(1.f-a2)*nl*nl)')
    y=rep(y,'max(float2(0.f),ly)/r2*cellArea','max(0.f,height)*invW*invW*cellArea')
    return rep(y,'weight*vis*D*F/lightDen','weight*vis*D*F*len/lightDen')
