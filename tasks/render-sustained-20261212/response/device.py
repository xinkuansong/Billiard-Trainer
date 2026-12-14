"""Build an isolated signed diagnostic from a fresh checkout copy, unchanged original app."""
from pathlib import Path
import sys, os, subprocess, hashlib, shutil, json
if not __debug__:
    raise RuntimeError("assertions required")
here=Path(__file__).resolve().parent
old=here.parent/'lamps/device'
work=Path(os.environ['QIUJI_TEST_WORK']).resolve()
ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
bench=work/'probe'
bench.mkdir()
archive=Path('output/local-test-runs/8243e7922fa146b49766ebb7c5f5c5dc/evidence')
sha=json.loads((archive.parent/'run.json').read_bytes())['evidence_sha256']
sources=['W30-base.surface','W30-joint.surface','response.bin','plane.bin']
for name in sources:
    assert hashlib.sha256((archive/name).read_bytes()).hexdigest()==sha[name]
blob=b''.join((archive/f).read_bytes() for f in sources[2:]+[sources[1]])
(bench/'ResponseProbe.bin').write_bytes(blob)
digest=hashlib.sha256(blob).hexdigest()
def once(s,a,b):
    assert s.count(a)==1,a
    return s.replace(a,b)
def splice(s,a,b,body):
    i=s.index(a)
    return s[:i]+body+s[s.index(b,i):]
swift=(old/'LampBench.swift').read_text()
swift=splice(swift,'                        let test=AngleTrainingScene()', '                        save("done",["status":"complete"', '')
swift=splice(swift,'        if label=="third" {','\n    }\n}\n#endif','')
swift=splice(swift,'        let old=scene.lampSources','        defer {select("A")}',r'''
        let panels=scene.rootNode.childNodes.filter{$0.name=="S267AreaPanel"}
        let sourceA=mats.first?.shaderModifiers?[.surface] ?? ""
        guard let url=Bundle.main.url(forResource:"ResponseProbe",withExtension:"bin") else {throw problem("archive")}
        let payload=try Data(contentsOf:url)
        let payloadID=SHA256.hash(data:payload).map{String(format:"%02x",$0)}.joined()
        let specSize=1056*578*8, offset=specSize+257*129*8
        guard payloadID=="BLOB",payload.count>offset,
              let sourceB=String(data:payload.subdata(in:offset..<payload.count),encoding:.utf8),
              scene.declaredRenderRecipe == .liveReference, panels.count==2,
              panels.allSatisfy({$0.light?.type == .area && ($0.light?.intensity ?? 0)>0}),
              lights(scene).count==2, mats.allSatisfy({$0.shaderModifiers?[.surface]==sourceA}),
              digest(sourceA)=="HASH_A",digest(sourceB)=="HASH_B" else {throw problem("rig or source")}
        func loadProbe(_ width:Int,_ height:Int,_ start:Int,_ pixel:MTLPixelFormat) throws -> MTLTexture {
            let desc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:pixel,width:width,height:height,mipmapped:false)
            desc.storageMode = .shared
            desc.usage = .shaderRead
            guard let texture=device.makeTexture(descriptor:desc) else {throw problem("probe texture")}
            payload.withUnsafeBytes { (ptr:UnsafeRawBufferPointer) in
                texture.replace(region:MTLRegionMake2D(0,0,width,height),mipmapLevel:0,
                                withBytes:ptr.baseAddress!.advanced(by:start),bytesPerRow:width*8)
            }
            return texture
        }
        let spec=try loadProbe(1056,578,0,.rgba16Float)
        let plane=try loadProbe(257,129,specSize,.rgba16Unorm)
        for m in mats {
            m.setValue(SCNMaterialProperty(contents:spec),forKey:"clothResponse")
            m.setValue(SCNMaterialProperty(contents:plane),forKey:"clothPlane")
        }
        save(label+"-shader",["A":digest(sourceA),"B":digest(sourceB),"data":payloadID,
            "allocation":spec.allocatedSize+plane.allocatedSize,"brightness":Double(UIScreen.main.brightness),
            "lowPower":ProcessInfo.processInfo.isLowPowerModeEnabled])
        func select(_ arm:String) {
            SCNTransaction.begin()
            SCNTransaction.disableActions=true
            for m in mats {
                var mods=m.shaderModifiers ?? [:]
                mods[.surface]=arm=="A" ? sourceA:sourceB
                m.shaderModifiers=mods
            }
            SCNTransaction.commit()
            SCNTransaction.flush()
        }
'''.replace('BLOB',digest).replace('HASH_A',sha[sources[0]]).replace('HASH_B',sha[sources[1]]))
swift=once(swift,'            select(arm)\n','''            select(arm)
            defer {precondition(mats.allSatisfy{$0.shaderModifiers?[.surface]==(arm=="A" ? sourceA:sourceB)})}
''')
swift=once(swift,'        try image("before","A")','''        _=try render("A",8,4)
        _=try render("B",8,4)
        try image("before","A")''')
(bench/'LampBench.swift').write_text(swift)
shutil.copyfile(old/'args.json',bench/'args.json')
device=once((old/'device.py').read_text(),'for package in [app,',f"""import hashlib
assert hashlib.sha256((app/'ResponseProbe.bin').read_bytes()).hexdigest()=='{digest}'
for package in [app,""")
(bench/'device.py').write_text(device)
runner=splice((old/'run.py').read_text(),"scene='CuePhys/Core/Scene/","page='CuePhys/Features/",'''
# Copy the single resource declaration into the diagnostic project only.
lines=(src/proj).read_text().splitlines()
items=[l for l in lines if "MobileRailDirectVisibility-v1.bin" in l]
assert len(items)==4
for l in items:
    add=l.replace("MobileRailDirectVisibility-v1.bin","ResponseProbe.bin").replace("EF082947D4D84BDF92D6CED8","E19910007710000000000001").replace("F5F3307C8FCE58B9C885BA13","E19910007710000000000002")
    add=add.replace('path = "ResponseProbe.bin"; sourceTree = "<group>";','path = "../probe/ResponseProbe.bin"; sourceTree = SOURCE_ROOT;')
    patch(proj,l,l+chr(10)+add)
''')
runner=once(runner,'proj,plist,page,scene,view','proj,plist,page,view')
runner=once(runner,'球迹灯光对照','球迹光照对照')
runner=once(runner,'for i in range(4):','for i in range(1):')
runner=runner[:runner.index("    for _ in range(300):\n        if (ev/'rebuild')")]+"    raise SystemExit(code)\n"
(bench/'run.py').write_text(runner)
for p in [Path(__file__),here/'DEVICE.md']:
    shutil.copyfile(p,ev/('probe-'+p.name))
(ev/'payload.json').write_text(json.dumps(dict(blob=digest,inputs={k:sha[k] for k in sources}),indent=2))
subprocess.run([sys.executable,'-B',bench/'run.py',sys.argv[1]],check=True)
