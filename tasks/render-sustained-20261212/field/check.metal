struct Input {float4 p,n,v;};
// Independent kernels so the optimizer cannot share work between controls.
#define ROW device const Input *input [[buffer(0)]], device float4 *result [[buffer(1)]], uint i [[thread_position_in_grid]]
#define BEGIN float3 p=input[i].p.xyz, n=input[i].n.xyz
kernel void analyticLight(ROW) {
    BEGIN;
    result[i]=float4(v62PanelDiffuse(p,n),0);
}
kernel void pairedLight(ROW,texture3d<float> a [[texture(0)]], texture3d<float> b [[texture(1)]]) {
    BEGIN;
    result[i]=float4(temporalFieldDiffuse(p,n,a,b),float(temporalFieldEligible(p,n)));
}
kernel void singleLight(ROW,texture3d<float> a [[texture(0)]]) {
    BEGIN;
    result[i]=float4(controlDiffuse(p,n,a),float(temporalFieldEligible(p,n)));
}
kernel void compactLight(ROW,texture3d<float> a [[texture(0)]]) {
    BEGIN;
    result[i]=float4(mergedDiffuse(p,n,a),float(temporalFieldEligible(p,n)));
}
