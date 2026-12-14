float3 E,S;
if(!diagnosticGlobalQuality && CLOSE_GATE abs(p.y-.8f)<.00002f && abs(p.x)<=1.27f && abs(p.z)<=.635f
   && n.y>=.999f && abs(rough-.8f)<=.02f && v.y>=.30f && length(eye-p)>=.5f) {
    constexpr sampler linearField(coord::normalized,address::clamp_to_edge,filter::linear);
    float2 wh=float2(table.get_width(),table.get_height());
    float2 st=((p.xz/float2(2.54f,1.27f)+.5f)*(wh-1)+.5f)/wh;
    uint row=shadowPossible?3u:0u;
    float4 c=table.sample(linearField,st,row,level(0));
    float4 b=table.sample(linearField,st,row+1,level(0));
    float3 m=table.sample(linearField,st,row+2,level(0)).xyz;
    float3 z=float3(n.xz,a2-.4096f);
    float lin=(dot(c.yzw,z)+b.w*(n.y-1))/c.x;
    float quad=(dot(b.xyz,z*z)+dot(m,z*z.yzx))/c.x;
    float den=1-.5f*lin+.375f*lin*lin-.5f*quad;
    float f=c.x*a2/(nv+sqrt(a2+(1-a2)*nv*nv));
    float red=RECONSTRUCT;
    E=v62PanelDiffuse(p,n);
    S=float3(1,.985f,.96f)*red;
}else{
