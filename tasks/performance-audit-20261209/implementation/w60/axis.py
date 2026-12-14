"""Check the added preflight against production P01 first-motion classification. No UI, no mocks."""
import json,sys,subprocess
from pathlib import Path
h=Path(__file__).resolve().parent
t=Path(sys.argv[1]).resolve()
work=Path((t/'run.txt').read_text().strip())/'work'
scene=(work/'source/CuePhys/Core/Scene/AngleSceneView.swift').read_text()
types=scene[scene.index('struct SurfacePanAxisLock {'):scene.index('// MARK: - Pan arbitration')]
assert 'var probe = P01PanInput(position: SIMD2(Float(start.x), Float(start.y)))' in scene
assert 'if case .aim = probe.move(to: SIMD2(Float(point.x), Float(point.y)), prefersAim: true)' in scene
src=types+'''
let inputs: [Float] = [0, 0.125, -0.125, 1, -1, 11.5, -11.5, .nan, .infinity]
let origin = SIMD2<Float>(422.5,366)
var count = 0
var eligible = 0
for scale: Float in [1,2,3] {
    for dx in inputs {
        for dy in inputs {
            let point = origin + SIMD2<Float>(dx,dy)
            var probe = P01PanInput(position: origin)
            var actual = P01PanInput(position: origin,aimReversalTolerance: 1 / scale)
            let screened = probe.move(to:point,prefersAim:true)
            let delivered = actual.move(to:point,prefersAim:true)
            precondition(screened == delivered)
            if case .aim(let d) = screened {
                precondition(d.isFinite && d != 0 && d == dx && abs(dx) >= abs(dy))
                eligible += 1
            }
            count += 1
        }
    }
}
print(count,eligible)
'''
f=work/'first.swift'
f.write_text(src)
n,k=map(int,subprocess.check_output(['xcrun','swift',f],text=True).split())
(h/'axis.json').write_text(json.dumps(dict(compared=n,valid=k,others=n-k),indent=1)+'\n')
print(n,k)
