import SwiftUI
import SceneKit

/// 瞄准方法（问题集合 v11 Y1，返工 r1 / FL-026）：按 §2.1 v11.2 用户原意口径——
/// ① 管道瞄准法：瞄准线与进球线各扩成半径 R 的管道，两管道外切处 = 接触点 Q；
/// ② 接触点瞄准法（点对点）：连接 Pt / Pc，击球把两点碰到一起；
/// ③ 平行线瞄准法：过母球心作接触点连线的平行线即瞄准方向。
/// 三节共享切角 θ 滑杆（5°–75°，默认 30° = 半球）；几何唯一真源
/// `AimingMethodsGeometry`（恒等式 Pc→Pt ≡ G−C，数值草稿 build/y1-evidence/）。
/// 厚薄数值真源 `AngleSceneCalculator.NamedBallThickness`；θ↔瞄准点速查与
/// 「接触点≠瞄准点」误区交叉引用「瞄准点对照表」「瞄准原理」，本页不重复成段。
struct AimingMethodsView: View {
    @Environment(\.cueLanguage) private var language
    /// 共享切角 θ（三法节联动）；默认 30° = `NamedBallThickness.halfBall`。
    @State private var cutAngleDeg: Double = AngleSceneCalculator.halfBall.cutAngleDegrees

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xxl) {
                introSection
                LearnControlStrip.Theta(
                    cutAngleDeg: $cutAngleDeg,
                    caption: language.text(.methodGuide),
                    accessibilityIdentifier: "aimingMethods.thetaSlider"
                )
                PipeMethodSection(cutAngleDeg: cutAngleDeg)
                ContactMethodSection(cutAngleDeg: cutAngleDeg)
                ParallelMethodSection(cutAngleDeg: cutAngleDeg)
                overlapSection(cutAngleDeg: cutAngleDeg)
                crossRefsSection
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxxxl)
            .learnDocumentWidth()
        }
        .background(.btBG)
        .background { DailyTableOrientation(landscape: false, allowsTabletRotation: true) }
        .learnReadingNavigation(title: language.text(.practiceHomeMethods))
    }

    // MARK: - Intro + shared θ

    private var introSection: some View {
        LearnDocSectionCard(title: language.text(.methodIntro)) {
            LearnDocText.body(language.text(.methodIntroDetail))
            LearnDocText.body(language.text(.methodScope))

            VStack(alignment: .leading, spacing: Spacing.sm) {
                methodSummaryRow(language.text(.methodPaths), language.text(.methodPathsBody))
                methodSummaryRow(language.text(.methodPointsTitle), language.text(.methodPointsBody))
                methodSummaryRow(language.text(.methodLines), language.text(.methodLinesBody))
            }

            // A6：本页符号图例（子集与 SPEC §8.8 一致）。
            symbolLegend
                .accessibilityIdentifier("aimingMethods.symbolLegend")
        }
    }

    /// A6：开篇符号图例——仅本页出场符号，口径对齐 SPEC §8.8。
    private var symbolLegend: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(language.text(.methodLegend))
                .font(.btCaption)
                .fontWeight(.semibold)
                .foregroundStyle(.btText)
            symbolLegendRow("θ", language.text(.methodTheta))
            symbolLegendRow("φ", language.text(.methodPhi))
            symbolLegendRow("Q", language.text(.methodQ))
            symbolLegendRow("Pt", language.text(.methodPt))
            symbolLegendRow("Pc", language.text(.methodPc))
            symbolLegendRow("G", language.text(.methodG))
            symbolLegendRow("C", language.text(.methodC))
            symbolLegendRow(language.text(.methodTube), language.text(.methodR))
        }
        .padding(Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.btBG.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
    }

    private func symbolLegendRow(_ symbol: String, _ desc: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            Text(symbol)
                .font(.btCaption)
                .fontWeight(.semibold)
                .foregroundStyle(.btPrimary)
                .frame(width: language == .english ? 40 : 28, alignment: .leading)
            Text(desc)
                .font(.btCaption)
                .foregroundStyle(.btText)
        }
    }

    private func methodSummaryRow(_ term: String, _ desc: String) -> some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            Text(term)
                .font(.btSubheadlineMedium)
                .foregroundStyle(.btPrimary)
                .frame(width: language == .english ? 96 : 72, alignment: .leading)
            Text(desc)
                .font(.btCaption)
                .foregroundStyle(.btText)
        }
    }

    /// D-v13-3：节内小读数（非 sticky），滑杆滚出视野后仍可知当前 θ。
    fileprivate static func sectionThetaReadout(_ cutAngleDeg: Double, in language: CueLanguage) -> some View {
        Text(language.text(.methodCurrentCut).replacingOccurrences(of: "{value}", with: String(Int(cutAngleDeg))))
            .fixedSize(horizontal: true, vertical: false)
            .font(.btCaption)
            .fontWeight(.medium)
            .foregroundStyle(.btText)
            .monospacedDigit()
            .accessibilityIdentifier("aimingMethods.sectionTheta")
    }

    // MARK: - 补充：重合比例法（厚薄法）

    private func overlapSection(cutAngleDeg: Double) -> some View {
        let nearest = AngleSceneCalculator.namedBallThickness(
            cutAngleDegrees: cutAngleDeg, tolerance: 2.5)
        return LearnDocSectionCard {
            HStack(alignment: .firstTextBaseline) {
                Text(language.text(.methodOverlapTitle))
                    .font(.btTitle)
                    .foregroundStyle(.btText)
                Spacer(minLength: Spacing.sm)
                AimingMethodsView.sectionThetaReadout(cutAngleDeg, in: language)
            }

            OverlapAimingFigure(cutAngleDeg: cutAngleDeg)
                .frame(height: 200)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("aimingMethods.overlap.figure")

            LearnDocText.body(language.text(.methodOverlapDetail))

            VStack(alignment: .leading, spacing: Spacing.sm) {
                thicknessRow(AngleSceneCalculator.threeQuarterBall, highlighted: nearest?.name)
                thicknessRow(AngleSceneCalculator.halfBall, highlighted: nearest?.name)
                thicknessRow(AngleSceneCalculator.quarterBall, highlighted: nearest?.name)
            }
            .accessibilityIdentifier("aimingMethods.overlap.table")

            LearnDocText.footnote(language.text(.methodOverlapNote))
        }
    }

    private func thicknessRow(_ t: AngleSceneCalculator.NamedBallThickness,
                              highlighted: String?) -> some View {
        let angleText = t.cutAngleDegrees == t.cutAngleDegrees.rounded()
            ? "\(Int(t.cutAngleDegrees))°"
            : String(format: "%.1f°", t.cutAngleDegrees)
        let dText = t.dOverR == t.dOverR.rounded()
            ? String(format: "%.0f", t.dOverR)
            : String(format: "%.2f", t.dOverR)
        let isOn = highlighted == t.name
        return HStack(spacing: Spacing.sm) {
            Text(language.dynamicThickness(t.name, compact: true))
                .accessibilityLabel(t.displayName(in: language))
                .font(.btSubheadlineMedium)
                .foregroundStyle(isOn ? .btPrimary : .btText)
                .frame(width: 64, alignment: .leading)
            Text("\(language.text(.atlasCutShort)) \(angleText)")
                .font(.btCaption)
                .foregroundStyle(.btText)
            Spacer()
            Text("d/R \(dText)")
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .foregroundStyle(.btText)
            if isOn {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(.btPrimary)
                    .accessibilityLabel(language.text(.methodCurrent))
            }
        }
        .padding(.horizontal, Spacing.sm)
        .padding(.vertical, Spacing.xs)
        .background(isOn ? Color.btPrimaryMuted : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    // MARK: - Cross refs

    /// D-v14-6：页末 PracticeCTA 大卡 ≤2；其余轻量文字链。
    private var crossRefsSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.theoryRelatedPages))
                .font(.btTitle)
                .foregroundStyle(.btText)

            PracticeCTA(title: language.text(.learnSpinAtlasOpen).replacingOccurrences(of: "{page}", with: language.text(.practiceHomeAimChart)),
                        destination: language.text(.methodChartDetail),
                        route: .contactPointTable)

            PracticeCTA(title: language.text(.learnSpinAtlasOpen).replacingOccurrences(of: "{page}", with: language.text(.practiceHomeCorrection)),
                        destination: language.text(.methodCorrectionDetail),
                        route: .aimingCorrection)

            LearnDocTextLink(title: language.text(.practiceHomeAiming),
                             subtitle: language.text(.methodPrincipleDetail),
                             route: .aimingPrinciple)

            LearnDocTextLink(title: language.text(.learnSpinAtlasOpen).replacingOccurrences(of: "{page}", with: language.text(.practiceHomeSpin)),
                             subtitle: language.text(.adjustSpinDetail),
                             route: .spinAndEnglish)
        }
    }
}

