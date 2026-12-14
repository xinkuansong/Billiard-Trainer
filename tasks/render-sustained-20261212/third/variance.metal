// Normal footprint contribution to microfacet width. Preserve intermediate rounding.
inline float materialWidth(float3 n,float r) {
    const float3 dx=dfdx(n),dy=dfdy(n);
    half spread=min(half(.18f),half(.25f*(dot(dx,dx)+dot(dy,dy))));
    float bounded=clamp(r,.01f,1.f);
    half width=half(bounded*bounded);
    return sqrt(float(sqrt(saturate(width*width+spread))));
}
