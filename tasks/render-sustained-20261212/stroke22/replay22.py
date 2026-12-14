"""Read W66's will events. Generate one candidate from the frozen Mac program; no render/device."""
import json,sys,hashlib,tempfile,subprocess,struct
from pathlib import Path
import numpy as np
if not __debug__: raise RuntimeError('assertions required')
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'rack20'))
import prepare20 as host
once=host.once
sha=host.digest
read=lambda p:json.loads(p.read_bytes())
native=Path('output/performance-daily-wave66-20261214/device/shot')
mac='af8da5162d8f4cd5a115c3e91f553edc'
phone='1543aab53b734b9cb1cdc7a32e6aecac'
def matrix(bits):return np.array(bits,'<u4').view('<f4').reshape(4,4).T.astype(float)
def replay():
    hashes={name:sha((native/name).read_bytes()) for name in ('block.json','state.json')}
    assert hashes=={'block.json':'52ce36245788dd80284e5e0cd06d247cd0b85cac3b8fb7b7399f6196fb3110e3',
                    'state.json':'7956f4a835972a9a35be54dd86c1003430606b5fe84aeb4d0b3715cd55c40a85'}
    b,s=read(native/'block.json'),read(native/'state.json')
    assert s['native']=='LayoutAwareSceneView' and s['status']=='done' and s['rate']==30 and s['maxRate']==60 and s['msaa'] and s['size']==[1640,2360]
    assert len(s['lights'])==2 and all(l['kind']=='area' and not l['shadow'] and not l['hidden'] for l in s['lights'])
    assert 'effective: true' in s['lightState'] and 'capacity: 16' in s['lightState']
    assert s['children']==['cueStickModel'] and s['next']['fov']==s['solved']['fov']
    assert s['cameraFOV']==struct.unpack('<d',struct.pack('<Q',s['solved']['fov']))[0]
    a,c,t,z=[x['t'] for x in b['inputs']]
    assert [e['action'] for e in b['inputs']]==['strike','contact','stop','toThird']
    w=sorted([e for e in b['events'] if e['event']=='will'],key=lambda e:e['start'])
    base=w[0]
    before=[i for i,e in enumerate(w) if a<=e['start']<c]
    assert before==list(range(43)) and len(set(tuple(w[i]['poses'][17]) for i in before))==35
    assert all(not w[i]['hidden'] and w[i]['p']==base['p'] and w[i]['poses'][:17]==base['poses'][:17] for i in before)
    assert c<=w[43]['start'] and w[43]['poses'][:16]==base['poses'][:16] and w[43]['p']==base['p']
    moved=next(i for i in range(43,len(w)) if w[i]['poses'][:16]!=base['poses'][:16])
    turn=next(i for i in range(43,len(w)) if w[i]['p']!=base['p'])
    keys=s['keys65']
    assert keys==sorted(['_'+str(i) for i in range(1,16)]+['cueBall'])
    def item(i):
        e=w[i];poses=e['poses']
        assert len(poses)==18 and all(len(u)==16 for u in poses)
        slots=[]
        for bits in poses[:16]:
            x,y,v=matrix(bits)[:3,3]
            assert abs(y-.828575)<1e-6
            slots.append([x,v,max(float(np.float32(.028575)),y-float(np.float32(.8))),float(np.float32(.85))])
        return dict(index=i,dt=e['start']-c,cam=e['p'],nodes=poses,hidden=e['hidden'],slots=slots)
    frames=[item(i) for i in before+[43,moved,turn]]
    peak=int(np.argmax([np.linalg.norm((matrix(f['nodes'][17])-matrix(base['poses'][17]))[:3,3]) for f in frames[:43]]))
    assert 0<peak<42
    data=frames[0]
    pixels={}
    f=1180/np.tan(np.deg2rad(s['cameraFOV']/2))
    for key,bits in zip(keys,base['poses'][:16]):
        X,Y,Z,_=np.linalg.solve(matrix(base['p']),matrix(bits)[:,3])
        u,v=820-f*X/Z,1180+f*Y/Z
        if 4<u<1636 and 4<v<2356:pixels[key]=[u,v]
    assert len(pixels)>8
    return dict(keys=keys,bits=dict(zip(keys+['cueStick.rootNode','cueStickModel'],base['poses'],strict=True)),
        slots={'full':data['slots']},frames=frames,peak=peak,camera=base['p'],fov=s['cameraFOV'],
        pixels=pixels,source=hashes['block.json'],inputSHA=hashes,lights=s['lights'])

