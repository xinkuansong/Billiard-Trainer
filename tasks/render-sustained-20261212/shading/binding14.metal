{
    float3 fiber14=_surface.emission.rgb;
    float2 tilt14=fiber14.xy*2.f-1.f;
    float3 tangent14=float3(tilt14,sqrt(1.f-saturate(dot(tilt14,tilt14))));
    tangent14=mix(float3(0,0,1),tangent14,.65f);
    float3x3 basis14=float3x3(_surface.tangent,_surface.bitangent,_surface.normal);
    _surface.normal=normalize(basis14*tangent14);
    float3 dx14=dfdx(_surface.normal),dy14=dfdy(_surface.normal);
    half spread14=min(half(.18f),half(.25f*(dot(dx14,dx14)+dot(dy14,dy14))));
    float r14=clamp(fiber14.b,.01f,1.f);
    half width14=half(r14*r14);
    _surface.roughness=sqrt(float(sqrt(saturate(width14*width14+spread14))));
}
