"""New material experiments, frozen W harness and wave-13 motion only."""
from pathlib import Path
import re, sys
here = Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'region'))
from run13 import play13, inputs, parent, sha, once, ev, work, np, json, shutil, sealed
for f in ('PLAN.md','shading14.py'):
    shutil.copyfile(here/f,ev/('s14-'+f))
old='fc4d9e59b9114b3593dfeb3023dd525f'
assert parent == sealed(old,'W.metal')

def makefield():
    # Read polynomial coefficients from the exact archived shader.
    raw=parent[parent.index('float4 v=float4',parent.index('float3 compressed')):parent.index('return float3(1,.985f,.96f)*(dot(v.xyz')]
    c=np.array([[float(t.strip('f')) for t in a.split(',')] for a in re.findall(r'float4\(([^)]+)\)',raw)])
    assert c.shape==(10,4)
    px,pz=np.meshgrid(((np.arange(128)+.5)/128-.5)*2.54,((np.arange(64)+.5)/64-.5)*1.27)
    x,z=px**2,pz**2
    v=np.stack([np.ones_like(x),z,x,z*z,x*z,x*x,z**3,x*z*z,x*x*z,x**3],axis=-1)@c
    coeff=v[:,:,:3]*np.stack([px,np.ones_like(x),pz],axis=-1)/v[:,:,3:]
    ao=np.fromfile(work/'136-0',dtype='u1').reshape(64,128,4)
    toLinear=lambda s:np.where(s<=.04045,s/12.92,((s+.055)/1.055)**2.4)
    half=np.dstack([coeff-[0,5,0],toLinear(ao[:,:,0]/255)]).astype('<f2')
    low=coeff.min((0,1)); extent=coeff.max((0,1))-low
    v=(coeff-low)/extent
    packed=ao.copy()
    for i,j in ((0,1),(2,2),(1,3)):
        t=v[:,:,i]
        if j<3:t=np.where(t<=.0031308,12.92*t,1.055*t**(1/2.4)-.055)
        packed[:,:,j]=np.rint(255*t)
    assert np.array_equal(packed[:,:,0],ao[:,:,0]) and np.isfinite(half).all()
    half.tofile(work/'144-0');packed.tofile(work/'145-0')
    def vec(v):return 'float3('+','.join(f'{x:.10f}f' for x in v)+')'
    (ev/'field14.json').write_text(json.dumps(dict(low=low.tolist(),extent=extent.tolist(),sha=[sha(t.tobytes()) for t in (ao,half,packed)])))
    return vec(low)+' + stored.gab*'+vec(extent)

def field(w,encoding):
    # Retain analytic evaluation where clamp-to-edge cannot interpolate a cell.
    w=once(w,'float3 compressed(float3 p,float3 n) {','float3 compressed(float3 p,float3 n,float3 light) {')
    w=once(w,'    float x=p.x*p.x,z=p.z*p.z;', '''    if(all(abs(p.xz)<=float2(1.27f,.635f)-.009923f))
        return float3(1,.985f,.96f)*dot(light,n);
    float x=p.x*p.x,z=p.z*p.z;''')
    w=once(w,'ao = contactVisibility;', 'float3 light14=0;ao = contactVisibility;')
    w=once(w,'ao *= bakedRailAO.sample(railSampler, railUV).r;', '''float4 stored=bakedRailAO.sample(railSampler,railUV);
    light14='''+(encoding or 'stored.xyz+float3(0,5,0)')+''';
    ao*=stored.'''+('r;' if encoding else 'a;'))
    assert w.count('compressed(p,n)')==2
    return w.replace('compressed(p,n)','compressed(p,n,light14)')

def small(w):
    for i in range(5,16):
        b='contactBall'+str(i)
        w=once(w,f'float4 {b} = contactUniforms.contactBalls[{i}];','')
        w,count=re.subn(r'if\s*\('+b+r'\.w\s*>\s*0.0\) \{[^{}]*\}', '', w)
        assert count==3 and b not in w
    return once(w,'for(int i=0;i<16;++i) {','for(int i=0;i<5;++i) {')

def host(s):
    s=once(s,'let textures=try [142,139,136,143]', 'let textures=try [142,139,136,143,144,145]')
    s=once(s,'let ao=k==136','let ao=k==136 || k==144 || k==145')
    s=once(s,'pixelFormat:ao ? .rgba8Unorm_srgb:.rgba8Unorm','pixelFormat:k==144 ? .rgba16Float:(ao ? .rgba8Unorm_srgb:.rgba8Unorm)')
    s=once(s,'precondition(data.count==4*x*y)','let stride14=k==144 ? 8:4;precondition(data.count==stride14*x*y)')
    s=once(s,'bytesPerRow:x*4)','bytesPerRow:x*stride14)')
    s=once(s,'let pipe=pipes[current=="A" ? route(camera[1],balls):current]!', '''var selected14=current
            if current=="S" || current=="B" {
                let eligible14=balls.withUnsafeBytes { raw in raw.bindMemory(to:V.self).dropFirst(5).allSatisfy { $0.w<=0 } }
                if !eligible14 {selected14="W"}
            }
            let pipe=pipes[selected14]!''')
    return once(s,'e.setFragmentTexture(textures[2],index:2)','e.setFragmentTexture(textures[selected14=="U" ? 5 : ((selected14=="F" || selected14=="B") ? 4:2)],index:2)')

if __name__=='__main__':
    assert not np.any(inputs()[:,5:,3]>0)
    enc=makefield()
    f=field(parent,None)
    play13(dict(W=parent,L=parent,F=f,S=small(parent),U=field(parent,enc),B=small(f)),1401,host)
