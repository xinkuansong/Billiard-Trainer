// The two lights have identical area, spectrum and gain. L is incident on a 2 by 4 grid.
float4 zz15=float4(-.9525f,-.3175f,.3175f,.9525f)-p.z;
float dy15=3.f-p.y;
float4 dz215=zz15*zz15+dy15*dy15;
float4 nz15=zz15*n.z+dy15*n.y;
float4 vz15=zz15*v.z+dy15*v.y;
float vn15=dot(v,n);
float4 sum15=0;
for(int col15=0;col15<2;col15++){
    float dx15=(col15==0 ? -1.27f : 1.27f)-p.x;
    float4 r215=dz215+dx15*dx15;
    float4 ir15=rsqrt(r215);
    float4 nl15=(nz15+dx15*n.x)*ir15;
    float4 vl15=(vz15+dx15*v.x)*ir15;
    float4 h215=2.f*(1.f+vl15);
    float4 nh15=max(float4(0.f),(vn15+nl15)*rsqrt(h215));
    float4 f15=1.f-.5f*sqrt(h215);
    float4 f215=f15*f15;
    float4 fresnel15=.012f+.988f*f215*f215*f15;
    float4 d15=1.f+(a2-1.f)*nh15*nh15;
    float4 smith15=nl15+sqrt(a2+(1.f-a2)*nl15*nl15);
    sum15+=nl15*ir15*fresnel15/(r215*d15*d15*smith15);
}
float const15=(12.96944123374527f/3.14159265f)*(6.45159980621338f/4.f)*dy15*a2/
              (3.14159265f*(nv+sqrt(a2+(1.f-a2)*nv*nv)));
S=float3(1.f,.985f,.96f)*(const15*dot(sum15,float4(1.f)));
E=float3(1.f);
unoccludedE=float3(1.f);