// MARK: - Section 1: 管道瞄准法（双管道相切，可试瞄）

private struct PipeMethodSection: View {
    @Environment(\.cueLanguage) private var language
    let cutAngleDeg: Double
    /// 试瞄角 φ：用户拖动，φ ≈ θ 时吸附到相切。
    @State private var trialAngleDeg: Double = AngleSceneCalculator.halfBall.cutAngleDegrees
    private let snapToleranceDeg: Double = 2.5

    /// 吸附后的有效试瞄角（吸附 ⇒ 距离精确 = 2R ⇒ 判定相切）。
    private var effectiveTrialDeg: Double {
        abs(trialAngleDeg - cutAngleDeg) <= snapToleranceDeg ? cutAngleDeg : trialAngleDeg
    }

    var body: some View {
        let scene = AimingMethodsGeometry.scene(cutAngleDeg: CGFloat(cutAngleDeg))
        let result = AimingMethodsGeometry.pipeVerdict(scene: scene,
                                                       trialAngleDeg: CGFloat(effectiveTrialDeg))
        LearnDocSectionCard {
            HStack(alignment: .firstTextBaseline) {
                Text(language.text(.methodTubeTitle))
                    .font(.btTitle)
                    .foregroundStyle(.btText)
                Spacer(minLength: Spacing.sm)
                AimingMethodsView.sectionThetaReadout(cutAngleDeg, in: language)
            }

            PipeTubesFigure(scene: scene,
                            trialAngleDeg: CGFloat(effectiveTrialDeg),
                            verdict: result.verdict)
                .frame(height: 250)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))

