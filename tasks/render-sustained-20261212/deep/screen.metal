#include <metal_stdlib>
using namespace metal;
struct Sample {float4 p,n,v;};
inline float4 groupSum(float4 x) {
    for(ushort i=1;i<16;i*=2) x+=simd_shuffle_xor(x,i);
    return x;
}
template <bool grad> inline float lamp(uint id,float3 p,float3 n,float3 v,float r,thread float3& gp,thread float3& gn,thread float3& gv,thread float& gr) {
    float3 src=float3((id&2)?1.27f:-1.27f,3.f,((id&4)?.635f:-.635f)+((id&1)?.3175f:-.3175f));
    float R=length(src-p);
    float3 l=(src-p)/R;
    float hv=length(l+v);
    float3 h=(l+v)/hv;
    float N=dot(n,v),M=dot(n,l),H=dot(n,h),B=dot(v,h);
    float A=r*r*r*r,D=1+(A-1)*H*H,F=.012f+.988f*powr(max(0.f,1-B),5.f);
    float q=sqrt(A+(1-A)*N*N),t=sqrt(A+(1-A)*M*M);
    float K=N+q,T=M+t;
    float w=(12.96944123374527f*6.45159980621338f/4.f/(M_PI_F*M_PI_F))*M*l.y/(R*R)*A/(D*D)*F/(K*T);
    if(grad) {
        float a=-(1+(1-A)*N/q)/K,b=1/M-(1+(1-A)*M/t)/T,d=-4*(A-1)*H/D,e=-4.94f*powr(max(0.f,1-B),4.f)/F;
        gr=w*4*r*r*r*(1/A-2*H*H/D-(1-N*N)/(2*q*K)-(1-M*M)/(2*t*T));
        gn=w*(a*v+b*l+d*h);
        float3 gh=d*n+e*v,u=(gh-h*dot(h,gh))/hv;
        gv=w*(a*n+e*h+u);
        float3 gl=b*n+u+float3(0,1,0)/l.y;
        gp=w*(2*l-gl+l*dot(l,gl))/R;
    }
    return w;
}
constant uint method [[function_constant(0)]];
kernel void rate(device const Sample *samples [[buffer(0)]],device float *out [[buffer(1)]],
                 uint id [[thread_position_in_grid]],uint lane [[thread_index_in_simdgroup]]) {
    Sample x=samples[id];
    float3 gp=0,gn=0,gv=0;
    float gr=0,w=0;
    bool enabled=x.p.w>0;
    if(method==0){
        if(!enabled){out[id]=0;return;}
        for(uint j=0;j<8;++j) w+=lamp<false>(j,x.p.xyz,x.n.xyz,x.v.xyz,x.v.w,gp,gn,gv,gr);
        out[id]=w;
        return;
    }
    float3 p=groupSum(x.p).xyz/16.f,n=normalize(groupSum(x.n).xyz);
    float4 m=groupSum(x.v);
    float3 v=normalize(m.xyz);
    float r=m.w/16.f;
    bool valid=enabled && length(x.p.xyz-p)<=.04f && length(x.n.xyz-n)<=.035f &&
               length(x.v.xyz-v)<=.05f && abs(x.v.w-r)<=.03f;
    float hits=groupSum(float4(valid?1.f:0.f)).x;
    if(method==1 || hits<16.f) {
        if(!enabled){out[id]=0;return;}
        for(uint j=0;j<8;++j) w+=lamp<false>(j,x.p.xyz,x.n.xyz,x.v.xyz,x.v.w,gp,gn,gv,gr);
        out[id]=(method==1 && hits>=16.f)?-w:w;
        return;
    }
    if((lane&15)<8){
        if(method==1)w=lamp<false>(lane&7,p,n,v,r,gp,gn,gv,gr);
        else w=lamp<true>(lane&7,p,n,v,r,gp,gn,gv,gr);
    }
    float4 a=groupSum(float4(gp,w));
    float s=a.w;
    if(method==2){
        float4 b=groupSum(float4(gn,gr)),c=groupSum(float4(gv,0));
        s+=dot(a.xyz,x.p.xyz-p)+dot(b.xyz,x.n.xyz-n)+dot(c.xyz,x.v.xyz-v)+b.w*(x.v.w-r);
    }
    out[id]=-s;
}
