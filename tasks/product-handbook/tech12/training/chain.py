"""Run the production planar engine with an iOS Float vector storage adapter."""
from pathlib import Path
import hashlib, subprocess, sys
core = Path("CuePhys/Core")
def source(path):
    b = path.read_bytes()
    print(path.resolve().relative_to(Path.cwd()),hashlib.sha256(b).hexdigest(),flush=True)
    return b.decode()
code = """import Foundation
import simd
typealias SCNVector4=SIMD4<Float>
struct SCNVector3: Equatable, Sendable {
    var x:Float; var y:Float; var z:Float
    init(_ x:Float=0,_ y:Float=0,_ z:Float=0){self.x=x;self.y=y;self.z=z}
}
let SCNVector3Zero=SCNVector3()
"""
for f in "SCNVector3+Physics BTPhysicsConstants PhysicsEvent BallMotionState CueBallStrike CollisionDetector CollisionResolver EngineNumerics EventCache AnalyticalMotion QuarticSolver Han2005CushionModel PerformanceProfiler TableGeometry TableGeometry+CuePhys TrajectoryRecorder EventDrivenEngine".split():
    s = source(core/"Physics"/(f+".swift"))
    if f == 'CollisionResolver':
        s = s[:s.index("    // MARK: - SCNNode Wrapper")] + s[s.index("    // MARK: - Private Helpers"):]
    if f == 'EventDrivenEngine':
        assert 'static let appDefault: SimulationModel = .planarReference' in s
        s = (s[:s.index("    enum SimulationModel")] + s[s.index("    // Ball states indexed"):s.index("    private var localOwnership")]
             + s[s.index("    private var ballInputRevision"):s.index("    struct LocalPlanarContact")] + s[s.index("    // Table geometry bounds"):])
    code += s.replace("import SceneKit","") + "\n"
spatial=source(Path("CuePhys/Features/SpatialPractice/SpatialPracticeGeometry.swift"))
code += spatial[spatial.index("extension PocketContactResponse {"):]
angle=source(core/"Scene"/"AngleSceneCalculator.swift")
code += angle[angle.index("enum AngleSceneCalculator {"):angle.index("    /// d/R =")] + "}\n"
board,=Path("CuePhys/Resources/DrillBoards").glob("drill_c042__manual01-*.json")
code += 'let json = #"""\n' + source(board) + '\n"""#\n'
board2,=Path("CuePhys/Resources/DrillBoards").glob("drill_c042__manual02-*.json")
code += 'let secondJSON = #"""\n' + source(board2) + '\n"""#\n'
probe=source(Path(__file__).with_name("probe.swift.in"))
if sys.argv[1:] == []:
    code += 'let routes = #"""\n' + source(Path(__file__).with_name("inputs.json")) + '\n"""#\n'
    handoff=source(Path(__file__).with_name("handoff.swift.in"))
    probe = probe[:probe.index("var stops=")] + handoff[:handoff.index("let seventh =")] + source(Path(__file__).with_name("verify.swift.in"))
elif sys.argv[1:] == ["--handoff"]:
    probe = probe[:probe.index('var stops=')] + source(Path(__file__).with_name("handoff.swift.in"))
elif sys.argv[1:] != ["--strict-search"]:
    raise SystemExit("Expected --strict-search, --handoff or no option")
code += probe
subprocess.run(["swift","-module-cache-path","/private/tmp/handbook-tech-training-module-cache","-"],input=code,text=True,check=True)