            verdictBadge(result)

            // L5：局部试瞄 φ —— 视觉与页顶全局 θ 条区分（次级底 + 「局部/试瞄」标注）。
            trialPhiControls(result: result)

            VStack(alignment: .leading, spacing: Spacing.sm) {
                aimingStep(1, language.text(.methodTubeOne))
                aimingStep(2, language.text(.methodTubeTwo))
                aimingStep(3, language.text(.methodTubeThree))
            }

            LearnDocText.footnote(language.text(.methodTubeNote))
        }
        // A4：页顶 θ 变化时试瞄角 φ 对齐到新 θ（吸附区内亦为相切）。
        .onChange(of: cutAngleDeg) { _, newTheta in
            trialAngleDeg = newTheta
        }
    }

    /// 局部试瞄角 φ 控件（非 LearnControlStrip.Theta，避免与全局 θ 混淆）。
    private func trialPhiControls(
        result: (distance: CGFloat, verdict: AimingMethodsGeometry.PipeVerdict)
    ) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(spacing: Spacing.sm) {
                Text(language.text(.methodLocal))
                    .font(.btCaption2)
                    .fontWeight(.semibold)
                    .foregroundStyle(.btTeachingGuide)
                    .padding(.horizontal, Spacing.sm)
                    .padding(.vertical, 2)
                    .background(Color.btTeachingGuide.opacity(0.14), in: Capsule())
                Text(language.text(.methodLocalDetail))
                    .font(.btCaption)
                    .foregroundStyle(.btText)
            }

            LearnControlStrip.ReadoutRow(
                label: language.text(.methodTrial),
                value: "\(Int(effectiveTrialDeg))°",
                labelEmphasis: .secondary,
                valueSize: 15,
                valueColor: result.verdict == .tangent ? .btSuccess : .btTeachingGuide
            )
            Slider(value: $trialAngleDeg, in: 5...75, step: 1)
                .tint(.btTeachingGuide)
                .accessibilityLabel(language.text(.methodTrial))
                .accessibilityValue("\(Int(effectiveTrialDeg))°")
                .accessibilityIdentifier("aimingMethods.pipe.trialSlider")
            Text(language.text(.methodTrialNote))
                .learnDocFootnoteStyle()
        }
        .padding(Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.btBGTertiary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        .overlay(
            RoundedRectangle(cornerRadius: BTRadius.md)
                .stroke(Color.btTeachingGuide.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [5, 3]))
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("aimingMethods.pipe.trialControls")
    }

    @ViewBuilder
    private func verdictBadge(_ result: (distance: CGFloat, verdict: AimingMethodsGeometry.PipeVerdict)) -> some View {
        let twoR = 2 * AimingMethodsGeometry.ballRadius
        // 极厚脱靶区（草稿 P3 附注）试瞄管从另一侧远离 ⇒ D>2R，文案不再称「相交」。
        let text = language.methodVerdict(result.verdict, distance: result.distance, diameter: twoR)
        let color: Color = result.verdict == .tangent ? .btSuccess : .btWarning
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(text)
                .font(.btSubheadlineMedium)
                .foregroundStyle(color)
            Text(language.methodDistance(result.distance, diameter: twoR))
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(.btText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.md)
        .background(color.opacity(0.10))
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
    }
}

/// 双管道插图：进球管道（目标球本色，T→袋）+ 试瞄管道（瞄准线白，C 沿 φ）。
/// 试瞄管必须用 `FigureLine.aim`，禁止品牌绿——绿管叠绿毡几乎不可见。
/// 相切时点亮切点 Q。管道半径 = 球半径 R（世界尺度投影）。
private struct PipeTubesFigure: View {
    @Environment(\.cueLanguage) private var language
    let scene: AimingMethodsGeometry.Scene
    let trialAngleDeg: CGFloat
    let verdict: AimingMethodsGeometry.PipeVerdict

