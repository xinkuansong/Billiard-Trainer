"""Check Swift source transformation, round trips, rejection and diagnostic code generation."""
from pathlib import Path
import os, subprocess, sys

here = Path(__file__).resolve().parent
ev = Path(os.environ["QIUJI_TEST_EVIDENCE"])
work = Path(os.environ["QIUJI_TEST_WORK"])
archive = Path("output/local-test-runs/ebffee573e61491fa5bcc3a20ba81b78/evidence")
for f,name in [("StaticClothIrradiance","W30"),("MobileRailAppearance","B3")]:
    import hashlib
    src = Path("CuePhys/Core/Scene", f + ".swift").read_text()
    assert hashlib.sha256((archive / (name+"-base.surface")).read_bytes()).hexdigest() in src
main = ev / "main.swift"
main.write_text('''
import Foundation
for key in ["W30","B3"] {
    let root = URL(fileURLWithPath: CommandLine.arguments[1])
    let base = try String(contentsOf: root.appendingPathComponent(key+"-base.surface"),encoding:.utf8)
    let actual = try String(contentsOf: root.appendingPathComponent(key+"-scalar.surface"),encoding:.utf8)
    precondition(ScalarCloth.replacing(base) == actual)
    precondition(ScalarCloth.restoring(actual) == base)
    precondition(ScalarCloth.replacing(actual) == nil && ScalarCloth.restoring(base) == nil)
    precondition(ScalarCloth.replacing(base + " ") == nil && ScalarCloth.restoring(actual + " ") == nil)
    precondition(ScalarCloth.replacing(base.replacingOccurrences(of:"0.985",with:"0.975")) == nil)
    print(key,"matches measured shader and original, rejects unknown inputs")
}
''')
subprocess.run(["xcrun","swiftc","-O","-module-cache-path",work/"mod",main,here/"ScalarCloth.swift",
                "-o",work/"check"],check=True)
subprocess.run([work/"check",archive],check=True)
subprocess.run([sys.executable,"-B",here/"device_probe.py","--check-only"],check=True)
