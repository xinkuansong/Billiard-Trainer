"""Compare scalar and RGB integration in the same two-panel motion scene, macOS only."""
from pathlib import Path
import hashlib, json, os, shutil, subprocess

if not __debug__:
    raise RuntimeError("assertions required")
here = Path(__file__).resolve().parent
ev = Path(os.environ["QIUJI_TEST_EVIDENCE"])
work = Path(os.environ["QIUJI_TEST_WORK"])
pkg = Path("output/render-lowdim-20261113/native-scene-guardcombo-package-r2")
old = Path("output/local-test-runs/d1515bac02c140489d3cce2d26cabe9b/evidence")
expected = json.loads((old.parent / "run.json").read_bytes())["evidence_sha256"]


def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def change(s, a, b):
    assert s.count(a) == 1, a
    return s.replace(a, b)


def scalar(s, route):
    # Do not touch B3's LTC approximation or the RGB normalization clamp.
    if route == "B3":
        start = s.index("ClothIntegral clothReferenceIntegral(")
        end = s.index("return {E,unoccludedE,S};", start)
        init = "float3 E=0,unoccludedE=0,S=0;"
    else:
        init = "float3 E=float3(0.0);float3 unoccludedE=float3(0.0);float3 S=float3(0.0);"
        start = s.index(init)
        end = s.index("E=v62PanelDiffuse(", start)
    body = change(s[start:end], init, "float er=0.0,ur=0.0,sr=0.0;")
    body = change(body, "float3 weighted=float3(1,0.985,0.96)*", "float weighted=")
    body = change(body, "unoccludedE+=weighted; E+=weighted*visibility; S+=weighted",
                  "ur+=weighted; er+=weighted*visibility; sr+=weighted")
    return (s[:start] + body + "float3 tint=float3(1,0.985,0.96);\n"
            "float3 E=er*tint,unoccludedE=ur*tint,S=sr*tint;\n" + s[end:])


assert sha(pkg / "assets/table.usdz") == json.loads((here.parent / "lamps/materials.json").read_bytes())["model"]
for name in ["main.swift", "camera.bin", "balls.bin", "W30-base.surface", "B3-base.surface"]:
    assert sha(old / name) == expected[name]
    if name != "main.swift":
        shutil.copyfile(old / name, ev / name)
for route in ["W30", "B3"]:
    base = (ev / (route + "-base.surface")).read_text()
    (ev / (route + "-scalar.surface")).write_text(scalar(base, route))

src = (old / "main.swift").read_text()
src = src[:src.index("let rootNode=scene.rootNode")] + src[src.index("let rigURL="):]
src = src[:src.index("    let nodes: [SCNNode]")] + """
    let sources:[String]
    init(_ route:String) throws {
        let s=try makeScene(package)
        scene=s
        target=try Target(s.renderer,width,height)
        let lights=s.scene.rootNode.childNodes.compactMap{$0.light}
        try need(lights.count==2 && lights.allSatisfy{$0.type == .area && !$0.castsShadow && $0.intensity>0},"lights")
        configure(s)
        sources=try ["base","scalar"].map{try variant(route,$0)}
        for m in s.mats {
            for (key,texture) in maps where sources[0].contains(key) {
                m.setValue(SCNMaterialProperty(contents:texture),forKey:key)
            }
        }
    }
    func set(_ scalar:Bool,_ k:Int) throws {
        install(scene,sources[scalar ? 1:0])
        upload(scene,ballsAt(k),false)
    }
}
""" + src[src.index("enum BallLoader {"):]
src = change(src, "        let data=d.withUnsafeBytes", """
        try need(mx<=2 && d.count/3<width*height/100,"inspect large image delta")
        let data=d.withUnsafeBytes""")
(ev / "main.swift").write_text(src)
inputs = [Path(__file__), old / "main.swift", pkg / "rig.json", pkg / "manifest.json", *ev.glob("*.surface")]
(ev / "inputs.json").write_text(json.dumps({str(p): sha(p) for p in inputs}, indent=2))
with (ev / "build.log").open("w") as log:
    subprocess.run(["xcrun","swiftc","-O","-module-cache-path",work/"mod",ev/"main.swift",
                    "-o",work/"scene"],stderr=log,check=True)
env = os.environ.copy()
env.pop("MTL_CAPTURE_ENABLED", None)
subprocess.run([work/"scene",pkg,ev,"2360","360","motion",work],env=env,check=True)
