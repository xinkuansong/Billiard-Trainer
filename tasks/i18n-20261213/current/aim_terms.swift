// Compiled by check_aim_terms.py. CGPoint(x, y) represents SceneKit (X, Z) in metres.
typealias Calc = AngleSceneCalculator
let r = Double(Calc.ballRadius)
precondition(abs(r - 0.028575) < 1e-9)
let target = CGPoint(x: 0.21, y: -0.13)
let angles = (0...180).map { Double($0) / 2 } + [asin(0.25)*180 / .pi, asin(0.75)*180 / .pi]
var maxError = 0.0
var cases = 0
func compare(_ x: Double, _ y: Double) {
    precondition(x.isFinite && y.isFinite)
    maxError = max(maxError, abs(x-y))
}

for heading in [0.0, 0.7, -2.4] {
    let u = CGPoint(x: cos(heading), y: sin(heading))
    let normal = CGPoint(x: -u.y, y: u.x)
    for side in [-1.0, 1.0] {
        for angle in angles {
            let theta = angle * .pi / 180
            let pocket = heading + side * theta
            let g = CGPoint(x: target.x - 2*r*cos(pocket), y: target.y - 2*r*sin(pocket))
            let touch = CGPoint(x: (g.x+target.x)/2, y: (g.y+target.y)/2)
            let cue = CGPoint(x: g.x-0.35*u.x, y: g.y-0.35*u.y)
            let dir = CGPoint(x: g.x-cue.x, y: g.y-cue.y)
            let f = AimPointGeometry.aimPoint(lineOrigin: cue, direction: dir, targetCenter: target)
            let d = AimPointGeometry.offsetDistance(lineOrigin: cue, direction: dir, targetCenter: target)
            let signed = AimPointGeometry.signedOffset(lineOrigin: cue, direction: dir,
                                                      targetCenter: target, positiveNormal: normal)
            compare((f.x-g.x)*u.x + (f.y-g.y)*u.y, 2*r*cos(theta))
            compare((f.x-target.x)*u.x + (f.y-target.y)*u.y, 0)
            compare(signed, -side*d)
            compare(d/r, Calc.lateralDisplacement(cutAngle: angle))
            compare(1000*d, Calc.lateralDisplacementMM(cutAngle: angle, ballRadius: 1000*r))
            compare(hypot(touch.x-target.x, touch.y-target.y), r)
            let lateral = (touch.x-target.x)*normal.x + (touch.y-target.y)*normal.y
            compare(lateral, signed/2)
            compare(abs(lateral)/r, Calc.contactPointOffset(cutAngle: angle))
            compare((2*r-d)/(2*r), 1-sin(theta))
            cases += 1
        }
    }
}
let named = Calc.namedBallThicknesses
let languages: [[String: Any]] = CueLanguage.allCases.map { lang in
    ["code": lang.rawValue,
     "names": named.map { $0.displayName(in: lang) },
     "compact": named.map { lang.dynamicThickness($0.name, compact: true) },
     "spoken": named.map { lang.dynamicThickness($0.name) },
     "theory": [lang.text(.theoryT01Quarter), lang.text(.theoryT01CutQuarter), lang.text(.theoryT01Half),
                lang.text(.theoryT01ThreeQuarters), lang.text(.theoryT01CutThreeQuarters)],
     "points": [lang.text(.aimCenterF), lang.text(.aimCenterG), lang.text(.aimTouchTitle)],
     "definitions": [lang.text(.aimPointDefinition), lang.text(.aimTouchDefinition), lang.text(.chartDiameter)]]
}
let result: [String: Any] = [
    "languages": languages, "cases": cases, "maxError": maxError, "chart": Chart().entries,
    "fractions": named.map { [$0.overlap, $0.cutAngleDegrees, $0.dOverR] },
    "lookups": named.map { Calc.thicknessName(cutAngle: $0.cutAngleDegrees) },
    "legacy": [7.5,10].map { Calc.thicknessName(cutAngle: $0) }
]
print(String(decoding: try JSONSerialization.data(withJSONObject: result, options: [.sortedKeys]), as: UTF8.self))
