"""C follow-up. Force common W27 texture bytes and explicit filters, both branches."""
from pathlib import Path
here=Path(__file__).resolve().parent
code=(here/'Cref.py').read_text()
exec(code[:code.index("(ev/'main.swift').write_text")])
shutil.copyfile(here/'Ctextures.py',ev/'Ctextures.py')
swift=(here/'C.swift').read_text()
tex=swift[swift.index('let textures='):swift.index('let raw=')].replace('d.makeTexture','device.makeTexture')
setup="""
    let work=URL(fileURLWithPath:CommandLine.arguments[6])
    func read(_ name:String)throws->Data {try Data(contentsOf:work.appendingPathComponent(name))}
""" + tex + """
    for (i,prop) in [m.normal,m.roughness].enumerated() {
        print("initial sampler",prop.minificationFilter.rawValue,prop.magnificationFilter.rawValue,prop.mipFilter.rawValue,prop.maxAnisotropy)
        prop.contents=textures[i]
        prop.magnificationFilter = .linear
        prop.minificationFilter = .linear
        prop.mipFilter = .linear
        prop.maxAnisotropy=1
    }
    m.setValue(SCNMaterialProperty(contents:textures[2]),forKey:"bakedRailAO")
"""
s=s.replace('    for (name,expr)',setup+'    for (name,expr)')
(ev/'main.swift').write_text(s)
middle=code[code.index('sw=(here/'):code.rindex("with (ev/'build.log')")]
exec(middle.replace('"other","flat"','"other","flipLight","nearest","lod0"'))
src=src.replace('if(mode==4)','if(mode==4 || mode==6)').replace('mode==6 ? ng:', '')
src=src.replace('float3 pigment=', '''constexpr sampler nearestMip(coord::normalized,address::repeat,filter::linear,mip_filter::nearest);
 if(mode==7)return float4(float3(roughness.sample(nearestMip,vert.uv).r),1);
 if(mode==8)return float4(float3(roughness.sample(s,vert.uv,level(0)).r),1);
 float3 pigment=''')
(ev/'forward.metal').write_text(src)
tail=code[code.rindex("with (ev/'build.log')"):]
tail=tail.replace("('flat','linear-ref'),('native-ref','linear-ref')","('flipLight','linear-ref'),('nearest','rough-ref'),('lod0','rough-ref')")
tail=tail.replace("out=dict(covered=", "out=dict(xy=np.argwhere(x!=y)[:,::-1].tolist(),covered=")
exec(tail.replace('Cref.json','Ctextures.json'))
