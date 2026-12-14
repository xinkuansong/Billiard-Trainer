#include <metal_stdlib>
using namespace metal;
struct Cam {float4x4 view, inv, proj, vp, model, mv;};
struct V {float4 clip [[position]];float3 p,ng,t;float2 uv;float hand;};
vertex V bed(uint i [[vertex_id]],device const packed_float3* pos [[buffer(0)]],
 device const packed_float3* normal [[buffer(1)]],device const float2* uv [[buffer(2)]],
 device const float4* tangent [[buffer(3)]],constant Cam& cam [[buffer(4)]]) {
 float4 world=cam.model*float4(float3(pos[i]),1);
 if(world.y>=0.79473769664764404f-1e-5f && world.y<.8f-1e-5f)world.y+=.005262315273284912f;
 float3 ng=normalize((cam.model*float4(float3(normal[i]),0)).xyz);
 float3 t=normalize((cam.model*float4(tangent[i].xyz,0)).xyz);
 return {cam.vp*world,world.xyz,ng,t,2.f*uv[i],tangent[i].w};
}
struct QiuJiContactUniforms { float4 contactBalls[16]; };
// SOURCE
fragment float4 cloth(V vert [[stage_in]],constant Cam& cam [[buffer(0)]],
 constant QiuJiContactUniforms& contactUniforms [[buffer(1)]],constant uint& mode [[buffer(2)]],
 texture2d<float> normal [[texture(0)]],texture2d<float> roughness [[texture(1)]],
 texture2d<float> bakedRailAO [[texture(2)]]) {
 constexpr sampler s(coord::normalized,address::repeat,filter::linear,mip_filter::linear);
 float3 ng=normalize(vert.ng),t=normalize(vert.t-ng*dot(vert.t,ng));
 float3 b=cross(ng,t)*vert.hand;
 float3 nt=normal.sample(s,vert.uv).xyz*2-1;
 float3 n=mode==1 ? ng:normalize(mix(ng,t*nt.x+b*nt.y+ng*nt.z,.65f));
 float rough=mode==2 ? .8f:roughness.sample(s,vert.uv).r;
 float3 pigment=float3(.02955684,.3277781,.01444384),tint=float3(.2529501,.4919050,.2529501);
 float3 contactWorld=vert.p,eye=cam.inv[3].xyz;
 float ao;
 // BODY
 return float4(rgb,1);
}
