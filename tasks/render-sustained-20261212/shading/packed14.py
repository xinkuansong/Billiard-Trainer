"""Isolate fetch cost after matching the captured RG reconstruction."""
from shading14 import *

def streams(name):
    x=inputs()
    y=np.zeros_like(x)
    y[:,[0,3,7,11,15]]=x[:,:5]
    assert np.array_equal(x[x[:,:,3]>0],y[y[:,:,3]>0])
    (ev/'frames.bin').write_bytes(y.tobytes())
    return sha(y.tobytes())

def variant(merged):
    w=parent
    if not merged:
        w=once(w,'texture2d<float> normal [[texture(0)]],','texture2d<float> normal [[texture(0)]],texture2d<float> widthMap [[texture(1)]],')
    w=once(w,'float3 nt=value.xyz*2-1;', '''float2 slopes=value.rg*2.f-1.f;
 float3 nt=float3(slopes,sqrt(1.f-saturate(dot(slopes,slopes))));''')
    return once(w,'float rough=value.a;', 'float rough='+('value.b;' if merged else 'widthMap.sample(aniso5,vert.uv).r;'))

def host14(s):
    s=once(s,'let textures=try [142,139,136,143]', 'let textures=try [142,139,136,144]')
    s=once(s,'let pipe=pipes[current=="A" ? route(camera[1],balls):current]!', '''var key14=current
            var payload14=SIMD64<Float>(repeating:0)
            var compact14=current=="S" || current=="B" || current=="Q"
            if compact14 {
                compact14=balls.withUnsafeBytes { data -> Bool in
                    let src=data.bindMemory(to:V.self)
                    var used=0
                    for b in src {
                        guard b.w.isFinite else {return false}
                        if b.w<=0 {continue}
                        if used>=5 {return false}
                        payload14[used*4]=b.x;payload14[used*4+1]=b.y
                        payload14[used*4+2]=b.z;payload14[used*4+3]=b.w
                        used+=1
                    }
                    return true
                }
                if !compact14 {key14="W"}
            }
            let pipe=pipes[key14]!''')
    s=once(s,'let merged=true','let merged=key14=="P" || key14=="B" || key14=="Q"')
    mark='balls.withUnsafeBytes{e.setFragmentBytes($0.baseAddress!,length:256,index:1)}'
    return once(s,mark,'''if compact14 {e.setFragmentBytes(&payload14,length:256,index:1)}
            else {'''+mark+'}')

if __name__=='__main__':
    shutil.copyfile(here/'packed14.py',ev/'s14-packed14.py')
    for i in range(12):
        n=np.fromfile(work/f'143-{i}',dtype='u1').reshape(-1,4)
        n[:,2]=n[:,3]
        n[:,3]=255
        n.tofile(work/f'144-{i}')
    w=variant(False)
    p=variant(True)
    b=small(p)
    assert sha(np.fromfile(work/'136-0','u1').reshape(-1,4)[:,0].tobytes())==json.loads((here/'material14.json').read_bytes())['ao']['shaRed']
    q=once(b,'ao *= bakedRailAO.sample(railSampler, railUV).r;','''if(any(railUV<float2(9.f/128,11.f/64)) || any(railUV>float2(120.f/128,59.f/64)))
        ao *= bakedRailAO.sample(railSampler, railUV,level(0)).r;''')
    play13(dict(W=w,L=w,P=p,S=small(w),B=b,Q=q),1402,host14,streams)
