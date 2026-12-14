// Use original emitter centres. Each block evaluates four Z ordinates of one X column.
float4 rawE16=0, rawS16=0, corrE16=0, corrS16=0;
float dy16=3.f-p.y;
float rawNV16=dot(n,v);
float area16=v62EmitterArea(0)/32.f;
float disc16=sqrt(area16/3.14159265f);
for(int panel16=0;panel16<2;++panel16){
    float4 z16=(v62EmitterCenter(panel16).z+v62EmitterV(panel16).z*float4(-.75f,-.25f,.25f,.75f))-p.z;
    float4 z216=dy16*dy16+z16*z16;
    float4 nz16=dy16*n.y+z16*n.z;
    float4 vz16=dy16*v.y+z16*v.z;
    for(int col16=0;col16<8;++col16){
        float x16=v62EmitterU(panel16).x*((float(col16)+.5f)*.25f-1.f)-p.x;
        float4 r216=z216+x16*x16;
        float4 ir16=rsqrt(r216);
        float4 m16=(nz16+x16*n.x)*ir16;
        float4 vl16=(vz16+x16*v.x)*ir16;
        float4 h216=2.f*(1.f+vl16);
        float4 nh16=max(float4(0.f),(rawNV16+m16)*rsqrt(h216));
        float4 f16=1.f-.5f*sqrt(h216);
        float4 f216=f16*f16;
        float4 F16=.012f+.988f*f216*f216*f16;
        float4 d16=1.f+(a2-1.f)*nh16*nh16;
        float4 nl16=max(float4(.001f),m16);
        float4 smith16=nl16+sqrt(a2+(1.f-a2)*nl16*nl16);
        float4 E16=max(float4(0.f),m16)*ir16/r216;
        float4 S16=E16*F16/(d16*d16*smith16);
        rawE16+=E16;
        // SHADOW16
        // ACCUMULATE16
    }
}
float EScale16=12.96944123374527f/3.14159265f*area16*dy16;
float SScale16=EScale16*a2/(3.14159265f*(nv+sqrt(a2+(1.f-a2)*nv*nv)));
float3 tint16=float3(1,.985f,.96f);
unoccludedE=tint16*(EScale16*dot(rawE16,float4(1.f)));
E=tint16*(EScale16*dot(RESULT_E16,float4(1.f)));
S=tint16*(SScale16*dot(RESULT_S16,float4(1.f)));
