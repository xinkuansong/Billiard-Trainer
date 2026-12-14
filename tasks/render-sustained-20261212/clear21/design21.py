"""Build and validate one W30-specific exact-in-real-arithmetic candidate."""
from pathlib import Path
import hashlib,sys,json,subprocess,tempfile
import numpy as np
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'rack20'))
import prepare20 as ref
sha=ref.digest
read=lambda p:json.loads(p.read_bytes())
base=Path('output/local-test-runs/1543aab53b734b9cb1cdc7a32e6aecac')
def verified(name):
    b=(base/'evidence'/name).read_bytes()
    assert sha(b)==read(base/'run.json')['evidence_sha256'][name]
    return b
gate='''!diagnosticGlobalQuality && abs(p.x)<=2.54f && abs(p.z)<=1.27f &&
    p.y>=0.f && p.y<=.9f && v.y>=0.f && vn21>=0.f && a2>=.0625f && a2<=1.f &&
    n.y*(3.f-p.y)-n.x*p.x-n.z*p.z-2.54f*abs(n.x)-1.27f*abs(n.z)>.05f'''
def programs():
    a=json.loads(verified('ResponseProbe.bin'))['shaders']['N']
    assert sha(a.encode())==read(here.parent/'rack20/prepared20.json')['shaderSHA256']['N']
    i=a.index('for(int panel=0;panel<2;++panel) {\n // 64 samples')
    j=a.index('// v64ClothNap',i)
    lib=(here/'direct21.metal').read_text()
    line='float vn21=dot(n,v);\nbool clear21='+gate+';\n'
    t=a[:i].replace('#pragma body',lib+'\n#pragma body')+line
    b=t+'if(clear21){E=front21(p,n);S=lit21(p,n,v,nv,a2,shadowPossible);}\nelse {\n'+a[i:j]+'}\n'+a[j:]
    m=b+'\nif(clear21){_surface.emission.rgb=shadowPossible?float3(8.f,0.f,8.f):float3(0.f,8.f,0.f);}\n'
    assert b.count(a[i:j])==1 and b.endswith(a[j:]) and b.count('{')==b.count('}')
    return dict(N=a,B=b,M=m)

def fixtures():
    rec,template=ref.sample()
    device=Path('output/performance-daily-wave65-20261214/rack/device/A')
    b=read(device/'block.json')
    s=read(device/'state.json')
    assert s['solved']['fov']==s['next']['fov'] and s['keys65']==template['keys']
    ev=sorted(b['events'],key=lambda a:a['id'])
    g,w,d,y=[[a for a in ev if a['event']==e] for e in ('get','will','did','shown')]
    shown={q['id']:q['time'] for q in y}
    cmd={e['drawable']:e for e in ev if e['event']=='gpu53'}
    _,contact,stop,turn=[r['t'] for r in b['inputs']]
    def valid(i):
        c=cmd[g[i]['drawable']]
        return (g[i]['time']<=c['encode']<=w[i]['start']<=d[i]['start']<=c['submit']
                and 0<c['gpuEnd']<=shown[g[i]['id']] and w[i]['p']==d[i]['p'] and c['ok'])
    start=next(i for i in range(1,len(w)-7) if w[i]['start']>=turn
               and all(valid(j) and w[j]['p']!=w[j-1]['p'] for j in range(i,i+8)))
    frames={}
    for mode,index in [('roll',51),('turn',start)]:
        items=[]
        for i in range(index,index+8):
            assert valid(i)
            if mode=='roll':
                assert contact<w[i]['start']<shown[g[i]['id']]<stop and w[i]['p']==template['camera']
                assert w[i]['poses65'][:16]!=w[i-1]['poses65'][:16]
            q=w[i]
            keys=template['keys']
            poses=dict(zip(keys+['cueStick.rootNode'],q['poses65'],strict=True))
            world=lambda a:np.array(a,dtype='<u4').view('<f4').reshape(4,4).T.astype(float)
            mat=world(q['p'])
            assert np.max(abs(mat[:3,:3].T@mat[:3,:3]-np.eye(3)))<1e-5
            pixels={}
            slots=[]
            for key in keys:
                pos=world(poses[key])[:,3]
                assert abs(pos[1]-.828575)<1e-6
                slots.append([pos[0],pos[2],max(float(np.float32(.028575)),pos[1]-float(np.float32(.8))),float(np.float32(.85))])
                X,Y,Z,_=np.linalg.solve(mat,pos)
                f=1180/np.tan(np.deg2rad(template['fov']/2))
                assert Z<0
                u,v=820-f*X/Z,1180+f*Y/Z
                if 1<u<1639 and 1<v<2359:pixels[key]=[u,v]
            assert len(pixels)>=4
            items.append(dict(id=g[i]['id'],index=i,will=q['start'],shown=shown[g[i]['id']],pixels=pixels,
                              camera=q['p'],bits=poses,values=slots))
        frames[mode]=items
    assert frames['roll'][0]['values']==template['slots']['full']
    return template,frames
def syntax():
    # Verify the entire modifier body under MSL, using dummy SceneKit surface fields.
    code=programs()['B']
    decl=code[code.index('float3 v62EmitterCenter'):code.index('#pragma body')]
    body=code.split('#pragma body')[1]
    stub='''#include <metal_stdlib>
using namespace metal;
struct QiuJiContactUniforms{float4 contactBalls[16];};
struct Frame21{float4x4 inverseViewTransform;};
struct Surface21{float3 position,normal,geometryNormal; float4 diffuse,multiply,emission; float metalness,ambientOcclusion,roughness;};
'''
    code=stub+decl+'''\nfragment float4 frag21(constant QiuJiContactUniforms &contactUniforms [[buffer(0)]],
constant Frame21 &scn_frame [[buffer(1)]], texture2d<float> bakedRailAO [[texture(0)]]){
Surface21 _surface={};
'''+body+'\nreturn _surface.emission; }\n'
    with tempfile.TemporaryDirectory(dir=here) as cache:
        path=Path(cache)/'check.metal'
        path.write_text(code)
        subprocess.run(['xcrun','-sdk','iphoneos','metal','-fsyntax-only','-fmodules-cache-path='+cache,str(path)],check=True)
if __name__=='__main__':
    _,frames=fixtures()
    print({k:[v['id'] for v in values] for k,values in frames.items()})
    syntax()