    var body: some View {
        BTTableFigure(orientation: .landscape,
                      closeup: (center: CGPoint(x: 0.40, y: -0.16), halfHeight: 0.36)) { proj in
            let target = proj.point(x: scene.target.x, z: scene.target.y)
            let cue = proj.point(x: scene.cue.x, z: scene.cue.y)
            let ghost = proj.point(x: scene.ghost.x, z: scene.ghost.y)
            let q = proj.point(x: scene.contact.x, z: scene.contact.y)
            let d = proj.ballDiameter
            let rView = d / 2
            let edgeW = max(proj.lineHintWidth, 1.4)

            let u = AimingMethodsGeometry.trialAimDir(scene: scene, trialAngleDeg: trialAngleDeg)
            let trialEndW = CGPoint(x: scene.cue.x + u.x * scene.cueDistance,
                                    y: scene.cue.y + u.y * scene.cueDistance)
            let trialEnd = proj.point(x: trialEndW.x, z: trialEndW.y)
            let potFarW = CGPoint(x: scene.target.x + scene.potDir.x * 0.5,
                                  y: scene.target.y + scene.potDir.y * 0.5)
            let potFar = proj.point(x: potFarW.x, z: potFarW.y)

            ZStack {
                // 进球管（黄）在下；试瞄管（白）在上，避免相切时被盖住。
                tube(from: target, to: potFar, halfWidth: rView,
                     color: FigureLine.pot(number: 1), lineWidth: edgeW, fillOpacity: 0.16)
                tube(from: cue, to: trialEnd, halfWidth: rView,
                     color: FigureLine.aim, lineWidth: edgeW, fillOpacity: 0.20)

                // 试瞄管中心线（略亮于管壁，标出瞄准轴）。
                Path { p in p.move(to: cue); p.addLine(to: trialEnd) }
                    .stroke(FigureLine.aim, lineWidth: proj.lineMainWidth)

                BTGhostCircle(diameter: d, showsAimPoint: false).position(ghost)
                BTFigureBall(number: 1, diameter: d).position(target)
                BTFigureBall(diameter: d).position(cue)

                if verdict == .tangent {
                    Circle()
                        .stroke(FigureLine.contact, lineWidth: 2)
                        .frame(width: d * 0.5, height: d * 0.5)
                        .position(q)
                    BTContactDot(diameter: max(4, d * 0.22)).position(q)
                    BTFigureTag(text: language.text(.methodContactQ), color: FigureLine.contact)
                        .position(x: q.x + d * 0.9, y: q.y - d * 0.75)
                }

                BTFigureTag(text: language.text(.methodPocketTag), color: FigureLine.pot(number: 1))
                    .position(alongLabel(from: target, to: potFar, t: 0.55, offset: -(rView + 13)))
                BTFigureTag(text: language.text(.methodTrialTag), color: FigureLine.aim)
                    .position(alongLabel(from: cue, to: trialEnd, t: 0.32, offset: rView + 13))
                BTFigureTag(text: language.text(.tableCueBall)).position(x: cue.x, y: cue.y + d / 2 + 12)
                BTFigureTag(text: language.text(.tableGhost), color: FigureLine.contact)
                    .position(x: ghost.x - d * 1.1, y: ghost.y + d / 2 + 12)
            }
        }
    }

    private func tube(from a: CGPoint, to b: CGPoint, halfWidth: CGFloat,
                      color: Color, lineWidth: CGFloat, fillOpacity: Double) -> some View {
        let dx = b.x - a.x, dy = b.y - a.y
        let len = max(hypot(dx, dy), 0.001)
        let px = -dy / len * halfWidth, py = dx / len * halfWidth
        let l0 = CGPoint(x: a.x + px, y: a.y + py)
        let l1 = CGPoint(x: b.x + px, y: b.y + py)
        let r0 = CGPoint(x: a.x - px, y: a.y - py)
        let r1 = CGPoint(x: b.x - px, y: b.y - py)
        return ZStack {
            Path { p in
                p.move(to: l0); p.addLine(to: l1)
                p.addLine(to: r1); p.addLine(to: r0)
                p.closeSubpath()
            }
            .fill(color.opacity(fillOpacity))
            Path { p in p.move(to: l0); p.addLine(to: l1) }
                .stroke(color.opacity(0.92), style: StrokeStyle(lineWidth: lineWidth, dash: [5, 3]))
            Path { p in p.move(to: r0); p.addLine(to: r1) }
                .stroke(color.opacity(0.92), style: StrokeStyle(lineWidth: lineWidth, dash: [5, 3]))
        }
    }
}

// MARK: - Section 2: 接触点瞄准法（点对点，碰合动画）

private struct ContactMethodSection: View {
    @Environment(\.cueLanguage) private var language
    let cutAngleDeg: Double
    /// D-v13-2 / A7：进入即碰合终帧；按钮只负责重播。
    @State private var mergeProgress: CGFloat = 1

    var body: some View {
        let scene = AimingMethodsGeometry.scene(cutAngleDeg: CGFloat(cutAngleDeg))
        let mislead = AimingMethodsGeometry.misleadAngleDeg(scene: scene)
        LearnDocSectionCard {
            HStack(alignment: .firstTextBaseline) {
                Text(language.text(.methodContactTitle))
                    .font(.btTitle)
                    .foregroundStyle(.btText)
                Spacer(minLength: Spacing.sm)
                AimingMethodsView.sectionThetaReadout(cutAngleDeg, in: language)
            }

            ContactMergeFigure(scene: scene, progress: mergeProgress)
                .frame(height: 250)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))

