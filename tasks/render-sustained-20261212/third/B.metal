// Integrated into W30 only when the original far domain is unshadowed.
// A unit-weight cell is one of the eight original emitter samples.
inline float3 columnRule(float3 p,float3 n,float3 v,float nv,float a2,bool six){
    float3 total=float3(0);
    for(int ix=0;ix<2;ix++){
        for(int j=0;j<(six?3:4);j++){
            float t=six ? float(j-1)*sqrt(41.f/20.f) : float(j)-1.5f;
            float w=six ? (j==1 ? 64.f/41.f : 50.f/41.f):1.f;
            float3 l0=float3(ix==0 ? -1.27f:1.27f,3.f,t*.635f)-p;
            float r2=dot(l0,l0);float3 l=l0/sqrt(r2);
            float nl=max(.001f,dot(n,l));float3 h=normalize(l+v);
            float nh=max(0.f,dot(n,h)),vh=max(0.f,dot(v,h));
            float denom=nh*nh*(a2-1.f)+1.f;
            float D=a2/(3.14159265f*denom*denom);
            float G=2.f*nv/(nv+sqrt(a2+(1.f-a2)*nv*nv))*2.f*nl/(nl+sqrt(a2+(1.f-a2)*nl*nl));
            float F=.012f+.988f*pow(1.f-vh,5.f);
            float3 weighted=float3(1,.985,.96)*(12.96944123374527f/3.14159265f)*nl*l.y/r2*(6.45159980621338f/4.f);
            total+=weighted*D*G*F/(4.f*nv*nl)*w;
        }
    }
    return total;
}
