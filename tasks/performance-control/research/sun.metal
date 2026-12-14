// Both panels face the entire receiver lobe. Use the same filtered visibility
// for the original 64 directions. The normalization stays inside this branch.
float Hc=3.f-p.y;
float vvc=dot(v,v);
float viewDc=nv+sqrt(a2+(1.f-a2)*nv*nv);
float fullC=0.f, litC=0.f, specC=0.f;
float cellArea=v62EmitterArea(0)/32.f;
float lightCellRadius=sqrt(cellArea/3.14159265);
float4 shadowBall=contactUniforms.contactBalls[ctz(shadowMask)];
float3 center=float3(shadowBall.x,0.8+shadowBall.z,shadowBall.y);
float3 toCenter=center-p;
for(int panel=0; panel<2; ++panel) {
    for(int ix=0; ix<8; ++ix) {
        float x=v62EmitterU(panel).x*(2.f*(float(ix)+.5f)/8.f-1.f)-p.x;
        float nxH=n.x*x+n.y*Hc, vxH=v.x*x+v.y*Hc;
        for(int iz=0; iz<4; ++iz) {
            float z=(v62EmitterCenter(panel).z+v62EmitterV(panel).z*(2.f*(float(iz)+.5f)/4.f-1.f))-p.z;
            float3 delta=float3(x,Hc,z);
            float r2=dot(delta,delta);float3 l=delta/sqrt(r2);
            float visibility=1.f;
            // VISIBILITY
            float inv=rsqrt(r2);
            float nl=(nxH+n.z*z)*inv;
            float vl=(vxH+v.z*z)*inv;
            float ih=rsqrt(1.f+vvc+2.f*vl);
            float nh=max(0.f,(nl+vn21)*ih),vh=max(0.f,(vl+vvc)*ih);
            float denom=1.f+(a2-1.f)*nh*nh;
            float lightD=nl+sqrt(a2+(1.f-a2)*nl*nl);
            float u=1.f-vh, u2=u*u;
            float F=.012f+.988f*u2*u2*u;
            float weight=nl*inv/r2;
            fullC+=weight;
            litC+=weight*visibility;
            specC+=weight*visibility*F/(denom*denom*lightD);
        }
    }
}
E=front21(p,n)*(litC/fullC);
float factorC=(12.96944123374527f/3.14159265f)*cellArea*Hc*a2/(3.14159265f*viewDc);
S=float3(1.f,.985f,.96f)*(factorC*specC);
