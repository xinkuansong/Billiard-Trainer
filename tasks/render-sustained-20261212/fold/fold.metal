// Mirror the viewer, the receiver and the normal together. Both sample sets are symmetric.
float2 mirror = select(float2(1.0),float2(-1.0),v.xz < float2(0.0));
float az = clamp(atan2(abs(v.z),abs(v.x))*(16.0/3.14159265),0.0,8.0);
float polar = acos(clamp(v.y,0.0,1.0))*(32.0/3.14159265);
float2 cell = (mirror*p.xz/float2(1.27,0.635)+1.0)*float2(16.0,8.0)+0.5;
float base = min(floor(az),7.0);
float3 uv0 = float3(cell.x+33.0*base,cell.y,polar+0.5+(shadowPossible ? 17.0:0.0));
constexpr sampler tri(coord::normalized,address::clamp_to_edge,filter::linear);
float3 scale = 1.0/float3(297.0,17.0,34.0);
float4 left = clothFold.sample(tri,uv0*scale,level(0));
float4 right = clothFold.sample(tri,(uv0+float3(33.0,0.0,0.0))*scale,level(0));
float4 coeff = mix(left,right,az-base);
float red=max(0.0,dot(coeff,float4(1.0,mirror*n.xz,_surface.roughness-0.8)));