def programs():
    src=host.sealed('base-time/W30-W.surface',mac).decode()
    assert sha(src.encode())==read(here.parent/'rack20/prepared20.json')['shaderSHA256']['N']
    assert src==json.loads(host.sealed('ResponseProbe.bin',phone))['shaders']['N']
    cand=host.sealed('base-time/W30-C.surface',mac).decode()
    cond='abs(contactWorld.y-.8f)<.00002f && abs(contactWorld.x)<1.18f && abs(contactWorld.z)<.55f'
    # A rejected coordinate must never be converted to uint or sampled. Conservative in-bounds interior.
    start=cand.index('float2 uvHold=')
    end=cand.index('    _surface.emission.a=0.625f;',start)
    cand=cand[:start]+'''float4 cachedHold=float4(0.f);
if('''+cond+''' && cHold.w>0.f && all(isfinite(cHold))) {
    float2 dims22=float2(heldLight.get_width(),heldLight.get_height());
    float2 uvHold=(cHold.xy/cHold.w*float2(.5f,-.5f)+.5f)*dims22;
    if(all(uvHold>=float2(0.f)) && all(uvHold<dims22)) {
        cachedHold=heldLight.read(uint2(uvHold));
    }
}
if(cachedHold.w==.625f) {
'''+cand[end:]
    i=src.index('float3 p=contactWorld;')
    j=src.index('_surface.diffuse.rgb=float3(0.0);',i)
    assert src[i:j] in cand and cand.endswith(src[j:])
    assert cand.count('heldLight.read(')==1 and cand.count('cachedHold.w==.625f')==1
    return dict(N=src,P=src,C=cand,M=once(cand,'_surface.emission.rgb=cachedHold.rgb;',
                                      '_surface.emission.rgb=float3(8.f,0.f,8.f);'))

def syntax():
    code=programs()['C']
    decl=code[code.index('float3 v62EmitterCenter'):code.index('#pragma body')]
    body=code.split('#pragma body')[1]
    src='''#include <metal_stdlib>
using namespace metal;
struct QiuJiContactUniforms{float4 contactBalls[16];};
struct Frame22{float4x4 inverseViewTransform,projectionTransform;};
struct Surface22{float3 position,normal,geometryNormal;float4 diffuse,multiply,emission;float metalness,ambientOcclusion,roughness;};
'''+decl+'''
fragment float4 f22(constant QiuJiContactUniforms &contactUniforms [[buffer(0)]],
constant Frame22 &scn_frame [[buffer(1)]],texture2d<float> bakedRailAO [[texture(0)]],texture2d<float> heldLight [[texture(1)]]){
Surface22 _surface={};
'''+body+'''
float4 result=_surface.emission;
if(_surface.emission.a==0.625f) result.rgb=_surface.emission.rgb;
return result;}
'''
    with tempfile.TemporaryDirectory(dir=here) as tmp:
        f=Path(tmp)/'probe.metal'
        f.write_text(src)
        subprocess.run(['xcrun','-sdk','iphoneos','metal','-fsyntax-only','-fmodules-cache-path='+tmp,str(f)],check=True)
if __name__=='__main__':
    d=replay()
    print(d['peak'],[(f['index'],f['dt']) for f in d['frames'][42:]])
    syntax()
