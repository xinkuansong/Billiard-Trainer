#include <metal_stdlib>
using namespace metal;
// DECLARATIONS
struct ProbeInput {
    float4 pointRoughness, normal, geometryNormal, eyeDown, diffuse;
    QiuJiContactUniforms balls;
};
struct Frame { float4x4 inverseViewTransform; };
struct Surface {
    float3 position, normal, geometryNormal, diffuse, multiply, emission;
    float ambientOcclusion, roughness, metalness;
};
kernel void probe(constant ProbeInput *inputs [[buffer(0)]], device float4 *output [[buffer(1)]],
    texture2d<float> h18Table0 [[texture(0)]], texture2d<float> h18Table1 [[texture(1)]],
    texture3d<float> temporalField0 [[texture(2)]], texture3d<float> temporalField1 [[texture(3)]],
    texture2d<float> bakedRailAO [[texture(4)]], texture2d<float> bedRailVisibility [[texture(5)]],
    texture2d<float> staticGeometryAtlas [[texture(6)]], uint id [[thread_position_in_grid]]) {
    constant ProbeInput &sampleInput=inputs[id];
    constant QiuJiContactUniforms &contactUniforms=sampleInput.balls;
    float3 eye=sampleInput.eyeDown.xyz;
    float down=sampleInput.eyeDown.w, side=sqrt(1-down*down);
    float3x3 camera=float3x3(float3(1,0,0),float3(0,side,-down),float3(0,down,side));
    Frame scn_frame={float4x4(float4(camera[0],0),float4(camera[1],0),float4(camera[2],0),float4(eye,1))};
    Surface _surface;
    _surface.position=transpose(camera)*(sampleInput.pointRoughness.xyz-eye);
    _surface.normal=transpose(camera)*sampleInput.normal.xyz;
    _surface.geometryNormal=transpose(camera)*sampleInput.geometryNormal.xyz;
    _surface.roughness=sampleInput.pointRoughness.w;
    _surface.diffuse=sampleInput.diffuse.xyz;
    _surface.multiply=float3(1);
    // BODY
    output[id*2]=float4(_surface.emission.rgb,_surface.ambientOcclusion);
    output[id*2+1]=float4(float(bakedEligible),float(shadowPossible),float(clothLTCCloseView),float(any(nearLampMasks!=uint2(0))));
}
