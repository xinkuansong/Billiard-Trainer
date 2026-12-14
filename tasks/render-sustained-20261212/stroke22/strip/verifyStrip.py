"""Offline verification of all pixel centres, blit addresses and MSL branches."""
import subprocess,tempfile,json
from pathlib import Path
import numpy as np
from strip22 import sha,here,host,job,read
def syntax(code,cache,tag):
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
    f=Path(cache)/(tag+'.metal')
    f.write_text(src)
    subprocess.run(['xcrun','-sdk','iphoneos','metal','-fsyntax-only','-fmodules-cache-path='+cache,str(f)],check=True)
def verify(files):
    f=json.loads(files['ResponseProbe.bin'])
    assert f['strip']==[0,768,1640,1216,2,64]
    w,h=1640,2360
    # A distinct integer in each sample lets a row or column error fail anywhere on screen.
    full=np.arange(w*h,dtype='u4').reshape(h,w)
    stored=full[768:1984].copy()
    assert stored.shape==(1216,1640)
    x=(np.arange(w,dtype='f')+.5)/w*2-1
    y=1-(np.arange(h,dtype='f')+.5)/h*2
    u=(x*.5+.5)*w
    v=(-y*.5+.5)*h-768
    okx=(u>=2)&(u<1638)
    oky=(v>=64)&(v<1152)
    assert np.array_equal(np.flatnonzero(okx),np.arange(2,1638))
    assert np.array_equal(np.flatnonzero(oky),np.arange(832,1920))
    actual=stored[np.ix_(v[oky].astype(int),u[okx].astype(int))]
    assert np.array_equal(actual,full[832:1920,2:1638])
    # Equal-weight 4x resolves with opaque or zero-alpha noncloth samples.
    valid=0
    for cloth in range(5):
        for other in range(5-cloth):
            equal=np.float16((cloth*.625+other)/4)==np.float16(.625)
            assert bool(equal)==(cloth==4)
            valid+=1
    assert not np.nextafter(np.float16(.625),np.float16(1))==np.float16(.625)
    with tempfile.TemporaryDirectory(dir=here) as cache:
        for tag in ('C','M','U'):syntax(f['shaders'][tag],cache,tag)
    controls={}
    for case in ['base-check','holdout-check','third-check']:
        raw=json.loads(host.sealed(case+'/compare.json',job))
        prior=json.loads(host.sealed(case+'/compare.json','af8da5162d8f4cd5a115c3e91f553edc'))
        ratio=raw['M']['changed']/prior['M']['changed']
        assert raw['C']['changed']==0 and ratio>=.8
        controls[case]=ratio
    return dict(macRetained=controls,macJob=job,shaderSHA={k:sha(v.encode()) for k,v in f['shaders'].items()},
                checked=w*h,interior=actual.size,edgeFallback=w*h-actual.size,
                alphaCombinations=valid,persistentLogicalBytes=w*1216*8,resolveLogicalBytes=w*h*8,
                diagnosticReadback=((w*8+255)//256)*256*1216)
