// W30 only. All four outer corners in front, both panels clear.
// Neither a material LUT nor a history buffer. Every operation uses this fragment.
inline float3 front21(float3 p,float3 n) {
    float H=3.f-p.y;
    float4 b=float4(2.54f+p.x,1.27f-p.z,2.54f-p.x,1.27f+p.z);
    float4 m=float4(-p.z,-p.x,p.z,p.x);
    float4 L=float4(1.27f,2.54f,1.27f,2.54f);
    float4 r2=H*H+b*b, r=sqrt(r2);
    float4 arc=atan2((2.f*L)*r,r2+(m-L)*(m+L));
    float4 proj=H*float4(n.x,-n.z,-n.x,n.z)+n.y*b;
    float total=.5f*abs(dot(proj/r,arc));
    return float3(1.f,.985f,.96f)*(12.96944123374527f/3.14159265f)*total;
}

// X varies by column; each four-row packet shares its X/Y contractions.
// Build the three scalar products directly. Preserve panel, X, Z order.
inline float3 lit21(float3 p,float3 n,float3 v,float nv,float a2,bool near21) {
    float H=3.f-p.y;
    float vv=dot(v,v), vn=dot(n,v);
    float viewD=nv+sqrt(a2+(1.f-a2)*nv*nv);
    float sum=0.f;
    int nx=near21?8:2, nz=near21?4:2;
    float area=v62EmitterArea(0)/float(nx*nz);
    for(int panel=0;panel<2;++panel) {
        for(int ix=0;ix<nx;++ix) {
            float x=v62EmitterU(panel).x*(2.f*(float(ix)+.5f)/float(nx)-1.f)-p.x;
            float xxH=x*x+H*H, nxH=n.x*x+n.y*H, vxH=v.x*x+v.y*H;
            for(int iz=0;iz<nz;++iz) {
                float z=(v62EmitterCenter(panel).z+v62EmitterV(panel).z*(2.f*(float(iz)+.5f)/float(nz)-1.f))-p.z;
                float rr=xxH+z*z;
                float inv=rsqrt(rr);
                float nl=(nxH+n.z*z)*inv;
                float vl=(vxH+v.z*z)*inv;
                float ih=rsqrt(1.f+vv+2.f*vl);
                float nh=max(0.f,(nl+vn)*ih),vh=max(0.f,(vl+vv)*ih);
                float denom=1.f+(a2-1.f)*nh*nh;
                float lightD=nl+sqrt(a2+(1.f-a2)*nl*nl);
                float u=1.f-vh, u2=u*u;
                float F=.012f+.988f*u2*u2*u;
                sum+=nl*inv*F/(rr*denom*denom*lightD);
            }
        }
    }
    float factor=(12.96944123374527f/3.14159265f)*area*H*a2/(3.14159265f*viewD);
    return float3(1.f,.985f,.96f)*(factor*sum);
}
