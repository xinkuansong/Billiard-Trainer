#include <metal_stdlib>
using namespace metal;

// Coordinates in metres. Each lane represents one emitter sample in W30 order.
inline float2 interval(float3 light, float h, float z, float radius, float slope) {
    float d=dot(light,light)-(radius+slope)*(radius+slope);
    float a=d-light.x*light.x;
    float g=h*light.y+radius*(radius+slope)-light.z*z;
    float b=light.x*g;
    float c=d*(z*z+h*h-radius*radius)-g*g;
    float disc=b*b-a*c;
    float extent=sqrt(max(0.f,disc));
    return disc>=0.f ? float2(-b-extent,-b+extent)/a : float2(1.f,-1.f);
}

kernel void spans(device const float4 *balls [[buffer(0)]],
                  device uint2 *out [[buffer(1)]],
                  constant uint &first [[buffer(2)]],
                  uint group [[threadgroup_position_in_grid]],
                  uint lane [[thread_index_in_simdgroup]]) {
    uint slot=first+group/152;
    uint row=(group/2)%76, panel=group%2;
    float4 ball=balls[slot];
    bool eligible=ball.w==0.85f && abs(ball.z-0.028575f)<=1e-7f &&
        abs(ball.x)<=1.27f && abs(ball.y)<=0.635f;
    float3 lamp=float3(2.54f*((float(lane/4)+.5f)*.25f-1.f),3.f,
        .635f*((panel ? 1.f : -1.f)+(float(lane%4)+.5f)*.5f-1.f));
    float3 l=lamp-float3(ball.x,.8f+ball.z,ball.y);
    constexpr float R=.028575f,dy=.00002f;
    float k=sqrt(6.45159980621338f/(32.f*3.14159265f));
    float pad=sqrt(.004f*.004f*.5f+dy*dy)+.0001f;
    float z=(float(row)-37.5f)*.004f;
    float2 outer=interval(l,ball.z,z,R+pad+.000001f,k);
    float2 inner=interval(l,ball.z,z,R-pad-max(1.e-6f,k*(ball.z+dy+R)/(2.2f-dy)),0.f);
    uint bit=1u<<lane;
    for(uint col=0;col<76;col++){
        float x=(float(col)-37.5f)*.004f;
        bool possible=!eligible || (x>=outer.x && x<=outer.y);
        bool blocked=eligible && x>inner.x && x<inner.y;
        uint maybe=simd_sum(possible ? bit:0u);
        uint dark=simd_sum(blocked ? bit:0u);
        if(lane==0)out[((slot*76+row)*76+col)*2+panel]=uint2(maybe,dark);
    }
}
