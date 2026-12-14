#include <metal_stdlib>
using namespace metal;
constant uint N=2145;
constant uint stride15=2176;
constant float2 ext=float2(1.27f,.635f);
inline float2 warp15(float2 a,float w){return a/(1.f+w*abs(a));}
inline float2 screen15(float2 p,float4 eye){
    float2 lo=warp15(-ext-eye.xz,eye.w),hi=warp15(ext-eye.xz,eye.w);
    return (warp15(p-eye.xz,eye.w)-lo)/(hi-lo);
}
inline void cheb15(float x,thread float *t){
    t[0]=1.f;t[1]=x;
    for(uint i=2;i<12;i++)t[i]=2.f*x*t[i-1]-t[i-2];
}
kernel void features(device float *basis [[buffer(0)]], constant float4& eye [[buffer(1)]],uint i [[thread_position_in_grid]]){
    float2 uv=float2(i%65,i/65)/float2(64,32);
    float2 t=mix(warp15(-ext-eye.xz,eye.w),warp15(ext-eye.xz,eye.w),uv);
    float2 p=eye.xz+t/(1-eye.w*abs(t));
    float3 delta=eye.xyz-float3(p.x,.8f,p.y);
    float3 v=normalize(delta);
    float X[12],Z[12],A[12],F[32];
    cheb15(p.x/ext.x,X);cheb15(p.y/ext.y,Z);
    cheb15(acos(clamp(v.y,0.f,1.f))*(4.f/M_PI_F)-1.f,A);
    float f=atan2(v.z,v.x);
    F[0]=1.f;
    for(uint a=1;a<16;a++){F[a]=cos(a*f);F[15+a]=sin(a*f);}
    F[31]=cos(16.f*f);
    for(uint a=0;a<96;a++)basis[a*stride15+i]=X[a/8]*Z[a%8];
    for(uint a=0;a<384;a++)basis[(a+96)*stride15+i]=A[a/32]*F[a%32];
    basis[480*stride15+i]=1.f/(1.f-eye.w+eye.w*dot(delta,delta));
}
kernel void multiply15(device const float* basis [[buffer(0)]],device const float* val [[buffer(1)]],
    device const ushort* idx [[buffer(2)]],device const ushort2* rows [[buffer(3)]],
    device const ushort *ranges [[buffer(4)]],device float* result [[buffer(5)]],
    uint2 gid [[thread_position_in_grid]]){
    uint i=gid.x,k=gid.y;
    float total=0;
    for(uint r=ranges[k];r<ranges[k+1];++r){
        ushort2 row=rows[r];
        uint first=r?rows[r-1].y:0;
        float sum=0;
        for(uint j=first;j<row.y;++j) sum=fma(val[j],basis[(96+uint(idx[j]))*stride15+i],sum);
        total=fma(sum,basis[uint(row.x)*stride15+i],total);
    }
    result[i*20+k]=total;
}
kernel void normalize15(device const float* basis [[buffer(0)]],device float *result [[buffer(1)]],uint i [[thread_position_in_grid]]){
    float a=exp(result[i*20])*basis[480*stride15+i];
    result[i*20]=a;
    for(uint k=1;k<20;k++)result[i*20+k]*=a;
}
kernel void balance15(device const float4* data [[buffer(0)]],texture2d_array<half,access::write> grid [[texture(0)]],uint i [[thread_position_in_grid]]){
    uint2 xy=uint2(i%65,i/65);
    uint x=clamp(xy.x,1u,63u)+xy.y*65,y=xy.x+65*clamp(xy.y,1u,31u);
    for(uint k=0;k<5;k++){
        float4 a=data[5*i+k];
        a-=(data[5*(x-1)+k]-2*data[5*x+k]+data[5*(x+1)+k])/16;
        a-=(data[5*(y-65)+k]-2*data[5*y+k]+data[5*(y+65)+k])/16;
        grid.write(half4(a),xy,k);
    }
}
kernel void read15(device const float* data [[buffer(0)]],constant float4 &eye [[buffer(1)]],device float* answer [[buffer(2)]],
           texture2d_array<half> grid [[texture(0)]],uint i [[thread_position_in_grid]]){
    device const float* q=data+i*10;
    float3 p=float3(q[0],q[1],q[2]);
    float x=q[3]/.17f,z=q[5]/.17f,r=(q[9]-.8f)/.05f;
    float4 a[5]={float4(1,x,z,r),float4(x*x,x*z,x*r,z*z),float4(z*r,r*r,x*x*x,x*x*z),
                 float4(x*x*r,x*z*z,x*z*r,x*r*r),float4(z*z*z,z*z*r,z*r*r,r*r*r)};
    constexpr sampler s(coord::normalized,address::clamp_to_edge,filter::linear);
    float2 uv=(screen15(p.xz,eye)*float2(64,32)+.5f)/float2(65,33);
    float t=0;
    for(uint k=0;k<5;k++) t+=dot(float4(grid.sample(s,uv,k,level(0.f))),a[k]);
    answer[i]=1.f/(64.f*t*(1.f-eye.w+eye.w*dot(eye.xyz-p,eye.xyz-p)));
}
