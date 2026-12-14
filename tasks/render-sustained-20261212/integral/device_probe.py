"""Adapt the previous isolated A16 fixture, without any changes to the app checkout."""
from pathlib import Path
import hashlib, json, os, shutil, subprocess, sys

if not __debug__:
    raise RuntimeError("assertions required")
here = Path(__file__).resolve().parent
old = here.parent / "lamps/device"
ev = Path(os.environ["QIUJI_TEST_EVIDENCE"]).resolve()
work = Path(os.environ["QIUJI_TEST_WORK"]).resolve()
bench = work / "probe"
bench.mkdir()
origin = Path("output/local-test-runs/ebffee573e61491fa5bcc3a20ba81b78/evidence")
expected = json.loads((origin.parent / "run.json").read_bytes())["evidence_sha256"]
for arm in ("base", "scalar"):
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
        guard let sourceB=ScalarCloth.replacing(sourceA), ScalarCloth.restoring(sourceB)==sourceA,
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
'''.replace("HASH_A", expected["W30-base.surface"]).replace("HASH_B", expected["W30-scalar.surface"]))
swift = swift.replace("            select(arm)\n", """            select(arm)
            defer {precondition(mats.allSatisfy{$0.shaderModifiers?[.surface]==(arm=="A" ? sourceA:sourceB)})}
""")
(bench / "LampBench.swift").write_text(swift + "\n" + (here / "ScalarCloth.swift").read_text())
for file in ["device.py","args.json"]:
    shutil.copyfile(old / file, bench / file)
runner = splice((old / "run.py").read_text(), "scene='CuePhys/Core/Scene/", "page='CuePhys/Features/", "")
runner = runner.replace("proj,plist,page,scene,view", "proj,plist,page,view")
runner = runner.replace("球迹灯光对照", "球迹积分对照").replace("for i in range(4):", "for i in range(1):")
runner = runner[:runner.index("    for _ in range(300):\n        if (ev/'rebuild')")] + "    raise SystemExit(code)\n"
(bench / "run.py").write_text(runner)
shutil.copyfile(__file__, ev / "device_probe.py")
if sys.argv[1:] == ["--check-only"]:
    compile(runner, "run.py", "exec")
    subprocess.run(["xcrun","swiftc","-parse","-D","DEBUG",bench/"LampBench.swift"],check=True)
    print("Diagnostic harness parsed, no device invocation")
    sys.exit(0)
subprocess.run([sys.executable, "-B", bench / "run.py", sys.argv[1]], check=True)
