"""Single renderer/one program, use the archived R21 surface + actual W70 fragment. No timed loop."""
import json,os,sys,subprocess as sp,shutil
from pathlib import Path
import numpy as np
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parents[1]/'radiance'))
from sources import sealed,digest,once
old='4f9c3a1898244c7ca9af1f27c8c92991'
ev,work=[Path(os.environ['QIUJI_TEST_'+k]) for k in ('EVIDENCE','WORK')]
pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
assert digest((pkg/'assets/table.usdz').read_bytes())==json.loads((here.parents[1]/'lamps/materials.json').read_text())['model']
s=sealed('main.swift',old).decode()
s=s[:s.index('    let producer = try Fixture')]+(here/'host.swift.in').read_text()+s[s.index('\n}\n\ndo {try experiment()'):]
# No old producer; forbid a second render or attachment copy.
s=s[:s.index('        if let strip {')]+s[s.index('        let encoded=CACurrentMediaTime()'):]
assert s.count('renderer.render(')==1
(ev/'main.swift').write_text(s)
for file in ('scene.py','host.swift.in'):shutil.copyfile(here/file,ev/file)
src=json.loads(sealed('ResponseProbe.bin','1efc32fbb17f49d9aac2a8a581c5ab4b'))['shaders']['B']
tail=json.loads(sealed('Lamps/setup.json','34e5d576c81344f6bca19c33c77286c2'))['fragment']
assert digest(src.encode()).startswith('029ad2fb') and digest(tail.encode()).startswith('8449d0dd')
params="""float3 tapControl;
texture2d<float,access::read_write> tapLight;
texture2d<uint,access::read_write> tapState;
"""
coord="""
float4 tapClip=scn_frame.projectionTransform*float4(_surface.position.xyz,1.f);
float2 tapUV=(tapClip.xy/tapClip.w*float2(.5f,-.5f)+.5f)*float2(1640.f,2360.f);
float3 tapWorld=(scn_frame.inverseViewTransform*float4(_surface.position.xyz,1.f)).xyz;
bool tapInside=tapClip.w>0.f && all(isfinite(tapClip)) &&
    all(tapUV>=float2(2.f,832.f)) && all(tapUV<float2(1638.f,1920.f)) &&
    all(abs(fract(tapUV)-.5f)<.05f) &&
    abs(tapWorld.y-.8f)<.00002f && abs(tapWorld.x)<1.18f && abs(tapWorld.z)<.55f;
"""
offset="""
    uint2 addr=uint2(tapUV)-uint2(0,832);
    uint2 word=uint2(addr.x>>4,addr.y);
    uint mask=1u<<(addr.x&15u);
"""
gate="""
float4 snapshot=float4(0.f);
if(tapControl.x>1.5f) {
"""+coord+"""
if(tapInside) {
"""+offset+"""
    uint stamp=tapState.read(word).x;
    if((stamp & (mask | (mask<<16)))==mask) snapshot=tapLight.read(addr);
}
}
if(snapshot.a==.625f){
    _surface.emission=float4(snapshot.rgb,.625f);
} else {
"""
suffix="""
if(tapControl.x>1.5f && _surface.emission.a==.625f) {
    _output.color.rgb=tapControl.x>2.5f?float3(4.f,0.f,4.f):_surface.emission.rgb;
}
if(tapControl.x>.5f && tapControl.x<1.5f){
"""+coord+"""
// Force a hole as if occluded in the first pass. No change to the displayed colour.
if(tapInside && !(tapUV.x>=800.f && tapUV.x<840.f && tapUV.y>=1160.f && tapUV.y<1200.f)) {
"""+offset+"""
    uint was=tapState.atomic_fetch_or(word,uint4(mask)).x;
    if((was&mask)!=0u){
        tapState.atomic_fetch_or(word,uint4(mask<<16));
    }else{
        tapLight.write(float4(_output.color.rgb,.625f),addr);
    }
}
}
"""
a=src.index('float3 p=contactWorld;')
b=src.index('_surface.diffuse.rgb=float3(0.0);',a)
joined=once(src[:a],'texture2d<float> bakedRailAO;',params+'texture2d<float> bakedRailAO;')+gate+src[a:b]+'\n}\n'+src[b:]
assert joined.replace(params,'').replace(gate,'').replace(src[a:b]+'\n}\n',src[a:b])==src
for k,v in dict(W=src,join=joined,tail=tail,finish=tail+suffix).items():(ev/('W30-'+k+'.surface')).write_text(v)
for name in ('slots','camera','balls','fold','plane','response','joint14','rack','pose'):
    (ev/(name+'.bin')).write_bytes(sealed('base-check/'+name+'.bin',old))
with (ev/'build.log').open('w') as f:
    p=sp.run(['xcrun','swiftc','-suppress-warnings','-module-cache-path',work/'cache',ev/'main.swift','-o',work/'main'],stderr=f)
if p.returncode:
    print((ev/'build.log').read_text()[-1400:]);sys.exit(1)
with (ev/'experiment.log').open('w') as out:
    p=sp.run([work/'main',pkg,ev,'1640','90','check',work,'W30'],stdout=out,stderr=sp.STDOUT,env=dict(os.environ,MTL_DEBUG_LAYER='1'),timeout=105)
print((ev/'experiment.log').read_text()[-1360:])
p.check_returncode()
def pixels(k):return np.memmap(work/(k+'.raw'),dtype='<u2',mode='r',shape=(2360,1640,4))
def mask(k):
    raw=np.fromfile(ev/(k+'.mask'),dtype='<u4').reshape(1088,103)
    a=np.unpackbits(raw.view('u1'),axis=1,bitorder='little').reshape(1088,103,2,16)
    valid,bad=[a[:,:,j].reshape(1088,-1)[:,:1640].astype(bool) for j in (0,1)]
    return valid&~bad,bad
n,bad=mask('filled');z,bad2=mask('poisoned')
same=(ev/'filled.mask').read_bytes()==(ev/'read.mask').read_bytes()
report=dict(hit=int(n.sum()),collide=int(bad.sum()),afterRead=same,afterOverlap=int(z.sum()),rejected=int(bad2.sum()),diff={})
base=pixels('original')
for k in ('same','normal','seed','first','mark','disable','overlap','reject','restore'):
    im=pixels(k)
    changed=np.any(im!=base,2)
    inside=changed[832:1920]
    y,x=np.nonzero(changed)
    report['diff'][k]=dict(points=len(y),inMask=int((inside&n).sum()),hole=int(changed[1160:1200,800:840].sum()),
           alpha=int((base[:,:,3]!=im[:,:,3]).sum()),examples=[[int(i),int(j)] for i,j in zip(x[:3],y[:3])])
    if k=='first':
        changed2=np.any(im!=pixels('seed'),2)
        report['readMinusSeed']=int(changed2.sum())
(ev/'counts.json').write_text(json.dumps(report,indent=2))
print(report)