            // A7：误差角徽章常显，不依赖播放。
            misleadAngleBadge(degrees: mislead)

            Button {
                mergeProgress = 0
                withAnimation(.easeInOut(duration: 1.2)) { mergeProgress = 1 }
            } label: {
                HStack(spacing: Spacing.sm) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.btFootnote.weight(.semibold))
                    Text(language.text(.methodReplay))
                        .font(.btSubheadlineMedium)
                }
                .foregroundStyle(Color.btPrimary)
                .padding(.horizontal, Spacing.lg)
                .padding(.vertical, Spacing.sm)
                .background(Color.btPrimaryMuted, in: Capsule())
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("aimingMethods.contact.play")

            VStack(alignment: .leading, spacing: Spacing.sm) {
                aimingStep(1, language.text(.methodContactOne))
                aimingStep(2, language.text(.methodContactTwo))
                aimingStep(3, language.text(.methodContactThree))
            }

            LearnDocText.footnote(language.text(.methodContactNote))
        }
    }

    private func misleadAngleBadge(degrees: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(language.text(.methodWrongAngle).replacingOccurrences(of: "{value}", with: String(format: "%.1f", degrees)))
                .font(.btSubheadlineMedium)
                .foregroundStyle(.btWarning)
            Text(language.text(.methodContactCaution))
                .font(.btCaption)
                .foregroundStyle(.btText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.md)
        .background(Color.btWarning.opacity(0.10))
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
        .accessibilityIdentifier("aimingMethods.contact.misleadBadge")
    }
}

/// 接触点碰合插图：Pt（绿点）/ Pc（白点）+ 虚线连线；播放时母球沿瞄准线
/// 平移至球心落 G、Pc 与 Pt 碰合于 Q；灰色误导线 = 球心直指 Pt。
private struct ContactMergeFigure: View {
    @Environment(\.cueLanguage) private var language
    let scene: AimingMethodsGeometry.Scene
    let progress: CGFloat

    var body: some View {
        BTTableFigure(orientation: .landscape,
                      closeup: (center: CGPoint(x: 0.40, y: -0.16), halfHeight: 0.36)) { proj in
            let target = proj.point(x: scene.target.x, z: scene.target.y)
            let ghost = proj.point(x: scene.ghost.x, z: scene.ghost.y)
            let cueStart = proj.point(x: scene.cue.x, z: scene.cue.y)
            let pt = proj.point(x: scene.targetContact.x, z: scene.targetContact.y)
            let d = proj.ballDiameter

            let cueNowW = AimingMethodsGeometry.mergedCueCenter(scene: scene, progress: progress)
            let pcNowW = AimingMethodsGeometry.movingCueContact(scene: scene, progress: progress)
            let cueNow = proj.point(x: cueNowW.x, z: cueNowW.y)
            let pcNow = proj.point(x: pcNowW.x, z: pcNowW.y)

            // 误导线终点：C 沿 (Pt−C) 方向延长一段。
            let mislead = extended(from: cueStart, through: pt, factor: 1.25)

            ZStack {
                // 真瞄准线 C→G（白实线）。
                Path { p in p.move(to: cueStart); p.addLine(to: ghost) }
                    .stroke(FigureLine.aim, lineWidth: proj.lineMainWidth)

                // 误导线（灰虚线）：球心直指 Pt。
                Path { p in p.move(to: cueStart); p.addLine(to: mislead) }
                    .stroke(Color.gray.opacity(0.65),
                            style: StrokeStyle(lineWidth: proj.lineHintWidth, dash: [3, 3]))

                // Pc→Pt 连线（品牌绿虚线，随动画收拢）。
                Path { p in p.move(to: pcNow); p.addLine(to: pt) }
                    .stroke(FigureLine.contact,
                            style: StrokeStyle(lineWidth: proj.lineHintWidth, dash: [4, 3]))

                BTGhostCircle(diameter: d, showsAimPoint: false).position(ghost)
                BTFigureBall(number: 1, diameter: d).position(target)
                BTFigureBall(diameter: d).position(cueNow)

                // Pt 绿点（目标球背袋点）与 Pc 白点（母球对应点）。
                BTContactDot(diameter: max(4, d * 0.2)).position(pt)
                Circle()
                    .fill(.white)
                    .overlay(Circle().stroke(FigureLine.contact, lineWidth: 1.2))
                    .frame(width: max(4, d * 0.16), height: max(4, d * 0.16))
                    .position(pcNow)

                if progress >= 0.999 {
                    Circle()
                        .stroke(FigureLine.contact, lineWidth: 2)
                        .frame(width: d * 0.55, height: d * 0.55)
                        .position(pt)
                    BTFigureTag(text: language.text(.methodMeet), color: FigureLine.contact)
                        .position(x: pt.x + d * 1.1, y: pt.y - d * 0.85)
                }

                BTFigureTag(text: "Pt", color: FigureLine.contact)
                    .position(x: pt.x + d * 0.55, y: pt.y + d * 0.55)
                if progress < 0.7 {
                    BTFigureTag(text: "Pc", color: FigureLine.contact)
                        .position(x: pcNow.x - d * 0.5, y: pcNow.y - d * 0.55)
                }
                // Keep the start label below the aim-line capsule even with longer text.
                TheoryCueLabelLayout(target: CGPoint(x: cueStart.x, y: cueStart.y + d / 2 + 26)) {
                    BTFigureTag(text: language.text(.tableCueBall))
                        .accessibilityIdentifier("aimingMethods.contact.cue")
                }
                BTFigureTag(text: language.text(.methodWrong), color: Color.gray)
                    .position(alongLabel(from: cueStart, to: mislead, t: 0.42, offset: -13))
                BTFigureTag(text: language.text(.settingsAimLine))
                    .accessibilityIdentifier("aimingMethods.contact.aim")
                    .position(alongLabel(from: cueStart, to: ghost, t: 0.26, offset: 14))
            }
        }
    }

