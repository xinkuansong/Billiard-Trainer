// One boundary integral and its two horizontal derivatives per lane.
inline float3 localDiffuse(float3 p,float3 n,uint lane){
    float2 c=(quad_shuffle(p.xz,0)+quad_shuffle(p.xz,1)+quad_shuffle(p.xz,2)+quad_shuffle(p.xz,3))*.25f;
    float2 delta=p.xz-c;
    float dx=abs(delta.x),dz=abs(delta.y),dy=abs(p.y-.8f);
    const float H=2.19998f,gain=12.96944123374527f/3.14159265f;
    float err=gain*((7.62f*dx*dx+15.24f*dz*dz)/(H*H*H)+(4.f*dx*dz+5.866f*dy)/(H*H));
    uint ok=uint(n.y>=.97f && dy<.00002f && abs(p.x)<=1.27f && abs(p.z)<=.635f && err<.00009f);
    uint common=quad_shuffle(ok,0)&quad_shuffle(ok,1)&quad_shuffle(ok,2)&quad_shuffle(ok,3);
    if(!common) return v62PanelDiffuse(p,n);
    float X=2.54f,Z=1.27f,h=2.2f;
    float b=float4(X+c.x,Z-c.y,X-c.x,Z+c.y)[lane];
    float m=float4(-c.y,-c.x,c.y,c.x)[lane];
    float L=(lane&1u)?X:Z;
    float u=m-L,w=m+L,R=h*h+b*b,r=sqrt(R);
    float K=atan2(2.f*L*r,R+u*w)/r;
    float a=1.f/(R+u*u),t=1.f/(R+w*w);
    float I=(w*t-u*a+K)/ (2.f*R),J=(a-t)*.5f;
    float3 data=float3(K,I,J);
    float3 l=quad_shuffle(data,0),f=quad_shuffle(data,1),q=quad_shuffle(data,2),s=quad_shuffle(data,3);
    float3 field=.5f*float3(h*(l.x-q.x),dot(float4(l.x,f.x,q.x,s.x),float4(X+c.x,Z-c.y,X-c.x,Z+c.y)),h*(s.x-f.x));
    float3 gx=h*float3(-(X+c.x)*l.y-(X-c.x)*q.y,h*(l.y-q.y),l.z+q.z);
    float3 gz=h*float3(-s.z-f.z,h*(s.y-f.y),-(Z+c.y)*s.y-(Z-c.y)*f.y);
    return float3(1.f,.985f,.96f)*gain*dot(n,field+delta.x*gx+delta.y*gz);
}
