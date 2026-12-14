float4 vis16=1.f;
uint todo16=MASK16;
while(todo16!=0u){
    uint bit16=ctz(todo16);
    todo16&=todo16-1u;
    float4 b16=contactUniforms.contactBalls[bit16];
    float3 c16=float3(b16.x,.8f+b16.z,b16.y)-p;
    float4 t16=(c16.x*x16+c16.y*dy16+c16.z*z16)*ir16;
    float4 t216=t16*t16;
    float4 rad16=max(float4(.000001f),disc16*t16*ir16);
    float4 miss16=sqrt(max(float4(0.f),dot(c16,c16)-t216));
    float4 shade16=1.f-smoothstep(.028575f-rad16,.028575f+rad16,miss16);
    vis16*=select(float4(1.f),1.f-min(1.f,b16.w/.85f)*shade16,(t16>0.f)&(t216<r216));
}
