"""Require observed uniformity. Override inside the native surface program before the fiber term."""
from pathlib import Path
root=Path(__file__).resolve().parent
driver=(root/'Cmaterial.py').read_text()
exec(driver[:driver.rindex("for name in ['main','draw']")])
for name in ['C.py','Ccontrol.py','Cmaterial.py']:shutil.copyfile(root/name,ev/('third-'+name))
s=once(s,'pose=="low"','pose.hasPrefix("low")')
s=once(s,'if pose=="flat" {m.roughness.contents=Float(0.8)}','''if pose.hasSuffix("Flat") {
        let text=f.sources[0].replacingOccurrences(of:"float clothFiber =",with:"_surface.roughness=0.8f; float clothFiber =")
        precondition(text != f.sources[0])
        install(s,text)
    }''')
s=once(s,'if pose=="common"','if pose.hasSuffix("Tex")')
s=once(s,'m.roughness.contents=tex','''m.setValue(SCNMaterialProperty(contents:tex),forKey:"controlTexture")
        let text=f.sources[0].replacingOccurrences(of:"texture2d<float> bakedRailAO;",with:"texture2d<float> bakedRailAO;\\ntexture2d<float> controlTexture;")
        let probe="constexpr sampler controlSampler(coord::normalized,address::repeat,filter::linear,mip_filter::linear,max_anisotropy(16)); _surface.roughness=controlTexture.sample(controlSampler,_surface.roughnessTexcoord).r; "
        install(s,text.replacingOccurrences(of:"float clothFiber =",with:probe+"float clothFiber ="))''')
sw=once(sw,'ProcessInfo.processInfo.environment["POSE"]=="flat"','ProcessInfo.processInfo.environment["POSE"]!.hasSuffix("Flat")')
(ev/'main.swift').write_text(s)
(ev/'draw.swift').write_text(sw)
tail=driver[driver.rindex("for name in ['main','draw']"):]
tail=tail.replace("['common','flat','turn','low']","['baseFlat','lowFlat','baseTex','lowTex']")
tail=tail.replace("    out[case]=result","""    for name in ['rough2','rough-ref']:
        a=pix(name)[:,:,0][full]
        result[name]=np.quantile(a,[0,.01,.5,.99,1]).tolist()
    out[case]=result""")
exec(tail)
for k,r in out.items():
    if k.endswith('Flat'):
        assert all(max(abs(a-.8) for a in r[name])<.001 for name in ['rough2','rough-ref']),r
    else:
        assert all(r[name][3]-r[name][1]>.001 for name in ['rough2','rough-ref'])
