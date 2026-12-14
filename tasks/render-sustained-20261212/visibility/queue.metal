#include <metal_stdlib>
using namespace metal;
// Bounds of the two neighbouring intervals that can address a bilinear node.
inline float2 node(float2 q,float4 eye) {
    float2 e=float2(1.27f,.635f),t=q/float2(64,32);
    if(eye.y>=1.18f) return mix(-e,e,t);
    float w=smoothstep(0.f,.23f,1.18f-eye.y);
    float2 a=-e-eye.xz,b=e-eye.xz;
    float2 r=mix(a/(1+w*abs(a)),b/(1+w*abs(b)),t);
    return eye.xz+r/(1-w*abs(r));
}
inline bool required(uint id,float4 eye,constant float4* balls) {
    float2 q=float2(id%65,id/65);
    float2 lo=node(max(q-1,0.f),eye),hi=node(min(q+1,float2(64,32)),eye);
    for(int i=0;i<16;++i) {
        float4 b=balls[i];
        if(b.w<=0) continue;
        float top=b.z+.028575f;
        float r=.028575f+top/max(.01f,2.2f-top)*(length(b.xy)+3.0931346330254206f);
        float2 d=clamp(b.xy,lo,hi)-b.xy;
        r=abs(r)+.00005f;
        if(top>=2.2f || dot(d,d)<=r*r) return true;
    }
    return false;
}
// Exactly one threadgroup. No previous-frame counters and no CPU readback.
kernel void collect(constant float4& eye [[buffer(0)]],constant float4* balls [[buffer(1)]],
                    device ushort* list [[buffer(2)]],uint j [[thread_index_in_threadgroup]]) {
    threadgroup atomic_uint count;
    if(!j) atomic_store_explicit(&count,0u,memory_order_relaxed);
    threadgroup_barrier(mem_flags::mem_threadgroup);
    for(uint id=j;id<2145;id+=256) {
        if(required(id,eye,balls))
            list[1+atomic_fetch_add_explicit(&count,1u,memory_order_relaxed)]=ushort(id);
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if(!j) list[0]=ushort(atomic_load_explicit(&count,memory_order_relaxed));
}
kernel void poison(texture2d_array<float,access::write> table [[texture(0)]],
                   constant float4& eye [[buffer(0)]], uint3 pt [[thread_position_in_grid]]) {
    for(uint k=5;k<10;k++) table.write(float4(eye.w*128.f),pt.xy,k);
}
