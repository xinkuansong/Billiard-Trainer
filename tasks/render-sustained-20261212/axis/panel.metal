if(all(isfinite(p)) && abs(p.x)<=1.6 && abs(p.z)<=0.95 && p.y>=0.65 && p.y<=0.9) {
    float3 grid=float3((p.x+1.6)/3.2,(p.z+0.95)/1.9,(p.y-0.65)/0.25);
    float3 uv=(grid*float3(63.0,31.0,15.0)+0.5)/float3(64.0,32.0,16.0);
    constexpr sampler fieldSampler(coord::normalized,address::clamp_to_edge,filter::linear);
    float sumPanel=0.0;
    for(int k=0;k<2;++k) {
        float centerDot=dot(v62EmitterCenter(k)-p,n);
        float span=abs(dot(v62EmitterU(k),n))+abs(dot(v62EmitterV(k),n))+0.00001;
        float ir=0.0;
        if(centerDot>span) {
            float3 field=k==0 ? temporalField0.sample(fieldSampler,uv,level(0)).xyz :
                                temporalField1.sample(fieldSampler,uv,level(0)).xyz;
            ir=abs(dot(field,n))*0.5;
        } else if(!(centerDot < -span)) {
            ir=v62RectIrradiance(p,n,k);
        }
        sumPanel+=ir*v62EmitterGain(k);
    }
    planeIrradiance=float3(1.0,0.985,0.96)*(12.96944123374527/3.14159265)*sumPanel;
} else {
    planeIrradiance=v62PanelDiffuse(p,n);
}