    private func extended(from a: CGPoint, through b: CGPoint, factor: CGFloat) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * factor, y: a.y + (b.y - a.y) * factor)
    }
}

// MARK: - Section 3: 平行线瞄准法（接触点连线的过心平行线）

private struct ParallelMethodSection: View {
    @Environment(\.cueLanguage) private var language
    let cutAngleDeg: Double

    var body: some View {
        let scene = AimingMethodsGeometry.scene(cutAngleDeg: CGFloat(cutAngleDeg))
        LearnDocSectionCard {
            HStack(alignment: .firstTextBaseline) {
                Text(language.text(.methodParallelTitle))
                    .font(.btTitle)
                    .foregroundStyle(.btText)
                Spacer(minLength: Spacing.sm)
                AimingMethodsView.sectionThetaReadout(cutAngleDeg, in: language)
            }

            ParallelContactFigure(scene: scene)
                .frame(height: 250)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityIdentifier("aimingMethods.parallel.figure")

            VStack(alignment: .leading, spacing: Spacing.sm) {
                aimingStep(1, language.text(.methodParallelOne))
                aimingStep(2, language.text(.methodParallelTwo))
                aimingStep(3, language.text(.methodParallelThree))
            }

            LearnDocText.footnote(language.text(.methodParallelNote))

            Divider()

            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text(language.text(.methodVariant))
                    .font(.btSubheadlineMedium)
                    .foregroundStyle(.btText)
                MosconiVariantFigure(cutAngleDeg: cutAngleDeg)
                    .frame(height: 190)
                    .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                    .accessibilityIdentifier("aimingMethods.mosconi.figure")
                LearnDocText.footnote(language.text(.methodVariantNote))
            }
        }
    }
}

/// 平行线主图：金色 Pc→Pt 连线 + 过母球心的白色平行线（= 瞄准线，指向 G）。
/// A8：标出 Q（几何上 Q ≡ Pt = (G+T)/2），与正文「点对称」一致。
private struct ParallelContactFigure: View {
    @Environment(\.cueLanguage) private var language
    let scene: AimingMethodsGeometry.Scene

