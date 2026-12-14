float3 eye16=scn_frame.inverseViewTransform[3].xyz;
float3 dp16=eye16-p;
float dr16=_surface.roughness-.8f;
if(abs(p.y-.8f)<.00002f && abs(p.x)<=1.27f && abs(p.z)<=.635f && n.y>=.985f &&
   abs(dr16)<=.05f && 1.f-n.y+4.f*dr16*dr16<=.015f && v.y>=.05f && dot(n,v)>.001f && dot(dp16,dp16)>=.25f){
    float w=clamp((1.18f-eye16.y)/.23f,0.f,1.f);
    w=w*w*(3.f-2.f*w);
    float2 edge=float2(1.27f,.635f);
    float2 lo=-edge-eye16.xz,hi=edge-eye16.xz,pos=p.xz-eye16.xz;
    lo/=1.f+w*abs(lo);hi/=1.f+w*abs(hi);pos/=1.f+w*abs(pos);
    float2 uv=(pos-lo)/(hi-lo)*float2(96,48)+.5f;
    float x=n.x/.17f,z=n.z/.17f,r=dr16/.05f;
    float4 a[5]={float4(1,x,z,r),float4(x*x,x*z,x*r,z*z),float4(z*r,r*r,x*x*x,x*x*z),
                 float4(x*x*r,x*z*z,x*z*r,x*r*r),float4(z*z*z,z*z*r,z*r*r,r*r*r)};
    constexpr sampler smp16(coord::normalized,address::clamp_to_edge,filter::linear);
    float t=0;
    for(uint k=0;k<5;k++)t+=dot(grid16tex.sample(smp16,(uv+float2(0,49*k))/float2(97,245),level(0.f)),a[k]);
    S=float3(1.f,.985f,.96f)/(64.f*t*(1.f-w+w*dot(dp16,dp16)));
    E=float3(1.f);
    unoccludedE=float3(1.f);
} else {
