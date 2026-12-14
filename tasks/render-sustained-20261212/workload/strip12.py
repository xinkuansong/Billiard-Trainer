"""One new 8-direction field for the upper cushion plane. Keep the original 8/64 field."""
from changes import sub

def generator(src):
    a=src.index('    float2 st=')
    b=src.index('    float4 v0=',a)
    body=src[:a]+'''    float fieldWeight=smoothstep(0.f,.23f,1.18f-camera.y);
    uint strip=pt.y/4u;
    bool xside=strip<2u;
    float L=xside?.685f:1.32f;
    float a=xside?camera.z:camera.x;
    float t=2.f*float(pt.x)/64.f-1.f;
    float d=t*L;
    if(camera.y<1.18f){
        float2 b=float2(-L,L)-a;
        b/=1.f+fieldWeight*abs(b);
        float u=mix(b.x,b.y,float(pt.x)/64.f);
        d=a+u/(1.f-fieldWeight*abs(u));
    }
    float width=(xside?1.27f:.635f)+.05f*float(pt.y%4u)/3.f;
    float k=(strip&1u)?width:-width;
    float3 p=float3(xside?k:d,.836594f,xside?d:k);
    float3 v=normalize(camera.xyz-p);
    const int nx=2,nz=4;
'''+src[b:].replace('uint(close)*5','10u')
    assert 'close' not in body
    return body

def extend(src):
    a=src.index('if(!diagnosticGlobalQuality &&  abs(p.y')
    b=src.index('    constexpr sampler linearField',a)
    src=src[:a]+'''bool side=abs(p.x)>=1.27f;
bool rail=!shadowPossible && abs(p.y-.836594f)<.00005f &&
          abs(p.x)<=1.32f && abs(p.z)<=.685f && (side || abs(p.z)>=.635f);
bool plane=abs(p.y-.8f)<.00002f && abs(p.x)<=1.27f && abs(p.z)<=.635f;
bool eligible=!diagnosticGlobalQuality && (plane || rail) &&
    n.y>=.985f && abs(rough-.8f)<=.05f && (1.f-n.y)+4.f*(rough-.8f)*(rough-.8f)<=.015f &&
    v.y>=.05f && nv>.001f && length(eye-p)>=(rail?.4f:.5f);
if(eligible) {
'''+src[b:]
    src=sub(src,'    if(eye.y<1.18f) {\n        \n        float2 ext=', '''    if(rail){
        float L=side?.685f:1.32f;
        float a=side?eye.z:eye.x;
        float d=side?p.z:p.x;
        float k=side?p.x:p.z;
        float t=.5f+.5f*d/L;
        if(eye.y<1.18f){
            float3 u=float3(-L,L,d)-a;
            u/=1.f+fieldWeight*abs(u);
            t=(u.z-u.x)/(u.y-u.x);
        }
        float strip=(side?0.f:2.f)+(k>0.f?1.f:0.f);
        float width=saturate((abs(k)-(side?1.27f:.635f))*20.f);
        st=(float2(64.f*saturate(t),strip*4.f+3.f*width)+.5f)/wh;
    }else if(eye.y<1.18f) {
        float2 ext=''')
    src=sub(src,'uint row=shadowPossible?5u:0u;', 'uint row=rail?10u:(shadowPossible?5u:0u);')
    return sub(src,'dp=eye-float3(p.x,.8f,p.z);','dp=eye-float3(p.x,rail?.836594f:.8f,p.z);')

def install(s,ev,keys=('H',)):
    cond=' || '.join('current=="'+k+'"' for k in keys)
    (ev/'strip.metal').write_text(generator((ev/'scaled.metal').read_text()))
    s=sub(s,'var grids=[String:MTLTexture]()','''let stripLib=try d.makeLibrary(source:String(contentsOf:ev.appendingPathComponent("strip.metal"),encoding:.utf8),options:nil)
let stripPipe=try d.makeComputePipelineState(function:stripLib.makeFunction(name:"coefficients")!)
var grids=[String:MTLTexture]()''')
    s=sub(s,'td.arrayLength=name=="J" ? 18:10','td.arrayLength=('+cond.replace('current','name')+') ? 15:10')
    mark='        c.dispatchThreads(full,threadsPerThreadgroup:square)\n    }\n    c.endEncoding()'
    return sub(s,mark,mark[:-len('    c.endEncoding()')]+'''    if '''+cond+''' {
        c.setComputePipelineState(stripPipe)
        c.dispatchThreads(MTLSize(width:65,height:16,depth:1),threadsPerThreadgroup:square)
    }
    c.endEncoding()''')
