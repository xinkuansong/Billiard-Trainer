"""Adapt the previous isolated A16 fixture, without any changes to the app checkout."""
from pathlib import Path
import base64, hashlib, json, os, shutil, subprocess, sys

if not __debug__:
    raise RuntimeError("assertions required")
here = Path(__file__).resolve().parent
old = here.parent / "lamps/device"
ev = Path(os.environ["QIUJI_TEST_EVIDENCE"]).resolve()
work = Path(os.environ["QIUJI_TEST_WORK"]).resolve()
bench = work / "probe"
bench.mkdir()
origin = Path("output/local-test-runs/245706cf640e49adb31cd0e3018c0934/evidence")
smith = sys.argv[1:2] == ["--smith"]
if smith:
    del sys.argv[1]
    origin = Path("output/local-test-runs/e8456009243940769697f884824492dc/evidence")
candidate = "S" if smith else "T"
candidate_file = "W30-"+candidate+".surface"
research = here.parent / "grid" if smith else here
expected = json.loads((origin.parent / "run.json").read_bytes())["evidence_sha256"]
for arm in ("W", candidate):
    f = origin / ("W30-" + arm + ".surface")
    assert hashlib.sha256(f.read_bytes()).hexdigest() == expected[f.name]
def splice(src, start, end, body):
    lo = src.index(start)
    return src[:lo] + body + src[src.index(end, lo):]


swift = (old / "LampBench.swift").read_text()
swift = splice(swift, "                        let test=AngleTrainingScene()", '                        save("done",["status":"complete"', "")
swift = splice(swift, '        if label=="third" {', '\n    }\n}\n#endif', '')
swift = splice(swift, '        let old=scene.lampSources', '        defer {select("A")}', '''
        let panels=scene.rootNode.childNodes.filter{$0.name=="S267AreaPanel"}
        let sourceA=mats.first?.shaderModifiers?[.surface] ?? ""
        let contour=String(decoding:Data(base64Encoded:"SHADER64")!,as:UTF8.self)
        guard let pair=ContourShader(source:sourceA,contour:contour),
              let sourceB=pair.switchSource(sourceA,enabled:true),
              pair.switchSource(sourceB,enabled:false)==sourceA,
              scene.declaredRenderRecipe == .liveReference, panels.count==2,
              panels.allSatisfy({$0.light?.type == .area && ($0.light?.intensity ?? 0)>0}),
              lights(scene).count==2, mats.allSatisfy({$0.shaderModifiers?[.surface]==sourceA}),
              digest(sourceA)=="HASH_A", digest(sourceB)=="HASH_B" else {throw problem("rig or source")}
        save(label+"-shader",["A":digest(sourceA),"B":digest(sourceB)])
        func select(_ arm:String) {
            SCNTransaction.begin()
            SCNTransaction.disableActions=true
            for m in mats {
                var mods=m.shaderModifiers ?? [:]
                mods[.surface] = arm=="A" ? sourceA:sourceB
                m.shaderModifiers=mods
            }
            SCNTransaction.commit()
            SCNTransaction.flush()
        }
'''.replace("HASH_A", expected["W30-W.surface"]).replace("HASH_B", expected[candidate_file]))
swift = swift.replace("            select(arm)\n", """            select(arm)
            defer {precondition(mats.allSatisfy{$0.shaderModifiers?[.surface]==(arm=="A" ? sourceA:sourceB)})}
""")
assert swift.count("SHADER64")==1
swift=swift.replace("SHADER64",base64.b64encode((here/"contour.metal").read_bytes()).decode())
assert "let pair=ContourShader" in swift
swift+="\n#if DEBUG\n"+(here/"ContourShader.swift").read_text()+"\n#endif\n"
if smith:
    swift=swift.replace("let pair=ContourShader(","let pair=SmithShader(")
    shutil.copyfile(research/"Smith.swift",ev/"Smith.swift")
    swift+="\n#if DEBUG\n"+(ev/"Smith.swift").read_text()+"\n#endif\n"
(bench / "LampBench.swift").write_text(swift)
for name in ("ContourShader.swift","contour.metal","verify.swift"):
    shutil.copyfile(here/name,ev/name)
if smith:
    verify=(ev/"verify.swift").read_text().replace("ContourShader(","SmithShader(")
    (ev/"verify.swift").write_text(verify.replace("W30-T.surface",candidate_file).replace("W30 -> T","W30 -> S"))
for file in ["device.py","args.json"]:
    shutil.copyfile(old / file, bench / file)
runner = splice((old / "run.py").read_text(), "scene='CuePhys/Core/Scene/", "page='CuePhys/Features/", "")
runner = runner.replace("proj,plist,page,scene,view", "proj,plist,page,view")
runner = runner.replace("球迹灯光对照", "球迹轮廓对照").replace("for i in range(4):", "for i in range(1):")
runner = runner[:runner.index("    for _ in range(300):\n        if (ev/'rebuild')")] + "    raise SystemExit(code)\n"
(bench / "run.py").write_text(runner)
shutil.copyfile(__file__, ev / "device_probe.py")
shutil.copyfile(research/"DEVICE.md",ev/"DEVICE.md")
assert "ScalarCloth" not in swift and expected["W30-W.surface"] in swift and expected[candidate_file] in swift
if sys.argv[1:] == ["--check-only"]:
    compile(runner, "run.py", "exec")
    subprocess.run(["xcrun","swiftc","-parse","-D","DEBUG",bench/"LampBench.swift"],check=True)
    subprocess.run(["xcrun","swiftc","-O","-module-cache-path",work/"mod",ev/"ContourShader.swift",*([ev/"Smith.swift"] if smith else []),ev/"verify.swift","-o",work/"verify"],check=True)
    for name in ("W30-W.surface",candidate_file):
        shutil.copyfile(origin/name,ev/name)
    subprocess.run([work/"verify",ev],check=True)
    print("Diagnostic harness parsed, no device invocation")
    sys.exit(0)
if len(sys.argv)!=3 or sys.argv[1]!="--device":raise ValueError("specify --check-only or --device <paired-id>")
subprocess.run([sys.executable, "-B", bench / "run.py", sys.argv[2]], check=True)
