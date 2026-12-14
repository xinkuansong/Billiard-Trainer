"""Two native W30 deltas. Keep native normal, roughness and the full rig unchanged."""
from pathlib import Path
import re
folder=Path(__file__).resolve().parent
driver14=(folder/'table14.py').read_text()
exec(driver14[:driver14.index('mark=')])
shutil.copyfile(folder/'plane14.py',ev/'s14-plane14.py')
base=(ev/'W30-W.surface').read_text()
sparse=base
for i in range(5,16):
    b='contactBall'+str(i)
    sparse=once(sparse,f'float4 {b} = contactUniforms.contactBalls[{i}];','')
    sparse,count=re.subn(r'if\s*\('+b+r'\.w\s*>\s*0.0\) \{[^{}]*\}', '', sparse)
    assert count==3 and b not in sparse
sparse=once(sparse,'for(int i=0;i<16;++i) {','for(int i=0;i<5;++i) {')
(ev/'sparse.surface').write_text(sparse)
rec=json.loads((folder/'quant14.json').read_bytes())['modes']['residual2']
from quant14 import coords
a,_,pc=coords(np.arange(128)+.5,np.arange(64)+.5)
fit=np.array(rec['fit'])
err=a-pc[:,:,:3]@fit
data=np.fromfile(work/'136-0',dtype='u1').reshape(64,128,4)
lo,hi=[np.array(rec[k])for k in ('minimum','maximum')]
grid=np.arange(256)/255
linear=np.where(grid<=.04045,grid/12.92,((grid+.055)/1.055)**2.4)
for k,i in enumerate((1,3,2)):
    values=lo[k]+(hi[k]-lo[k])*(grid if i==3 else linear)
    data[:,:,i]=np.searchsorted((values[:-1]+values[1:])*.5,err[:,:,k])
assert sha(data.tobytes())==rec['shaRGBA']
data.tofile(ev/'joint14.bin')
def vec(v):return 'float3('+','.join(f'{t:.12f}f' for t in v)+')'
new=once(base,'float contactVisibility = 1.0;', 'float3 residual14=0;float contactVisibility = 1.0;')
new=once(new,'_surface.ambientOcclusion *= bakedRailAO.sample(railSampler, railUV).r;', '''float4 joint14=bakedRailAO.sample(railSampler,railUV);
_surface.ambientOcclusion*=joint14.r;
residual14='''+vec(lo)+'+joint14.gab*'+vec(hi-lo)+';')
new=once(new,'E=v62PanelDiffuse(p,n)*(','''float3 flux14;
if(abs(p.y-.8f)<=.00002f && all(abs(p.xz)<=float2(1.27f,.635f)-.009923f)
  && n.y*(3.f-p.y)-dot(n.xz,p.xz)>dot(abs(n.xz),float2(2.54f,1.27f))+.0001f){
    float3 direction14=residual14+'''+vec(fit[0])+'+p.z*p.z*'+vec(fit[1])+'+p.x*p.x*'+vec(fit[2])+''';
    flux14=float3(1,.985f,.96f)*dot(direction14,float3(p.x,1,p.z)*n);
} else {flux14=v62PanelDiffuse(p,n);}
E=flux14*(''')
(ev/'joint14.surface').write_text(new)
h=(folder/'table14.swift').read_text()
a=h.index('    let f0=')
b=h.index('    let frames=')
h=h[:a]+'''    let f0=try Fixture("W30"),f1=try Fixture("W30"),f2=try Fixture("W30")
    axisIndex.enabled=false
    try need(f0.sources[0] == String(contentsOf:output.appendingPathComponent("W30-W.surface"),encoding:.utf8),"unexpected surface")
    install(f0.scene,f0.sources[0])
    install(f1.scene,try String(contentsOf:output.appendingPathComponent("sparse.surface"),encoding:.utf8))
    install(f2.scene,try String(contentsOf:output.appendingPathComponent("joint14.surface"),encoding:.utf8))
    let desc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm_srgb,width:128,height:64,mipmapped:false)
    desc.usage = .shaderRead
    desc.storageMode = .shared
    let tex=device.makeTexture(descriptor:desc)!
    let bytes=try Data(contentsOf:output.appendingPathComponent("joint14.bin"))
    bytes.withUnsafeBytes{tex.replace(region:MTLRegionMake2D(0,0,128,64),mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:512)}
    precondition(f0.scene.mats[0] !== f1.scene.mats[0] && f1.scene.mats[0] !== f2.scene.mats[0])
    f2.scene.mats[0].setValue(SCNMaterialProperty(contents:tex),forKey:"bakedRailAO")
'''+h[b:]
h=h.replace('try need(f0.sources[0] == String(contentsOf:output.appendingPathComponent("W30-W.surface"),encoding:.utf8),"unexpected surface")','let check14=try String(contentsOf:output.appendingPathComponent("W30-W.surface"),encoding:.utf8); try need(f0.sources[0]==check14,"unexpected surface")')
h=once(h,'let q=simd_quatf','precondition(vals.dropFirst(5).allSatisfy{$0.w<=0});let q=simd_quatf')
h=h.replace('("P",f1)','("S",f1),("R",f2)')
h=once(h,'let labels=round%2==0 ? ["W","W","P","W"]:["W","P","W","W"]','''let first=round%4<2 ? "S":"R",second=first=="S" ? "R":"S"
        var labels=["W","W",first,"W",second,"W"]
        if round%2==1 {labels.reverse()}''')
h=once(h,'label=="W" ? f0:f1','label=="W" ? f0:(label=="S" ? f1:f2)')
tail=driver14[driver14.index("s=s[:s.index('func experiment()"):]
tail=tail[:tail.index('out=[]')]+"""for arm in ['S','R']:
"""+'\n'.join('    '+line for line in tail[tail.index('out=[]'):].splitlines())
tail=tail.replace("load('P')","load(arm)").replace("ev/'visual.json'","ev/('visual-'+arm+'.json')")
exec(tail)
