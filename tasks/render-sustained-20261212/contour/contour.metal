// Research only. Endpoints passed to edge functions must be unit directions.
inline float rimEdge(float3 a, float3 b, float3 n) {
    float3 v=cross(a,b);
    float s=length(v);
    if(s<=1e-7) return 0.0;
    float d=dot(a,b);
    return atan2(s,d)*dot(v,n)/s;
}
inline float rimPart(float3 a, float3 b, float da, float db, float3 n,
                     thread float3 &enter, thread float3 &leave) {
    if(da<0.0 && db<0.0) return 0.0;
    if((da>=0.0)!=(db>=0.0)) {
        float3 hit=normalize(a+(b-a)*(da/(da-db)));
        if(da<0.0) {
            enter=hit;
            return rimEdge(hit,normalize(b),n);
        }
        leave=hit;
        return rimEdge(normalize(a),hit,n);
    }
    return rimEdge(normalize(a),normalize(b),n);
}
float3 v62PanelDiffuse(float3 p, float3 n) {
    float3 c=float3(0.0,3.0,0.0)-p;
    if(c.y<=0.0) return float3(0.0);
    float3 u=v62EmitterU(0),w=2.0*v62EmitterV(0);
    float3 a=c-u-w,b=c-u+w,d=c+u+w,e=c+u-w;
    float4 h=float4(dot(a,n),dot(b,n),dot(d,n),dot(e,n));
    float sum=0.0;
    if(all(h>=0.0)) {
        a=normalize(a); b=normalize(b); d=normalize(d); e=normalize(e);
        sum=rimEdge(a,b,n)+rimEdge(b,d,n)+rimEdge(d,e,n)+rimEdge(e,a,n);
    } else if(any(h>=0.0)) {
        float3 enter=0.0,leave=0.0;
        sum+=rimPart(a,b,h.x,h.y,n,enter,leave);
        sum+=rimPart(b,d,h.y,h.z,n,enter,leave);
        sum+=rimPart(d,e,h.z,h.w,n,enter,leave);
        sum+=rimPart(e,a,h.w,h.x,n,enter,leave);
        sum+=rimEdge(leave,enter,n);
    }
    return float3(1,0.985,0.96)*(12.96944123374527/3.14159265)*(0.5*abs(sum));
}