    var body: some View {
        // Keep both balls in frame at the ends of the cut range, including narrow cards.
        BTTableFigure(orientation: .landscape,
                      closeup: (center: CGPoint(x: 0.30, y: -0.15), halfHeight: 0.36)) { proj in
            let target = proj.point(x: scene.target.x, z: scene.target.y)
            let ghost = proj.point(x: scene.ghost.x, z: scene.ghost.y)
            let cue = proj.point(x: scene.cue.x, z: scene.cue.y)
            let pt = proj.point(x: scene.targetContact.x, z: scene.targetContact.y)
            let pc = proj.point(x: scene.cueContact.x, z: scene.cueContact.y)
            let q = proj.point(x: scene.contact.x, z: scene.contact.y)
            let d = proj.ballDiameter

            // 金线沿 Pc→Pt 两端各延一点；白平行线过 C 同方向延长。
            let goldA = lerp(pc, pt, t: -0.15)
            let goldB = lerp(pc, pt, t: 1.3)
            let dirX = pt.x - pc.x, dirY = pt.y - pc.y
            let aimA = CGPoint(x: cue.x - dirX * 0.15, y: cue.y - dirY * 0.15)
            let aimB = CGPoint(x: cue.x + dirX * 1.3, y: cue.y + dirY * 1.3)

            ZStack {
                // Pc→Pt 连线（金 = 作图参考量）。
                Path { p in p.move(to: goldA); p.addLine(to: goldB) }
                    .stroke(Color.btTeachingGuide, lineWidth: 1.8)

                // 过母球心的平行线 = 瞄准线（白实线）。
                Path { p in p.move(to: aimA); p.addLine(to: aimB) }
                    .stroke(FigureLine.aim, lineWidth: proj.lineMainWidth)

                BTGhostCircle(diameter: d, showsAimPoint: false).position(ghost)
                BTFigureBall(number: 1, diameter: d).position(target)
                BTFigureBall(diameter: d).position(cue)

                BTContactDot(diameter: max(4, d * 0.2)).position(q)
                Circle()
                    .fill(.white)
                    .overlay(Circle().stroke(FigureLine.contact, lineWidth: 1.2))
                    .frame(width: max(4, d * 0.16), height: max(4, d * 0.16))
                    .position(pc)

                // Q and Pt denote the same point. Stack their tags above the target.
                tag(language.text(.methodSymmetry), at: q, dx: 36, dy: -53, color: FigureLine.contact)
                tag("Pt", at: pt, dx: 16, dy: -31, color: FigureLine.contact)
                tag("Pc", at: pc, dy: -22, color: FigureLine.contact)

                // Keep the two captions on opposite sides of the lines as the cut changes.
                tag(language.text(.methodPoints), at: lerp(pc, pt, t: 0.5),
                    dx: 12, dy: -48, color: .btTeachingGuide)
                tag(language.text(.methodAimParallel), at: lerp(cue, ghost, t: 0.5),
                    dx: 6, dy: 48)
                tag(language.text(.methodGhostG), at: ghost, dx: 10, dy: 43, color: FigureLine.contact)
                tag(language.text(.tableCueBall), at: cue, dx: -max(0, dirY * 0.19), dy: 25)
            }
        }
    }

    private func tag(_ text: String, at point: CGPoint, dx: CGFloat = 0, dy: CGFloat,
                     color: Color = .white.opacity(0.9)) -> some View {
        TheoryCueLabelLayout(target: CGPoint(x: point.x + dx, y: point.y + dy)) {
            BTFigureTag(text: text, color: color)
        }
    }

    private func lerp(_ a: CGPoint, _ b: CGPoint, t: CGFloat) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }
}

// MARK: - Mosconi 变体附图（随页顶 θ）

private struct MosconiVariantFigure: View {
    @Environment(\.cueLanguage) private var language
    let cutAngleDeg: Double

    var body: some View {
        let scene = AimingMethodsGeometry.scene(cutAngleDeg: CGFloat(cutAngleDeg))
        BTTableFigure(orientation: .landscape,
                      closeup: (center: CGPoint(x: 0.40, y: -0.16), halfHeight: 0.36)) { proj in
            let target = proj.point(x: scene.target.x, z: scene.target.y)
            let pocket = proj.point(x: scene.pocket.x, z: scene.pocket.y)
            let ghost = proj.point(x: scene.ghost.x, z: scene.ghost.y)
            let cue = proj.point(x: scene.cue.x, z: scene.cue.y)
            let d = proj.ballDiameter

            let pdx = pocket.x - target.x, pdy = pocket.y - target.y
            let pLen = max(hypot(pdx, pdy), 0.001)
            let pux = pdx / pLen, puy = pdy / pLen

            let potA = CGPoint(x: target.x - pux * d * 2.8, y: target.y - puy * d * 2.8)
            let potB = CGPoint(x: target.x + pux * d * 2.2, y: target.y + puy * d * 2.2)
            let parA = CGPoint(x: cue.x - pux * d * 1.6, y: cue.y - puy * d * 1.6)
            let parB = CGPoint(x: cue.x + pux * d * 2.4, y: cue.y + puy * d * 2.4)

            let tOnPot = ((cue.x - target.x) * pux + (cue.y - target.y) * puy)
            let foot = CGPoint(x: target.x + pux * tOnPot, y: target.y + puy * tOnPot)

            ZStack {
                Path { p in p.move(to: potA); p.addLine(to: potB) }
                    .stroke(FigureLine.pot(number: 1),
                            style: StrokeStyle(lineWidth: proj.lineMainWidth, dash: [6, 4]))
                Path { p in p.move(to: parA); p.addLine(to: parB) }
                    .stroke(Color.btTeachingGuide.opacity(0.9),
                            style: StrokeStyle(lineWidth: proj.lineHintWidth, dash: [4, 3]))
                Path { p in p.move(to: cue); p.addLine(to: foot) }
                    .stroke(Color.btTeachingGuide, lineWidth: 1.6)
                Path { p in p.move(to: cue); p.addLine(to: ghost) }
                    .stroke(FigureLine.aim, lineWidth: proj.lineMainWidth)

                BTGhostCircle(diameter: d, showsAimPoint: false).position(ghost)
                BTFigureBall(number: 1, diameter: d).position(target)
                BTFigureBall(diameter: d).position(cue)

                BTFigureTag(text: language.text(.theoryObjectTag), color: FigureLine.pot(number: 1))
                    .position(alongLabel(from: target, to: pocket, t: 0.32, offset: -14))
                BTFigureTag(text: language.text(.methodCenterParallel), color: Color.btTeachingGuide)
                    .position(alongLabel(from: parA, to: parB, t: 0.88, offset: 15))
                Text("δ")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.btTeachingGuide)
                    .position(x: (cue.x + foot.x) / 2 - 10, y: (cue.y + foot.y) / 2 - 8)
            }
        }
    }
}

