"""Moving low-eye synthetic cue. Full measured surface body on Metal, no performance claim."""
from finish import *
import numpy as np,textwrap
def surface():
    swift=Path('CuePhys/Core/Scene/MobileReferenceLighting.swift').read_text()
    w=codes()['N']
    geo=w[w.index('float3 v62EmitterCenter'):w.index('float v62RectIrradiance')]
    def block(name):
        s=swift.split('private static let '+name+' =',1)[1].split('"""',2)[1]
        return textwrap.dedent(s).strip().replace('{{PANEL_COUNT}}','2').replace('{{RADIANCE}}','12.96944123374527')
    orig=geo+block('analyticDiffuseIntegral')+'\n'+block('satinShader')
    mat=json.loads(sealed('Lamps/first-inventory.json',verified))
    assert {digest(orig.encode())}=={r['source']for r in mat['materials'] if r['cue'] and r['name']!='copp'}
    join=once(orig,'float3 c=v62EmitterCenter(panel)-p,u=v62EmitterU(panel),w=v62EmitterV(panel);',
              'float3 c=(v62EmitterCenter(0)+v62EmitterCenter(1))*0.5-p,u=v62EmitterU(0),w=v62EmitterV(0)*2.0;')
    join=once(join,'for(int i=0;i<2;++i) total+=v62RectIrradiance(p,n,i)*v62EmitterGain(i);','total=v62RectIrradiance(p,n,0)*v62EmitterGain(0);')
    quick=once(join,'float3 clipped[8];int count=0;',codes()['fast']+'\nfloat3 clipped[8];int count=0;')
    return {'A':orig,'J':join,'Y':quick}
def kernel(shader):
    prefix,body=shader.split('#pragma body')
    body=body[body.index('float nv='):].replace('_surface.roughness','roughIn').replace('_surface.diffuse.rgb','rgb')
    return '#include <metal_stdlib>\nusing namespace metal;\n'+prefix+'''
kernel void irradiance(const device float4 *q [[buffer(0)]],device float4 *out [[buffer(1)]],uint i [[thread_position_in_grid]]) {
    float3 p=q[4*i].xyz,n=normalize(q[4*i+1].xyz),v=normalize(q[4*i+2].xyz-p);
    float roughIn=q[4*i].w;
    float3 rgb=q[4*i+3].xyz;
'''+body+'''
    float peak=max(rgb.x,max(rgb.y,rgb.z));
    float head=0.0717734625f;
    if(peak>1.f) rgb*=(1.f+head*(1.f-exp(-(peak-1.f)/head)))/peak;
    out[i]=float4(rgb,peak);
}
'''
def inputs():
    # 128 directions x 48 axial positions x 64 radial normals, eye moves independently.
    a,t,r=np.indices((128,48,64)).reshape(3,-1)
    u=np.zeros((len(a),4,4),'f')
    def vec(*v):return np.column_stack(np.broadcast_arrays(*v))
    theta=a*np.pi/64
    lift=(a%8)*.015
    axis=vec(np.cos(theta)*np.cos(lift),np.sin(lift),np.sin(theta)*np.cos(lift))
    side=vec(-np.sin(theta),0,np.cos(theta))
    up=np.cross(side,axis)
    phi=r[:,None]*np.pi/32
    n=up*np.cos(phi)+side*np.sin(phi)
    center=vec(.25*np.sin(2*theta),.828575,.20*np.cos(3*theta))
    u[:,0,:3]=center+(t[:,None]/47*1.42)*axis+.0065*n
    u[:,0,3]=np.where(t==0,.85,.48)
    u[:,1,:3]=n
    u[:,2,:3]=center+axis*1.53+up*(.03+.24*(a%17)[:,None]/16)+side*np.sin(theta)[:,None]*.12
    u[:,3,:3]=np.array([[.64,.45,.29],[.014,.018,.012],[.95,.91,.88],[.17,.23,.32]])[(a+t)%4]
    return u
if __name__=='__main__':
    work=Path(os.environ['QIUJI_TEST_WORK'])
    ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
    shutil.copyfile(__file__,ev/'sweep.py')
    u=inputs()
    u.tofile(work/'fixed.bin')
    s=(folder.parent/'contour/check.swift').read_text().replace('["W","M","T","P"]','["A","J","Y"]').replace('count/32','count/64').replace('count==32*n','count==64*n').replace('length:4*n','length:16*n').replace('count:n*4','count:n*16')
    (ev/'sweep.swift').write_text(s)
    shaders=surface()
    for k,v in shaders.items():(ev/(k+'.metal')).write_text(kernel(v))
    subprocess.run(['xcrun','swift',ev/'sweep.swift',ev,work],check=True)
    out=dict(surface={k:digest(v.encode())for k,v in shaders.items()},count=len(u),inputs=digest(u.tobytes()))
    for mode in ['safe','fast']:
        out[mode]={}
        def get(k):
            r=np.fromfile(work/(k+'-'+mode+'.f32'),'f').reshape(-1,4)
            assert np.isfinite(r).all() and len(r)==len(u)
            return r
        ref=get('A')
        def srgb(v):return np.rint(np.clip(np.where(v<=.0031308,12.92*v,1.055*v**(1/2.4)-.055),0,1)*255)
        for k in ['J','Y']:
            b=get(k)
            d=np.abs(b-ref)
            rgb=d[:,:3].max(1)
            c=np.abs(srgb(b[:,:3])-srgb(ref[:,:3])).max(1)
            out[mode][k]=dict(peakBefore=float(d[:,3].max()),peakAfter=float(rgb.max()),p99=float(np.percentile(rgb,99)),
                proxyChanged=int((c>0).sum()),proxyPeak=int(c.max()),aboveOne=int((ref[:,3]>1).sum()))
    print(out)
    (ev/'sweep.json').write_text(json.dumps(out,indent=1)+'\n')
