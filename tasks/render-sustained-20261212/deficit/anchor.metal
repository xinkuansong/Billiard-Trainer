kernel void anchor16(device const float* coef [[buffer(0)]],device const ushort* column [[buffer(1)]],
    device const uint* bounds [[buffer(2)]],device float* anchor [[buffer(3)]],
    constant float4& eye [[buffer(4)]],constant uint& mirror [[buffer(5)]],
    uint tid [[thread_index_in_threadgroup]],uint3 tg [[threadgroup_position_in_grid]],
    uint simdID [[simdgroup_index_in_threadgroup]],uint lane [[thread_index_in_simdgroup]]){
    threadgroup float basis[384];
    threadgroup float A[12],F[32];
    uint i=tg.x;
    int x=int(i%33)-16,z=int(i/33)-8;
    float sx=(mirror && x<0)?-1.f:1.f,sz=(mirror && z<0)?-1.f:1.f;
    uint loc=mirror ? uint(abs(z)*17+abs(x)):i;
    if(tid==0){
        float2 p=float2(x,z)*ext/float2(16,8);
        float3 v=normalize(eye.xyz-float3(p.x,.8f,p.y));
        float T[12];
        cheb15(acos(clamp(v.y,0.f,1.f))*(4.f/M_PI_F)-1.f,T);
        for(uint j=0;j<12;j++)A[j]=T[j];
        float m=length(v.xz);
        float2 s=m>1e-7f?v.xz/m*float2(sx,sz):float2(sx,0.f);
        float2 w=s;
        F[0]=1.f;
        for(uint j=1;j<16;j++){
            F[j]=w.x;F[j+15]=w.y;
            w=float2(w.x*s.x-w.y*s.y,w.x*s.y+w.y*s.x);
        }
        F[31]=w.x;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    for(uint j=tid;j<384;j+=128)basis[j]=A[j/32]*F[j%32];
    threadgroup_barrier(mem_flags::mem_threadgroup);
    for(uint k=simdID;k<20;k+=4){
        float a=0.f;
        for(uint j=bounds[k]+lane;j<bounds[k+1];j+=32)a=fma(coef[loc*bounds[20]+j],basis[column[j]],a);
        float b=simd_sum(a);
        if(lane==0){
            float signX=((1u<<k)&X_BITS)?sx:1.f;
            float signZ=((1u<<k)&Z_BITS)?sz:1.f;
            anchor[20*i+k]=b*signX*signZ;
        }
    }
}
inline float loc16(uint j,float scale,float radius,float center,float w){
    float a=-radius-center,b=radius-center;
    float t=mix(a/(1+w*abs(a)),b/(1+w*abs(b)),float(j)/scale);
    return center+t/(1-w*abs(t));
}
inline float4 interp16(device const float4 *data,uint step,float x,int n){
    uint base=uint(clamp(int(ceil(x))-3,0,n-6));
    float u=x-float(base);
    device const float4 *p=data+base*step;
    float a=u,b=u-1,c=u-2,d=u-3,e=u-4,f=u-5;
    float ab=a*b,ef=e*f,cd=c*d;
    return ((a*p[step]/24-b*p[0]/120)*ef*cd+
            (c*p[step*3]-d*p[step*2])*ab*ef/12+
            (e*p[step*5]/120-f*p[step*4]/24)*ab*cd);
}
kernel void horiz16(device const float4 *data [[buffer(0)]],device float4* out [[buffer(1)]],
    constant float4& eye [[buffer(2)]],uint i [[thread_position_in_grid]]){
    uint j=i/5;
    float x=loc16(j%65,64,ext.x,eye.x,eye.w);
    out[i]=interp16(data+(j/65)*33*5+i%5,5,(x/ext.x+1.f)*16.f,33);
}
kernel void vert16(device const float4 *data [[buffer(0)]],device float4* out [[buffer(1)]],
    constant float4& eye [[buffer(2)]],uint i [[thread_position_in_grid]]){
    float x=loc16(i%65,64,ext.x,eye.x,eye.w),z=loc16(i/65,32,ext.y,eye.z,eye.w);
    float3 delta=eye.xyz-float3(x,.8f,z);
    float scale=1.f/(1.f-eye.w+eye.w*dot(delta,delta));
    float t=(z/ext.y+1.f)*8.f;
    device const float4* p=data+(i%65)*5;
    float4 first=interp16(p,65*5,t,17);
    float a=exp(first.x)*scale;
    out[5*i]=float4(a,first.yzw*a);
    for(uint j=1;j<5;j++)out[5*i+j]=interp16(p+j,65*5,t,17)*a;
}
