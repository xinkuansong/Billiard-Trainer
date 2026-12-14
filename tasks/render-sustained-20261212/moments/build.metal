#include <metal_stdlib>
using namespace metal;
inline float3 crossTerms(float3 a,float3 b){return a*b.yzx+b*a.yzx;}
kernel void coefficients(texture2d_array<float,access::write> table [[texture(0)]],
                         constant float4& camera [[buffer(0)]],uint3 pt [[thread_position_in_grid]]) {
    float2 st=float2(pt.xy)/float2(table.get_width()-1,table.get_height()-1)-.5f;
    float3 p=float3(st.x*2.54f,.8f,st.y*1.27f);
    float3 v=normalize(camera.xyz-p);
    bool close=pt.z==1 || camera.w<0.f;
    int nx=close?8:2, nz=close?8:4;
    const float R=.4096f;
    float4 val=0,diag=0;
    float3 mixCoeff=0;
    for(int i=0;i<nx;i++) for(int j=0;j<nz;j++) {
        float3 u=float3(2.54f*((2*i+1.f)/nx-1.f),3,1.27f*((2*j+1.f)/nz-1.f))-p;
        float3 l=normalize(u),h=normalize(l+v);
        float m=l.y,b=h.y,s=sqrt(R+(1-R)*m*m),T=m+s,D=1+(R-1)*b*b;
        float a=(12.96944123374527f*6.45159980621338f*2.f/(3.14159265f*3.14159265f))/(nx*nz)
                *m*m/(dot(u,u)*T*D*D)*(.012f+.988f*pow(1.f-clamp(dot(h,v),0.f,1.f),5.f));
        float3 dm=float3(l.xz,0),dh=float3(h.xz,0),dr=float3(0,0,1);
        float3 ds=(2*(1-R)*m*dm+(1-m*m)*dr)/(2*s);
        float3 t=(dm+ds)/T,d=(2*(R-1)*b*dh+b*b*dr)/D;
        float3 g=dm/m-t-2*d;
        float gy=1-(m+(1-R)*m*m/s)/T-4*(R-1)*b*b/D;
        float3 t2=((1-R)*dm*dm-2*m*dm*dr-ds*ds)/(2*s*T);
        float3 d2=((R-1)*dh*dh+2*b*dh*dr)/D;
        float3 tm=((1-R)*2*dm*dm.yzx-2*m*crossTerms(dm,dr)-2*ds*ds.yzx)/(2*s*T);
        float3 dmix=((R-1)*2*dh*dh.yzx+2*b*crossTerms(dh,dr))/D;
        val+=a*float4(1,g);
        diag+=a*float4(t*t-t2+3*d*d-2*d2+2*t*d-(dm/m)*(t+2*d),gy);
        mixCoeff+=a*(2*t*t.yzx-tm+6*d*d.yzx-2*dmix+2*crossTerms(t,d)-crossTerms(dm/m,t+2*d));
    }
    table.write(val,pt.xy,uint(close)*3);
    table.write(diag,pt.xy,uint(close)*3+1);
    table.write(float4(mixCoeff,0),pt.xy,uint(close)*3+2);
}
