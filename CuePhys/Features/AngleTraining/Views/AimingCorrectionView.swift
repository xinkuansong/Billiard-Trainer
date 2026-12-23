import SwiftUI
import SceneKit

/// 瞄准修正（问题集合 v12 Z1–Z3）：理想角度瞄准法 vs 真实物理偏差。
///
/// Z3：②③ 插图改为学区统一 `BTTableFigure` 语言；④ 加塞节 + ⑤ 求解对比 + 速查表；
/// 共享控件开放左右塞轴（打滑极限圆盘钳制）。数值真源 `AimingCorrectionMath`；
/// 定性符号以 `build/z1-evidence/` / `z2-evidence/` / `z3-evidence/` 草稿为准。
struct AimingCorrectionView: View {
    @Environment(\.cueLanguage) private var language
    @StateObject private var vm = AimingCorrectionViewModel()

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xxl) {
                introSection
                sharedControls
                idealVsRealitySection
                throwSection
                thicknessSection
                englishSection
                solverCompareSection
                crossRefsSection
                practiceCTASection
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxxxl)
            .learnDocumentWidth()
        }
        .background(.btBG)
        .background { DailyTableOrientation(landscape: false, allowsTabletRotation: true) }
        .learnReadingNavigation(title: language.text(.practiceHomeCorrection))
        .onAppear { vm.onAppear() }
    }

    // MARK: - ① 开篇

    private var introSection: some View {
        LearnDocSectionCard {
            Text(language.text(.adjustIntro))
                .font(.btTitle)
                .foregroundStyle(.btText)
                .accessibilityIdentifier("aimingCorrection.intro.title")

            LearnDocText.body(language.text(.adjustSources))

            LearnDocText.footnote(language.text(.adjustReference))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("aimingCorrection.intro")
    }

    // MARK: - Shared controls（力度 + 高低杆 + 左右塞）→ LearnControlStrip.LiveAxes

    private var sharedControls: some View {
        LearnControlStrip.LiveAxes(
            velocity: Binding(
                get: { vm.velocity },
                set: { vm.setVelocity($0) }
            ),
            spinYTier: Binding(
                get: { vm.spinYTier },
                set: { vm.setSpinYTier($0) }
            ),
            spinX: Binding(
                get: { vm.spinX },
                set: { vm.setSpinX($0) }
            ),
            spinXRange: -vm.spinXMaxAbs...max(vm.spinXMaxAbs, 1e-6),
            spinXDisabled: vm.spinXMaxAbs < 1e-4,
            footer: language.text(.adjustControlsGuide),
            velocityAccessibilityIdentifier: "aimingCorrection.velocitySlider",
            spinYAccessibilityIdentifier: "aimingCorrection.spinYPicker",
            spinXAccessibilityIdentifier: "aimingCorrection.spinXSlider"
        )
        .accessibilityIdentifier("aimingCorrection.controls")
    }

    // MARK: - ① Δ 实况图

    private var idealVsRealitySection: some View {
        LearnDocSectionCard(title: language.text(.adjustCompare)) {
            LearnDocText.body(language.text(.adjustCompareBody))

            DeltaAimFigure(snapshot: vm.snapshot, setup: vm.setup)
                .frame(height: 260)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityIdentifier("aimingCorrection.deltaFigure")

            if let snap = vm.snapshot {
                HStack {
                    Text(String(format: "Δ = %+.2f°", snap.aimOffsetDegrees))
                        .font(.system(size: 15, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.btPrimary)
                    Spacer()
                    Text("\(language.text(.dynamicCut)) ≈ \(String(format: "%.1f°", snap.cutAngleDeg))")
                        .font(.btCaption)
                        .foregroundStyle(.btText)
                }
                .padding(Spacing.md)
                .background(Color.btPrimaryMuted)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
                .accessibilityIdentifier("aimingCorrection.deltaReadout")
            } else if vm.isComputing {
                ProgressView()
                    .frame(maxWidth: .infinity)
            } else if let status = vm.statusText {
                Text(language.adjustmentStatus(status))
                    .font(.btCaption)
                    .foregroundStyle(.btWarning)
            }

            LearnDocText.footnote(language.text(.adjustPocket))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("aimingCorrection.section1")
    }

    // MARK: - ② 投掷效应

    private var throwSection: some View {
        LearnDocSectionCard {
            Text(language.text(.adjustThrow))
                .font(.btTitle)
                .foregroundStyle(.btText)
                .accessibilityIdentifier("aimingCorrection.section2.title")

            ThrowCollisionFigure(sample: vm.throwSample)
                .frame(height: 260)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityIdentifier("aimingCorrection.throwFigure")

            if let sample = vm.throwSample {
                HStack {
                    Text(language.adjustmentValue(.adjustThrowAngle, sample.throwDegrees, format: "%.2f"))
                        .font(.system(size: 15, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.btPrimary)
                    Spacer()
                    Text(language.adjustmentValue(.adjustSpeed, sample.velocity, format: "%.1f")
                            .replacingOccurrences(of: "{tier}", with: vm.spinYTier.adjustmentLabel(in: language)))
                        .font(.btCaption)
                        .foregroundStyle(.btText)
                }
                .padding(Spacing.md)
                .background(Color.btPrimaryMuted)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
                .accessibilityIdentifier("aimingCorrection.throwReadout")
            }

            VStack(alignment: .leading, spacing: Spacing.md) {
                LearnDocText.body(language.text(.adjustFrictionBody))
                LearnDocText.body(language.text(.adjustKinds))
                LearnDocText.body(language.text(.adjustConditions))
            }

            LearnDocText.footnote(language.text(.adjustBasics))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("aimingCorrection.section2")
    }

    // MARK: - ③ 高低杆改变有效厚度

    private var thicknessSection: some View {
        LearnDocSectionCard {
            Text(language.text(.adjustTipTitle))
                .font(.btTitle)
                .foregroundStyle(.btText)
                .accessibilityIdentifier("aimingCorrection.section3.title")

            ThicknessTripleFigure(triple: vm.thicknessTriple, active: vm.spinYTier)
                .frame(height: 260)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityIdentifier("aimingCorrection.thicknessFigure")

            if let triple = vm.thicknessTriple {
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    ForEach(triple.lanes, id: \.tier) { lane in
                        let biasLabel = language.text(lane.thicknessBiasDegrees >= 0 ? .adjustThin : .adjustFull)
                        HStack {
                            Text(lane.tier.adjustmentLabel(in: language))
                                .font(.btSubheadlineMedium)
                                .foregroundStyle(lane.tier == vm.spinYTier ? .btPrimary : .btText)
                                .frame(minWidth: 40, alignment: .leading)
                            Text(language.adjustmentValue(.adjustBias, lane.thicknessBiasDegrees, format: "%+0.2f")
                                                      .replacingOccurrences(of: "{side}", with: biasLabel))
                                .font(.system(size: 13, weight: .medium, design: .monospaced))
                                .foregroundStyle(.btText)
                            Spacer()
                        }
                    }
                }
                .padding(Spacing.md)
                .background(Color.btPrimaryMuted)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
                .accessibilityIdentifier("aimingCorrection.thicknessReadout")
            }

            VStack(alignment: .leading, spacing: Spacing.md) {
                LearnDocText.body(language.text(.adjustTipInput))
                LearnDocText.body(language.text(.adjustTipReadout))
                LearnDocText.body(language.text(.adjustTipState))
            }

            LearnDocText.footnote(language.text(.adjustChart))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("aimingCorrection.section3")
    }

    // MARK: - ④ 加塞：挤偏 + 弧线

    private var englishSection: some View {
        LearnDocSectionCard {
            Text(language.text(.adjustSpinTitle))
                .font(.btTitle)
                .foregroundStyle(.btText)
                .accessibilityIdentifier("aimingCorrection.section4.title")

            SquirtSwerveFigure(snapshot: vm.snapshot, setup: vm.setup)
                .frame(height: 280)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityIdentifier("aimingCorrection.englishFigure")

            if let snap = vm.snapshot {
                let swerve = AimingCorrectionMath.swerveLateralSigned(
                    segments: snap.preContactSegments
                )
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    HStack {
                        Text(language.adjustmentValue(.adjustSquirt, snap.squirtDegrees, format: "%+.2f"))
                            .font(.system(size: 14, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.btPrimary)
                        Spacer()
                        Text(language.adjustmentDirection(snap.squirtDegrees))
                            .font(.btCaption)
                            .foregroundStyle(.btText)
                    }
                    if let swerve {
                        Text(language.adjustmentDrift(meters: swerve.signedMeters, direction: swerve.signLabel))
                            .font(.system(size: 13, weight: .medium, design: .monospaced))
                            .foregroundStyle(.btText)
                    }
                }
                .padding(Spacing.md)
                .background(Color.btPrimaryMuted)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
                .accessibilityIdentifier("aimingCorrection.englishReadout")
            }

            VStack(alignment: .leading, spacing: Spacing.md) {
                LearnDocText.body(language.text(.adjustSquirtBody))
                LearnDocText.body(language.text(.adjustSwerveBody))
                LearnDocText.body(language.text(.adjustCombined))
            }

            LearnDocText.footnote(language.text(.adjustSpinLink))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("aimingCorrection.section4")
    }

    // MARK: - ⑤ 求解对比 + 速查表

    private var solverCompareSection: some View {
        LearnDocSectionCard {
            Text(language.text(.adjustSolverTitle))
                .font(.btTitle)
                .foregroundStyle(.btText)
                .accessibilityIdentifier("aimingCorrection.section5.title")

            SolverCompareFigure(comparison: vm.solveComparison, setup: vm.setup)
                .frame(height: 260)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityIdentifier("aimingCorrection.compareFigure")

            if let cmp = vm.solveComparison {
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    compareReadoutRow(
                        label: language.text(.adjustShotA),
                        degrees: cmp.a.aimOffsetDegrees,
                        color: .btPrimary
                    )
                    compareReadoutRow(
                        label: language.text(.adjustShotB),
                        degrees: cmp.b.aimOffsetDegrees,
                        color: .btWarning
                    )
                }
                .padding(Spacing.md)
                .background(Color.btPrimaryMuted)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
                .accessibilityIdentifier("aimingCorrection.compareReadout")
            }

            LearnDocText.body(language.text(.adjustSolverBody))

            Text(language.text(.adjustChecklist))
                .font(.btSubheadlineMedium)
                .foregroundStyle(.btText)
                .accessibilityIdentifier("aimingCorrection.quickref.title")

            VStack(spacing: Spacing.sm) {
                quickRefRow(.adjustLight, .adjustLightEffect, .adjustLightNote)
                quickRefRow(.dynamicCut, .adjustCutEffect, .adjustCutNote)
                quickRefRow(.sceneTipHigh, .adjustHighEffect, .adjustHighNote)
                quickRefRow(.sceneTipLow, .adjustLowEffect, .adjustLowNote)
                quickRefRow(.sceneTipLeft, .adjustLeftEffect, .adjustLeftNote)
                quickRefRow(.adjustInitial, .adjustInitialEffect, .adjustInitialNote)
                quickRefRow(.adjustCurve, .adjustCurveEffect, .adjustCurveNote)
            }
            .accessibilityIdentifier("aimingCorrection.quickref")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("aimingCorrection.section5")
    }

    private func compareReadoutRow(label: String, degrees: Float, color: Color) -> some View {
        HStack {
            Text(label)
                .font(.btCaption)
                .foregroundStyle(color)
            Spacer()
            Text(String(format: "Δ = %+.2f°", degrees))
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundStyle(.btText)
        }
    }

    private func quickRefRow(_ condition: CueLanguage.Key, _ conclusion: CueLanguage.Key, _ note: CueLanguage.Key) -> some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            Text(language.text(condition))
                .font(.btSubheadlineMedium)
                .foregroundStyle(.btPrimary)
                .frame(width: 72, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(language.text(conclusion))
                    .font(.btCaption)
                    .foregroundStyle(.btText)
                Text(language.text(note))
                    .font(.btCaption)
                    .foregroundStyle(.btTextSecondary)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: - Cross refs

    /// D-v14-6：页末大卡 ≤2（学→练优先）；同「学」互链改文字行。
    private var crossRefsSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.theoryRelatedPages))
                .font(.btTitle)
                .foregroundStyle(.btText)

            LearnDocTextLink(
                title: language.text(.practiceHomeAiming),
                subtitle: language.text(.adjustAimLink),
                route: .aimingPrinciple
            )

            LearnDocTextLink(
                title: language.text(.practiceHomeMethods),
                subtitle: language.text(.adjustMethodsLink),
                route: .aimingMethods
            )

            LearnDocTextLink(
                title: language.text(.practiceHomeSpin),
                subtitle: language.text(.adjustSpinDetail),
                route: .spinAndEnglish
            )
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("aimingCorrection.crossRefs")
    }

    // MARK: - ⑥ 导流

    private var practiceCTASection: some View {
        LearnDocSectionCard {
            Text(language.text(.adjustPractice))
                .font(.btTitle)
                .foregroundStyle(.btText)
                .accessibilityIdentifier("aimingCorrection.section6.title")

            LearnDocText.body(language.text(.adjustPracticeGuide).replacingOccurrences(of: "{page}", with: language.text(.proBenefitSolver)))

            PracticeCTA(
                title: language.text(.proBenefitSolver),
                destination: language.text(.adjustSolverCTA),
                route: .positionPlaySolver
            )

            PracticeCTA(
                title: language.text(.adjustDrill),
                destination: language.text(.adjustDrillDetail),
                route: .drillDetail("drill_c073")
            )
            .accessibilityIdentifier("aimingCorrection.squirtDrillCTA")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("aimingCorrection.section6")
    }
}

// MARK: - Shared geometry helpers

private func extend(from: SCNVector3, dir: SCNVector3, meters: Float) -> SCNVector3 {
    let len = sqrtf(dir.x * dir.x + dir.z * dir.z)
    guard len > 1e-9 else { return from }
    let ux = dir.x / len, uz = dir.z / len
    return SCNVector3(from.x + ux * meters, from.y, from.z + uz * meters)
}

private func alongLabel(from a: CGPoint, to b: CGPoint,
                        t: CGFloat, offset: CGFloat) -> CGPoint {
    let pt = CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    let dx = b.x - a.x, dy = b.y - a.y
    let len = max(sqrt(dx * dx + dy * dy), 0.001)
    return CGPoint(x: pt.x - dy / len * offset, y: pt.y + dx / len * offset)
}

// Position captions independently of the paths. The same measured layout as
// the parallel-aim figure keeps longer translations inside the close-up.
private func correctionTag(_ text: String, at point: CGPoint, dx: CGFloat = 0, dy: CGFloat = 0,
                           color: Color = .white.opacity(0.9)) -> some View {
    TheoryCueLabelLayout(target: CGPoint(x: point.x + dx, y: point.y + dy)) {
        BTFigureTag(text: text, color: color)
    }
}

// MARK: - Δ figure（①）

private struct DeltaAimFigure: View {
    let snapshot: AimingCorrectionMath.Snapshot?
    let setup: AimingCorrectionMath.TeachingSetup

    var body: some View {
        let closeCenter = CGPoint(x: CGFloat(setup.cue.x + setup.target.x) / 2,
                                  y: CGFloat(setup.cue.z + setup.target.z) / 2)
        BTTableFigure(orientation: .landscape,
                      closeup: (center: closeCenter, halfHeight: 0.38)) { proj in
            BTFigureBall(number: 1, diameter: proj.ballDiameter)
                .position(proj.point(setup.target))
            BTFigureBall(diameter: proj.ballDiameter)
                .position(proj.point(setup.cue))

            if let snap = snapshot {
                let cue = setup.cue
                let geoEnd = extend(from: cue, dir: snap.geometricAimDir, meters: 0.45)
                let solEnd = extend(from: cue, dir: snap.solvedAimDir, meters: 0.45)

                dashedLine(proj: proj, from: cue, to: geoEnd, color: FigureLine.hint)
                Path { p in
                    p.move(to: proj.point(cue))
                    p.addLine(to: proj.point(solEnd))
                }
                .stroke(FigureLine.actual, style: StrokeStyle(lineWidth: proj.lineMainWidth, lineCap: .round))

                BTGhostCircle(diameter: proj.ballDiameter, showsAimPoint: true)
                    .position(proj.point(snap.ghost))

                BTFigureTag(text: "Δ", color: FigureLine.actual)
                    .position(alongLabel(from: proj.point(geoEnd),
                                         to: proj.point(solEnd), t: 0.5, offset: 0))
                    .offset(y: 26)
            }
        }
    }

    @ViewBuilder
    private func dashedLine(proj: TableFigureProjection,
                            from: SCNVector3, to: SCNVector3,
                            color: Color) -> some View {
        let a = proj.point(from)
        let b = proj.point(to)
        Path { p in
            p.move(to: a)
            p.addLine(to: b)
        }
        .stroke(color, style: StrokeStyle(lineWidth: max(1.2, proj.lineHintWidth),
                                          lineCap: .round,
                                          dash: [5, 4]))
    }
}

// MARK: - ② Throw collision（BTTableFigure closeup）

private struct ThrowCollisionFigure: View {
    @Environment(\.cueLanguage) private var language
    let sample: AimingCorrectionMath.ThrowDiagramSample?

    /// Δ 夸大倍率上限（视觉可读；读数仍用真实 throwDegrees）。
    /// 大 Δ（如加塞后 10°+）时按 maxDisplayDeg 收缩倍率，避免离开线转出画面。
    private let exaggerate: Float = 8
    private let maxDisplayDeg: Float = 26

    var body: some View {
        // The backdrop keeps its first projection until the view changes size.
        // Wait for the contact point so a late sample cannot leave it centered on the 1-ball.
        if let sample {
            let center = CGPoint(x: CGFloat(sample.contactPoint.x), y: CGFloat(sample.contactPoint.z))
            BTTableFigure(orientation: .landscape,
                          closeup: (center: center, halfHeight: 0.14)) { proj in
                // 坐标契约回显（Z3 风格迁移）：
                // SceneKit 水平面 X–Z，+Y 朝上。BTTableFigure landscape：
                //   x_n ∝ +X，y_n ∝ +Z（SwiftUI y 向下 ⇒ 屏上向上 = 世界 −Z）。
                // 与 Z2 裸 Canvas 示意帧（x_s=X、y_s=−Z）不同——本图偏转在世界系
                // 用 pot.rotatedY(signed×夸大) 完成后再 proj.point，禁止屏上手性翻号。
                let ghost = sample.ghost
                let target = sample.target
                let contact = sample.contactPoint
                let lineM: Float = 0.22
                let potEnd = extend(from: target, dir: sample.potDir, meters: lineM)
                let signed = AimingCorrectionMath.signedAngleXZ(
                    from: sample.potDir, to: sample.objPostDir
                )
                let signedDeg = abs(signed) * 180 / .pi
                let effExaggerate = max(1, min(exaggerate, maxDisplayDeg / max(signedDeg, 0.05)))
                let leaveDir = sample.potDir.rotatedY(signed * effExaggerate)
                let leaveEnd = extend(from: target, dir: leaveDir, meters: lineM)
                let frEnd = extend(from: contact, dir: sample.frictionTangentDir, meters: 0.06)

                // Ideal pot (dashed) + actual leave (solid, exaggerated)
                Path { p in
                    p.move(to: proj.point(target))
                    p.addLine(to: proj.point(potEnd))
                }
                .stroke(FigureLine.pot(number: 1).opacity(0.9),
                        style: StrokeStyle(lineWidth: proj.lineMainWidth, dash: [5, 4]))

                Path { p in
                    p.move(to: proj.point(target))
                    p.addLine(to: proj.point(leaveEnd))
                }
                .stroke(FigureLine.actual,
                        style: StrokeStyle(lineWidth: proj.lineMainWidth + 0.4, lineCap: .round))

                // Friction arrow (token color; Path only — no Text labels)
                frictionArrow(proj: proj, from: contact, to: frEnd)

                BTGhostCircle(diameter: proj.ballDiameter, showsAimPoint: false)
                    .position(proj.point(ghost))
                BTFigureBall(number: 1, diameter: proj.ballDiameter)
                    .position(proj.point(target))
                BTContactDot(diameter: max(5, proj.ballDiameter * 0.22))
                    .position(proj.point(contact))

                // The angle is exaggerated, so the top edge is not a safe
                // anchor for the outgoing path. Keep each caption on its own row.
                let collision = proj.point(contact)
                correctionTag(language.text(.aimContactTag), at: collision,
                              dx: -7, dy: -66, color: FigureLine.contact)
                let actualAbove = proj.point(leaveEnd).y <= proj.point(potEnd).y
                correctionTag(language.text(.adjustIdeal),
                              at: directionLabel(proj.point(target), proj.point(potEnd), above: !actualAbove),
                              color: FigureLine.pot(number: 1))
                correctionTag(language.text(.adjustActual),
                              at: directionLabel(proj.point(target), proj.point(leaveEnd), above: actualAbove),
                              color: FigureLine.actual)
                let arrow = proj.point(frEnd)
                correctionTag(language.text(.adjustFriction), at: arrow,
                              dx: arrow.x < collision.x ? -39 : 39, dy: 13, color: FigureLine.effect)
                correctionTag(language.text(.adjustEnlarge).replacingOccurrences(
                    of: "{value}", with: String(max(1, Int(effExaggerate.rounded())))),
                    at: CGPoint(x: 49, y: 19), color: FigureLine.contact)
                correctionTag(language.text(.tableGhost), at: proj.point(ghost),
                              dy: proj.ballDiameter / 2 + 14, color: FigureLine.ghost)
                correctionTag(language.text(.tableObjectBall), at: proj.point(target),
                              dx: 41, dy: proj.ballDiameter / 2 + 14)
            }
        } else {
            Color.btTableFelt.overlay { ProgressView().tint(.white.opacity(0.5)) }
        }
    }

    private func directionLabel(_ start: CGPoint, _ end: CGPoint, above: Bool) -> CGPoint {
        let rise = (start.y - end.y) / max(1, hypot(end.x - start.x, end.y - start.y))
        return alongLabel(from: start, to: end, t: above ? 0.46 : 0.43,
                          offset: above ? -38 : 28 + 24 * rise)
    }

    @ViewBuilder
    private func frictionArrow(proj: TableFigureProjection,
                               from: SCNVector3, to: SCNVector3) -> some View {
        let a = proj.point(from)
        let b = proj.point(to)
        Path { p in
            p.move(to: a)
            p.addLine(to: b)
            let angle = atan2(b.y - a.y, b.x - a.x)
            let head: CGFloat = 7
            p.move(to: b)
            p.addLine(to: CGPoint(x: b.x - head * cos(angle - 0.4),
                                  y: b.y - head * sin(angle - 0.4)))
            p.move(to: b)
            p.addLine(to: CGPoint(x: b.x - head * cos(angle + 0.4),
                                  y: b.y - head * sin(angle + 0.4)))
        }
        .stroke(FigureLine.effect, style: StrokeStyle(lineWidth: 2, lineCap: .round))
    }
}

// MARK: - ③ Thickness triple（单图三线，参照 SeparationPathsFigure）

private struct ThicknessTripleFigure: View {
    @Environment(\.cueLanguage) private var language
    let triple: AimingCorrectionMath.ThicknessTriple?
    let active: AimingCorrectionMath.SpinYTier

    private let exaggerate: Float = 10
    private let maxDisplayDeg: Float = 32

    var body: some View {
        let setup = AimingCorrectionMath.teachingSetup()
        let closeCenter = CGPoint(x: CGFloat(setup.target.x) + 0.02,
                                  y: CGFloat(setup.target.z) + 0.04)
        BTTableFigure(orientation: .landscape,
                      closeup: (center: closeCenter, halfHeight: 0.28)) { proj in
            let target = setup.target
            let d = proj.ballDiameter
            let lineM: Float = 0.32

            if let triple {
                let potEnd = extend(from: target, dir: triple.potDir, meters: lineM)
                Path { p in
                    p.move(to: proj.point(target))
                    p.addLine(to: proj.point(potEnd))
                }
                .stroke(FigureLine.pot(number: 1),
                        style: StrokeStyle(lineWidth: proj.lineMainWidth, dash: [5, 3]))

                let midBias = triple.mid?.thicknessBiasDegrees
                // 三档共用同一夸大倍率（保持相对差真实）；大 Δ 时收缩，避免线转出画面。
                let maxAbsDeg = triple.lanes
                    .map { abs(AimingCorrectionMath.signedAngleXZ(from: triple.potDir, to: $0.objPostDir)) * 180 / .pi }
                    .max() ?? 0
                let effExaggerate = max(1, min(exaggerate, maxDisplayDeg / max(maxAbsDeg, 0.05)))
                ForEach(triple.lanes, id: \.tier) { lane in
                    let signed = AimingCorrectionMath.signedAngleXZ(
                        from: triple.potDir, to: lane.objPostDir
                    )
                    let leaveDir = triple.potDir.rotatedY(signed * effExaggerate)
                    let leaveEnd = extend(from: target, dir: leaveDir, meters: lineM)
                    let isActive = lane.tier == active
                    let color = laneColor(lane.tier)
                    Path { p in
                        p.move(to: proj.point(target))
                        p.addLine(to: proj.point(leaveEnd))
                    }
                    .stroke(color.opacity(isActive ? 1 : 0.85),
                            style: StrokeStyle(
                                lineWidth: isActive ? proj.lineMainWidth : proj.lineHintWidth,
                                lineCap: .round
                            ))
                    if isActive {
                        // Leave the full fan of possible paths visible to the right.
                        correctionTag(relLabel(lane: lane, midBias: midBias),
                                      at: proj.point(target), dx: -26, dy: -65, color: color)
                    }
                }

                BTFigureBall(number: 1, diameter: d).position(proj.point(target))
                // In this landscape diagram world +Z points down. Put the
                // pocket-line caption below the lowest displayed path.
                let lowestZ = triple.lanes.reduce(triple.potDir.z) { lowest, lane in
                    let angle = AimingCorrectionMath.signedAngleXZ(from: triple.potDir, to: lane.objPostDir)
                    return max(lowest, triple.potDir.rotatedY(angle * effExaggerate).z)
                }
                correctionTag(language.text(.theoryObjectTag), at: proj.point(target),
                              dx: 92, dy: 22 + 60 * CGFloat(lowestZ), color: FigureLine.pot(number: 1))
                BTFigureTag(text: language.text(.tableObjectBall))
                    .position(x: proj.point(target).x,
                              y: proj.point(target).y + d / 2 + 14)
            } else {
                ProgressView().tint(.white.opacity(0.5))
            }
        }
    }

    private func laneColor(_ tier: AimingCorrectionMath.SpinYTier) -> Color {
        switch tier {
        case .low: return FigureLine.effect
        case .mid: return FigureLine.separation
        case .high: return FigureLine.follow
        }
    }

    /// 相对中杆的定性标签（由实况 bias 比较，不硬编码高/低杆结论）。
    private func relLabel(lane: AimingCorrectionMath.ThicknessLane,
                          midBias: Float?) -> String {
        if lane.tier == .mid { return language.text(.adjustBase) }
        guard let mid = midBias else { return lane.tier.adjustmentLabel(in: language) }
        let d = lane.thicknessBiasDegrees - mid
        if abs(d) < 0.005 { return language.text(.adjustNearCenter) }
        return language.text(d > 0 ? .adjustThinner : .adjustFuller)
    }
}

// MARK: - ④ Squirt + Swerve overhead

private struct SquirtSwerveFigure: View {
    @Environment(\.cueLanguage) private var language
    let snapshot: AimingCorrectionMath.Snapshot?
    let setup: AimingCorrectionMath.TeachingSetup

    var body: some View {
        let mid = SCNVector3(
            (setup.cue.x + setup.target.x) * 0.5,
            setup.surfaceY,
            (setup.cue.z + setup.target.z) * 0.5
        )
        let closeCenter = CGPoint(x: CGFloat(mid.x), y: CGFloat(mid.z))
        BTTableFigure(orientation: .landscape,
                      closeup: (center: closeCenter, halfHeight: 0.42)) { proj in
            let d = proj.ballDiameter
            BTFigureBall(number: 1, diameter: d).position(proj.point(setup.target))
            BTFigureBall(diameter: d).position(proj.point(setup.cue))

            if let snap = snapshot {
                // Aim line: solved aim through cue, extend both ways
                let aimFwd = extend(from: setup.cue, dir: snap.solvedAimDir, meters: 0.55)
                let aimBack = extend(from: setup.cue, dir: snap.solvedAimDir, meters: -0.18)
                Path { p in
                    p.move(to: proj.point(aimBack))
                    p.addLine(to: proj.point(aimFwd))
                }
                .stroke(FigureLine.aim,
                        style: StrokeStyle(lineWidth: proj.lineHintWidth, dash: [4, 3]))

                // Pre-contact curve
                let pts = AimingCorrectionMath.samplePreContactPath(snap.preContactSegments)
                if pts.count >= 2 {
                    Path { p in
                        p.move(to: proj.point(pts[0]))
                        for i in 1..<pts.count {
                            p.addLine(to: proj.point(pts[i]))
                        }
                    }
                    .stroke(FigureLine.actual,
                            style: StrokeStyle(lineWidth: proj.lineMainWidth, lineCap: .round))
                }

                BTGhostCircle(diameter: d, showsAimPoint: true)
                    .position(proj.point(snap.ghost))

                BTFigureTag(text: language.text(.settingsAimLine), color: FigureLine.aim)
                    .position(alongLabel(from: proj.point(aimBack),
                                         to: proj.point(aimFwd), t: 0.34, offset: -25))
                BTFigureTag(text: language.text(.adjustRealPath), color: FigureLine.actual)
                    .position(pts.count >= 2
                              ? alongLabel(from: proj.point(pts[0]),
                                           to: proj.point(pts[pts.count / 2]),
                                           t: 0.8, offset: 22)
                              : proj.point(setup.cue))
                BTFigureTag(text: language.text(.tableGhost), color: FigureLine.ghost)
                    .position(x: proj.point(snap.ghost).x,
                              y: proj.point(snap.ghost).y - d / 2 - 22)
                if abs(snap.squirtDegrees) > 0.05 {
                    BTFigureTag(
                        text: language.adjustmentValue(.adjustTag, snap.squirtDegrees, format: "%+.1f"),
                        color: FigureLine.effect
                    )
                    .position(x: proj.point(setup.cue).x,
                              y: proj.point(setup.cue).y + d / 2 + 37)
                }
            } else {
                ProgressView().tint(.white.opacity(0.5))
            }
        }
    }
}

// MARK: - ⑤ Solver compare

private struct SolverCompareFigure: View {
    @Environment(\.cueLanguage) private var language
    let comparison: AimingCorrectionMath.SolveComparison?
    let setup: AimingCorrectionMath.TeachingSetup

    var body: some View {
        let closeCenter = CGPoint(x: CGFloat(setup.cue.x + setup.target.x) / 2,
                                  y: CGFloat(setup.cue.z + setup.target.z) / 2)
        BTTableFigure(orientation: .landscape,
                      closeup: (center: closeCenter, halfHeight: 0.40)) { proj in
            let d = proj.ballDiameter
            BTFigureBall(number: 1, diameter: d).position(proj.point(setup.target))
            BTFigureBall(diameter: d).position(proj.point(setup.cue))

            if let cmp = comparison {
                let cue = setup.cue
                let geoEnd = extend(from: cue, dir: cmp.a.geometricAimDir, meters: 0.48)
                let aEnd = extend(from: cue, dir: cmp.a.solvedAimDir, meters: 0.48)
                let bEnd = extend(from: cue, dir: cmp.b.solvedAimDir, meters: 0.48)

                Path { p in
                    p.move(to: proj.point(cue))
                    p.addLine(to: proj.point(geoEnd))
                }
                .stroke(FigureLine.hint,
                        style: StrokeStyle(lineWidth: proj.lineHintWidth, dash: [5, 4]))

                Path { p in
                    p.move(to: proj.point(cue))
                    p.addLine(to: proj.point(aEnd))
                }
                .stroke(FigureLine.actual,
                        style: StrokeStyle(lineWidth: proj.lineMainWidth, lineCap: .round))

                Path { p in
                    p.move(to: proj.point(cue))
                    p.addLine(to: proj.point(bEnd))
                }
                .stroke(FigureLine.effect,
                        style: StrokeStyle(lineWidth: proj.lineMainWidth, lineCap: .round))

                BTGhostCircle(diameter: d, showsAimPoint: true)
                    .position(proj.point(cmp.a.ghost))

                BTFigureTag(text: language.text(.historyGeometry), color: FigureLine.hint)
                    .position(alongLabel(from: proj.point(cue),
                                         to: proj.point(geoEnd), t: 0.77, offset: -48))
                BTFigureTag(
                    text: String(format: "A Δ%+.1f°", cmp.a.aimOffsetDegrees),
                    color: FigureLine.actual
                )
                .position(alongLabel(from: proj.point(cue),
                                     to: proj.point(aEnd), t: 0.68, offset: 23))
                BTFigureTag(
                    text: String(format: "B Δ%+.1f°", cmp.b.aimOffsetDegrees),
                    color: FigureLine.effect
                )
                .position(alongLabel(from: proj.point(cue),
                                     to: proj.point(bEnd), t: 0.36, offset: -24))
            } else {
                ProgressView().tint(.white.opacity(0.5))
            }
        }
    }
}

#Preview("Light") {
    NavigationStack { AimingCorrectionView() }
}

#Preview("Dark") {
    NavigationStack { AimingCorrectionView() }
        .preferredColorScheme(.dark)
}

extension CueLanguage {
    func adjustmentStatus(_ source: String) -> String {
        source == "当前参数下几何不可行" ? text(.adjustInfeasible) : source
    }

    func adjustmentValue(_ key: Key, _ value: Float, format: String) -> String {
        text(key).replacingOccurrences(of: "{value}", with: String(format: format, value))
    }

    // Squirt and the subsequent drift use different positive axes.
    func adjustmentDirection(_ degrees: Float) -> String {
        text(degrees < -0.01 ? .adjustNegative : degrees > 0.01 ? .adjustPositive : .adjustNoSquirt)
    }

    func adjustmentDrift(meters: Float, direction: String) -> String {
        let side: String
        switch direction {
        case "近似直": side = text(.adjustStraight)
        case "向右弯": side = text(.adjustBendRight)
        case "向左弯": side = text(.adjustBendLeft)
        default: side = direction
        }
        return adjustmentValue(.adjustDrift, meters * 1000, format: "%+.1f")
            .replacingOccurrences(of: "{side}", with: side)
    }
}
