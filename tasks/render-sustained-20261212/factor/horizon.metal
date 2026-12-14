// The clipped rectangle is evaluated as four intervals plus the cut segment.
// cos theta >= (H^2-L^2)/(H^2+L^2), L=half diagonal.
#define ANGLE(z) (((.00693922f*(z)+.43772253f)*(z)+1.7800668f)*(z)+1.5707964f) / (((.12029539f*(z)+.9053841f)*(z)+1.7698452f)*(z)+1.f)
float3 horizon(float3 p,float3 n) {
    float H=3.f-p.y;
    if(H<2.12f || H>2.30f || any(abs(p.xz)>float2(1.45f,.80f))) return v62PanelDiffuse(p,n);
    float4 x=float4(-2.54f,-2.54f,2.54f,2.54f)-p.x;
    float4 z=float4(-1.27f,1.27f,1.27f,-1.27f)-p.z;
    float4 d=n.x*x+n.z*z+n.y*H;
    bool4 above=d>=0.f;
    float4 t=d/select(float4(1.f),d-d.yzwx,above!=above.yzwx);
    float4 a=select(float4(0.f),t,!above & above.yzwx);
    float4 b=select(select(float4(0.f),t,above),float4(1.f),above.yzwx);
    float4 dx=x.yzwx-x,dz=z.yzwx-z;
    float4 ax=x+a*dx,az=z+a*dz,bx=x+b*dx,bz=z+b*dz;
    float4 inv=rsqrt((ax*ax+az*az+H*H)*(bx*bx+bz*bz+H*H));
    float4 c=(ax*bx+az*bz+H*H)*inv;
    float4 slope=dz*(H*n.x-x*n.y)+dx*(z*n.y-H*n.z);
    float sum=dot(slope*(b-a)*inv,ANGLE(c));
    float4 enter=float4(!above & above.yzwx),leave=float4(above & !above.yzwx);
    float3 start=float3(dot(bx,leave),H,dot(bz,leave));
    float3 end=float3(dot(ax,enter),H,dot(az,enter));
    float scale=rsqrt(dot(start,start)*dot(end,end));
    float u=dot(start,end)*scale;
    sum+=dot(cross(start,end),n)*scale*ANGLE(u);
    return float3(1,.985f,.96f)*(6.484720616872635f/3.14159265f)*abs(sum);
}
#undef ANGLE