// MARK: - 重合比例（厚薄）补充图：随页顶 θ（overlap = 1 − sinθ）

private struct OverlapAimingFigure: View {
    @Environment(\.cueLanguage) private var language
    let cutAngleDeg: Double

    var body: some View {
        let r = CGFloat(AngleSceneCalculator.ballRadius)
        let overlap = AimingMethodsGeometry.classicOverlap(cutAngleDegrees: cutAngleDeg)
        let named = AngleSceneCalculator.namedBallThickness(
            cutAngleDegrees: cutAngleDeg, tolerance: 2.5)
        let angleText = cutAngleDeg == cutAngleDeg.rounded()
            ? "\(Int(cutAngleDeg))°"
            : String(format: "%.1f°", cutAngleDeg)
        let label: String = {
            if let named {
                return language.text(.methodNamedOverlap)
                    .replacingOccurrences(of: "{name}", with: language.dynamicThickness(named.name, compact: true))
                    .replacingOccurrences(of: "{angle}", with: angleText)
            }
            return language.text(.methodOtherOverlap)
                .replacingOccurrences(of: "{value}", with: String(format: "%.0f", overlap * 100))
                .replacingOccurrences(of: "{angle}", with: angleText)
        }()

        return BTTableFigure(orientation: .landscape,
                             closeup: (center: .zero, halfHeight: r * 2.4)) { proj in
            let d = proj.ballDiameter
            // 视图平面示意：球心水平间距 = 直径 × (1 − overlap)；非 SceneKit 世界坐标。
            let sep = d * (1 - CGFloat(overlap))
            let target = CGPoint(x: proj.size.width / 2 + sep / 2, y: proj.size.height / 2 - 6)
            let cue = CGPoint(x: proj.size.width / 2 - sep / 2, y: proj.size.height / 2 - 6)

            ZStack {
                BTFigureBall(number: 1, diameter: d, showsShadow: false).position(target)
                BTFigureBall(diameter: d, showsShadow: false).position(cue)

                BTFigureTag(text: language.text(.tableObjectBall))
                    .position(x: target.x + d * 0.55, y: target.y + d / 2 + 14)
                BTFigureTag(text: language.text(.tableCueBall))
                    .position(x: cue.x - d * 0.45, y: cue.y + d / 2 + 14)

                Text(label)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.92))
                    .position(x: proj.size.width / 2, y: proj.size.height - 16)
            }
        }
    }
}

// MARK: - Shared helpers

/// 学页分步说明（对齐瞄准原理页 derivationStep 形态）。
private func aimingStep(_ n: Int, _ text: String) -> some View {
    HStack(alignment: .top, spacing: Spacing.sm) {
        Text("\(n)")
            .font(.btCaption2)
            .fontWeight(.bold)
            .foregroundStyle(.btPrimary)
            .frame(width: 18, height: 18)
            .background(Color.btPrimaryMuted, in: Circle())
        Text(text)
            .learnDocBodyStyle()
    }
}

/// 线段 a→b 上参数 t 处、向法线方向偏移 offset 的标签位置。
private func alongLabel(from a: CGPoint, to b: CGPoint,
                        t: CGFloat, offset: CGFloat) -> CGPoint {
    let pt = CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    let dx = b.x - a.x, dy = b.y - a.y
    let len = max(sqrt(dx * dx + dy * dy), 0.001)
    return CGPoint(x: pt.x - dy / len * offset, y: pt.y + dx / len * offset)
}

#Preview("Light") {
    NavigationStack { AimingMethodsView() }
}

#Preview("Dark") {
    NavigationStack { AimingMethodsView() }
        .preferredColorScheme(.dark)
}

extension CueLanguage {
    func methodVerdict(_ verdict: AimingMethodsGeometry.PipeVerdict, distance: CGFloat, diameter: CGFloat) -> String {
        switch verdict {
        case .tooThick: text(distance < diameter ? .methodThickOverlap : .methodTooFull)
        case .tangent: text(.methodTangent)
        case .tooThin: text(.methodThin)
        }
    }

    func methodDistance(_ distance: CGFloat, diameter: CGFloat) -> String {
        text(.methodSeparation)
            .replacingOccurrences(of: "{value}", with: String(format: "%.1f", distance * 1000))
            .replacingOccurrences(of: "{diameter}", with: String(format: "%.1f", diameter * 1000))
    }
}
