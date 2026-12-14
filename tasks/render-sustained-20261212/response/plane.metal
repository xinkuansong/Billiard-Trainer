float3 planeIrradiance;
if(abs(p.y-0.8)<0.00002 && abs(p.x)<=1.27 && abs(p.z)<=0.635 && n.y>=0.97) {
    constexpr sampler planeSampler(coord::normalized,address::clamp_to_edge,filter::linear);
    float2 planeUV=((p.xz/float2(1.27,0.635)+1.0)*float2(128.0,64.0)+0.5)/float2(257.0,129.0);
    float3 planeQ=clothPlane.sample(planeSampler,planeUV,level(0)).xyz;
    float3 planeDirection=planeQ*float3(2.0,2.0,2.0)-float3(1.0,0.0,1.0);
    planeIrradiance=float3(1.0,0.985,0.96)*(12.96944123374527/3.14159265)*dot(n,planeDirection);
} else {
    planeIrradiance=v62PanelDiffuse(p,n);
}
E=planeIrradiance*(E/max(unoccludedE,float3(0.000001)));
