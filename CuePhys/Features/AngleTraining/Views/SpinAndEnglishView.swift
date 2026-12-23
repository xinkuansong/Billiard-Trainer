import SwiftUI

/// 旋转与加塞（v11 Y2 → v12 Z4）：母球旋转状态 → 分离角联动为主轴；
/// 切角滑杆驱动三路径实况球形；最小加塞（T09）+ 打滑极限；打点产生旋转；
/// 左右塞与吃库反弹（定性示意）；投掷/挤偏/弧线一句话 + 真跳转「瞄准修正」。
/// 几何真源 `SpinAndEnglishGeometry` + 数值草稿 `build/z4-evidence/`。
struct SpinAndEnglishView: View {
    @Environment(\.cueLanguage) private var language
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var selectedSpin: SpinAndEnglishGeometry.SpinState = .stun
    /// 共享切角 θ（5°–75°）；默认 30° = 半球。只驱动球形，示意角为教学折线。
    @State private var cutAngleDeg: Double = AngleSceneCalculator.halfBall.cutAngleDegrees

    private var miscueLimit: Float { CuePhysics.miscueLimitFraction }

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xxl) {
                introSection
                LearnControlStrip.Theta(
                    cutAngleDeg: $cutAngleDeg,
                    caption: language.text(.learnSpinControl),
                    accessibilityIdentifier: "spinAndEnglish.thetaSlider"
                )
                linkageSection
                statesSection
                tipContactSection
                minimumEnglishSection
                cushionEnglishSection
                aimingCorrectionCTA
                crossRefsSection
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxxxl)
            .learnDocumentWidth()
        }
        .background(.btBG)
        .background { DailyTableOrientation(landscape: false, allowsTabletRotation: true) }
        .learnReadingNavigation(title: language.text(.practiceHomeSpin))
    }

    // MARK: - Intro

    private var introSection: some View {
        LearnDocSectionCard(title: language.text(.learnSpinHeading)) {
            LearnDocText.body(language.text(.learnSpinLead))

            LearnDocText.footnote(language.text(.learnSpinIntroNote).replacingOccurrences(of: "{page}", with: language.text(.practiceHomeCorrection)))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("spinAndEnglish.intro")
    }

    // MARK: - Main axis: spin → separation

    private var linkageSection: some View {
        let scene = SpinAndEnglishGeometry.scene(cutAngleDeg: CGFloat(cutAngleDeg))
        let sep = SpinAndEnglishGeometry.separationDegrees(scene: scene, state: selectedSpin)
        return LearnDocSectionCard(title: language.text(.learnSpinTangent)) {
            LearnDocText.body(language.text(.learnSpinTangentLead))

            Picker(language.text(.learnSpinState), selection: $selectedSpin) {
                ForEach(SpinAndEnglishGeometry.SpinState.allCases) { state in
                    Text(state.displayName(language)).tag(state)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("spinAndEnglish.spinPicker")

            TheoryCutFigureLayout {
                SeparationPathsFigure(selected: selectedSpin, cutAngleDeg: CGFloat(cutAngleDeg))
            }
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("spinAndEnglish.figure")

            let readout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xs))
                : AnyLayout(HStackLayout(spacing: Spacing.sm))
            readout {
                Text(selectedSpin.pathName(language))
                    .accessibilityLabel(selectedSpin.pathDescription(language))
                    .font(.btSubheadlineMedium)
                    .foregroundStyle(.btPrimary)
                if !typeSize.isAccessibilitySize { Spacer() }
                Text(language.text(.learnSpinReference).replacingOccurrences(of: "{angle}", with: String(format: "%.0f", sep)))
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .foregroundStyle(.btText)
            }
            .padding(Spacing.md)
            .background(Color.btPrimaryMuted)
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
            .accessibilityIdentifier("spinAndEnglish.sepReadout")

            VStack(alignment: .leading, spacing: Spacing.md) {
                LearnDocText.body(language.text(.learnSpinStun))
                LearnDocText.body(language.text(.learnSpinFollow))
                LearnDocText.body(language.text(.learnSpinDraw))
            }

            LearnDocText.footnote(language.text(.learnSpinGuideNote).replacingOccurrences(of: "{page}", with: language.text(.practiceHomeSeparationChart)))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("spinAndEnglish.linkage")
    }

    // MARK: - Spin states glossary

    private var statesSection: some View {
        LearnDocSectionCard(title: language.text(.learnSpinTerms)) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                stateRow(language.text(.theoryT03Stun), language.text(.learnSpinStunTerm))
                stateRow(language.text(.theoryT03Roll), language.text(.learnSpinRollTerm))
                stateRow(language.text(.learnTopspin), language.text(.learnSpinTopTerm))
                stateRow(language.text(.theoryT03Backspin), language.text(.learnSpinBackTerm))
            }

            LearnDocText.body(language.text(.learnSpinTransition))

            LearnDocText.footnote(language.text(.learnSpinAimNote).replacingOccurrences(of: "{page}", with: language.text(.practiceHomeAiming)))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("spinAndEnglish.states")
    }

    private func stateRow(_ term: String, _ desc: String) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xs))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.sm))
        return layout {
            Text(term)
                .font(.btSubheadlineMedium)
                .foregroundStyle(.btPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(width: typeSize.isAccessibilitySize ? nil : 84, alignment: .leading)
            Text(desc)
                .font(.btCaption)
                .foregroundStyle(.btText)
        }
    }

    // MARK: - Tip contact → spin

    private var tipContactSection: some View {
        LearnDocSectionCard(title: language.text(.learnSpinTip)) {
            LearnDocText.body(language.text(.learnSpinTipLead))

            TipContactFigure(limitFraction: CGFloat(miscueLimit))
                .accessibilityElement(children: .contain)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityIdentifier("spinAndEnglish.tipFigure")

            VStack(alignment: .leading, spacing: Spacing.md) {
                LearnDocText.body(language.text(.learnSpinTipVertical))
                LearnDocText.body(language.text(.learnSpinTipSide))
            }

            LearnDocText.footnote(language.text(.learnSpinTipNote).replacingOccurrences(of: "{percent}", with: String(format: "%.0f%%", miscueLimit * 100)))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("spinAndEnglish.tipContact")
    }

    // MARK: - Minimum English + miscue

    private var minimumEnglishSection: some View {
        let pct = Int((miscueLimit * 100).rounded())
        return LearnDocSectionCard(title: language.text(.learnSpinLimit)) {
            MiscueLimitFigure(limitFraction: CGFloat(miscueLimit))
                .accessibilityElement(children: .contain)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityIdentifier("spinAndEnglish.miscueFigure")

            VStack(alignment: .leading, spacing: Spacing.md) {
                LearnDocText.body(language.text(.learnSpinMinimum))
                LearnDocText.body(language.text(.learnSpinOffset)
                    .replacingOccurrences(of: "{percent}", with: "\(pct)%")
                    .replacingOccurrences(of: "{radius}", with: String(format: "%.1f", miscueLimit)))
            }

            LearnDocText.footnote(language.text(.learnSpinLimitNote))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("spinAndEnglish.minimumEnglish")
    }

    // MARK: - Cushion × sidespin (qualitative)

    private var cushionEnglishSection: some View {
        LearnDocSectionCard(title: language.text(.learnSpinRail)) {
            LearnDocText.body(language.text(.learnSpinRailLead))

            CushionEnglishFigure()
                .frame(height: 220)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("spinAndEnglish.cushionFigure")

            VStack(alignment: .leading, spacing: Spacing.md) {
                LearnDocText.body(language.text(.learnSpinRunning))
                LearnDocText.body(language.text(.learnSpinReverse))
                LearnDocText.body(language.text(.learnSpinSideSense))
            }

            LearnDocText.footnote(language.text(.learnSpinRailNote).replacingOccurrences(of: "{page}", with: language.text(.practiceHomeRailChart)))

            LearnDocTextLink(title: language.text(.learnSpinAtlasOpen).replacingOccurrences(of: "{page}", with: language.text(.practiceHomeRailChart)),
                             subtitle: language.text(.learnSpinAtlasDetail),
                             route: .cushionEnglishAtlas)
                .accessibilityIdentifier("spinAndEnglish.cushionEnglishAtlasLink")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("spinAndEnglish.cushionEnglish")
    }

    // MARK: - Aiming correction CTA (true NavigationLink)

    private var aimingCorrectionCTA: some View {
        LearnDocSectionCard(title: language.text(.learnSpinAdjust)) {
            LearnDocText.body(language.text(.learnSpinAdjustDetail))

            PracticeCTA(title: language.text(.learnSpinAtlasOpen).replacingOccurrences(of: "{page}", with: language.text(.practiceHomeCorrection)),
                        destination: language.text(.learnSpinCorrectionDetail),
                        route: .aimingCorrection)
                .accessibilityIdentifier("spinAndEnglish.aimingCorrectionCTA")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("spinAndEnglish.aimingCorrectionSection")
    }

    // MARK: - Cross refs（D-v14-6：页末大卡合计 ≤2；瞄准修正 + 挤偏 drill；图谱降为文字链）

    private var crossRefsSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.theoryRelatedPages))
                .font(.btTitle)
                .foregroundStyle(.btText)

            PracticeCTA(title: language.text(.learnSpinSquirt),
                        destination: language.text(.learnSpinSquirtDetail),
                        route: .drillDetail("drill_c073"))
                .accessibilityIdentifier("spinAndEnglish.squirtDrillCTA")

            LearnDocTextLink(title: language.text(.learnSpinAtlasOpen).replacingOccurrences(of: "{page}", with: language.text(.practiceHomeSeparationChart)),
                             subtitle: language.text(.learnSpinChartDetail),
                             route: .separationAngleAtlas)

            LearnDocTextLink(title: language.text(.practiceHomeAiming),
                             subtitle: language.text(.learnSpinAimDetail),
                             route: .aimingPrinciple)

            LearnDocTextLink(title: language.text(.practiceHomeMethods),
                             subtitle: language.text(.adjustMethodsLink),
                             route: .aimingMethods)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("spinAndEnglish.crossRefs")
    }
}

private extension SpinAndEnglishGeometry.SpinState {
    func displayName(_ language: CueLanguage) -> String {
        switch self {
        case .stun: language.text(.theoryT03Stun)
        case .follow: language.text(.learnTopspin)
        case .draw: language.text(.theoryT03Backspin)
        }
    }

    func pathName(_ language: CueLanguage) -> String {
        switch self {
        case .stun: language.text(.learnSpinStunTag)
        case .follow: language.text(.learnSpinFollowTag)
        case .draw: language.text(.learnSpinDrawTag)
        }
    }

    func pathDescription(_ language: CueLanguage) -> String {
        switch self {
        case .stun: language.text(.learnSpinStunPath)
        case .follow: language.text(.learnSpinFollowPath)
        case .draw: language.text(.learnSpinDrawPath)
        }
    }
}

// MARK: - Separation paths figure

/// 碰后三路径插图（滑动沿切线 / 前旋前弯 / 后旋后弯）。
///
/// v30 W1 返工 r1：由 `private` 放开为 internal，供球理页「切线法则」复用
///（⛔ 不另造 Theory 专用三路径图）。`emphasizeAll = true` 时三条同时实描并各带标签，
/// 用于没有状态选择器的静态讲解场景；默认 false，本页行为不变。
struct SeparationPathsFigure: View {
    @Environment(\.cueLanguage) private var language
    let selected: SpinAndEnglishGeometry.SpinState
    let cutAngleDeg: CGFloat
    var emphasizeAll: Bool = false

    var body: some View {
        let scene = SpinAndEnglishGeometry.scene(cutAngleDeg: cutAngleDeg)
        BTTableFigure(orientation: .landscape,
                      closeup: (center: CGPoint(x: 0.40, y: -0.16), halfHeight: 0.36)) { proj in
            let target = proj.point(x: scene.target.x, z: scene.target.y)
            let ghost = proj.point(x: scene.ghost.x, z: scene.ghost.y)
            let cue = proj.point(x: scene.cue.x, z: scene.cue.y)
            let q = proj.point(x: scene.contact.x, z: scene.contact.y)
            let obEnd = SpinAndEnglishGeometry.objectBallEnd(scene: scene)
            let potFar = proj.point(x: obEnd.x, z: obEnd.y)
            let d = proj.ballDiameter

            ZStack {
                Path { p in p.move(to: cue); p.addLine(to: ghost) }
                    .stroke(FigureLine.hint, lineWidth: proj.lineHintWidth)

                Path { p in p.move(to: target); p.addLine(to: potFar) }
                    .stroke(FigureLine.pot(number: 1),
                            style: StrokeStyle(lineWidth: proj.lineMainWidth, dash: [5, 3]))

                ForEach(SpinAndEnglishGeometry.SpinState.allCases) { state in
                    let endW = SpinAndEnglishGeometry.pathEnd(scene: scene, state: state)
                    let end = proj.point(x: endW.x, z: endW.y)
                    let active = emphasizeAll || state == selected
                    let color = pathColor(state)
                    Path { p in p.move(to: ghost); p.addLine(to: end) }
                        .stroke(color.opacity(active ? 1 : 0.85),
                                style: StrokeStyle(
                                    lineWidth: active ? proj.lineMainWidth : proj.lineHintWidth,
                                    dash: state == .stun ? [4, 3] : []
                                ))
                    if active {
                        let anchor: CGPoint = switch state {
                        case .stun: CGPoint(x: end.x + 11, y: end.y)
                        case .follow: CGPoint(x: end.x + 10, y: end.y - 15)
                        case .draw: CGPoint(x: end.x - 6, y: end.y + 12)
                        }
                        TheoryCueLabelLayout(target: anchor) {
                            BTFigureTag(text: state.pathName(language), color: color)
                                .accessibilityLabel(state.pathDescription(language))
                        }
                        .frame(width: proj.size.width, height: proj.size.height)
                    }
                }

                BTGhostCircle(diameter: d, showsAimPoint: false).position(ghost)
                BTFigureBall(number: 1, diameter: d).position(target)
                BTFigureBall(diameter: d).position(cue)
                BTContactDot(diameter: max(4, d * 0.2)).position(q)

                BTFigureTag(text: language.text(.theoryObjectTag), color: FigureLine.pot(number: 1))
                    .accessibilityLabel(language.text(.sceneObjectLine))
                    .position(spinAlongLabel(from: target, to: potFar, t: 0.55, offset: -22))
                let clearance = min(12, max(0, (ghost.y - cue.y) * 0.4))
                TheoryCueLabelLayout(target: CGPoint(x: cue.x, y: cue.y + d / 2 + 12 + clearance)) {
                    BTFigureTag(text: language.text(.tableCueBall))
                }
                .frame(width: proj.size.width, height: proj.size.height)
                BTFigureTag(text: language.text(.tableGhost), color: FigureLine.ghost)
                    .position(x: ghost.x - d * 1.85, y: ghost.y + d / 2 + 32)
            }
        }
    }

    private func pathColor(_ state: SpinAndEnglishGeometry.SpinState) -> Color {
        switch state {
        case .stun:   return FigureLine.separation
        case .follow: return FigureLine.follow
        case .draw:   return FigureLine.effect
        }
    }
}

// MARK: - Tip contact face-on (tokenized)

private struct TipContactFigure: View {
    @Environment(\.cueLanguage) private var language
    @Environment(\.dynamicTypeSize) private var typeSize
    let limitFraction: CGFloat

    private struct TipMark: Identifiable {
        let id: String
        let dx: CGFloat
        let dy: CGFloat
        let label: String
        let color: Color
    }

    var body: some View {
        let side: CGFloat = 116
        let cx = side / 2
        let cy = side / 2
        let r = side / 2
        let limitR = r * limitFraction
        let marks: [TipMark] = [
            .init(id: "high", dx: 0, dy: -limitR * 0.72, label: language.text(.learnSpinHigh), color: .btPhysicsAdjustable),
            .init(id: "low", dx: 0, dy: limitR * 0.72, label: language.text(.learnSpinLow), color: .btWarning),
            .init(id: "left", dx: -limitR * 0.72, dy: 0, label: language.text(.learnSpinLeft), color: .btPrimary),
            .init(id: "right", dx: limitR * 0.72, dy: 0, label: language.text(.learnSpinRight), color: .btPrimary),
        ]

        let layout = typeSize >= .xxLarge
            ? AnyLayout(VStackLayout(alignment: .center, spacing: Spacing.md))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Spacing.md))
        layout {
            ZStack {
                // Cue-ball disk (tokens; not hardcoded RGB sphere).
                Circle()
                    .fill(Color.btBGTertiary)
                    .overlay(Circle().stroke(Color.btSeparator, lineWidth: 1.5))
                    .frame(width: side, height: side)
                    .position(x: cx, y: cy)

                Circle()
                    .stroke(Color.btPrimary.opacity(0.85),
                            style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                    .frame(width: limitR * 2, height: limitR * 2)
                    .position(x: cx, y: cy)

                // Crosshair.
                Path { p in
                    p.move(to: CGPoint(x: cx, y: cy - r * 0.85))
                    p.addLine(to: CGPoint(x: cx, y: cy + r * 0.85))
                    p.move(to: CGPoint(x: cx - r * 0.85, y: cy))
                    p.addLine(to: CGPoint(x: cx + r * 0.85, y: cy))
                }
                .stroke(Color.btTextTertiary.opacity(0.45), lineWidth: 1)

                Circle()
                    .fill(Color.btText.opacity(0.55))
                    .frame(width: 5, height: 5)
                    .position(x: cx, y: cy)

                ForEach(marks) { m in
                    Circle()
                        .fill(m.color)
                        .frame(width: 9, height: 9)
                        .position(x: cx + m.dx, y: cy + m.dy)
                }
            }
            .frame(width: side, height: side)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Spacing.sm) {
                ForEach(marks) { m in
                    HStack(spacing: 6) {
                        Circle().fill(m.color).frame(width: 8, height: 8)
                        Text(m.label)
                            .font(.btCaption)
                            .foregroundStyle(.btText)
                    }
                }
                Text(language.text(.learnSpinCircle))
                    .font(.btCaption)
                    .foregroundStyle(.btText)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Spacing.md)
        .frame(maxWidth: .infinity, minHeight: 200)
        .background(Color.btTableFelt.opacity(0.35), in: RoundedRectangle(cornerRadius: BTRadius.md))
        .overlay(RoundedRectangle(cornerRadius: BTRadius.md).stroke(Color.btSeparator, lineWidth: 1))
    }
}

// MARK: - Miscue limit tip diagram (tokenized)

private struct MiscueLimitFigure: View {
    @Environment(\.cueLanguage) private var language
    @Environment(\.dynamicTypeSize) private var typeSize
    let limitFraction: CGFloat

    var body: some View {
        let side: CGFloat = 116
        let cx = side / 2
        let cy = side / 2
        let r = side / 2
        let limitR = r * limitFraction

        let layout = typeSize >= .xxLarge
            ? AnyLayout(VStackLayout(alignment: .center, spacing: Spacing.md))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Spacing.md))
        layout {
            ZStack {
                Circle()
                    .fill(Color.btBGTertiary)
                    .overlay(Circle().stroke(Color.btSeparator, lineWidth: 1.5))
                    .frame(width: side, height: side)
                    .position(x: cx, y: cy)

                Circle()
                    .fill(Color.btPrimary.opacity(0.12))
                    .frame(width: limitR * 2, height: limitR * 2)
                    .position(x: cx, y: cy)
                Circle()
                    .stroke(Color.btPrimary.opacity(0.85),
                            style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                    .frame(width: limitR * 2, height: limitR * 2)
                    .position(x: cx, y: cy)

                Circle()
                    .fill(Color.btText.opacity(0.7))
                    .frame(width: 5, height: 5)
                    .position(x: cx, y: cy)
                Circle()
                    .fill(Color.btSuccess)
                    .frame(width: 8, height: 8)
                    .position(x: cx + limitR * 0.55, y: cy - limitR * 0.35)
                Circle()
                    .fill(Color.btDestructive.opacity(0.85))
                    .frame(width: 8, height: 8)
                    .position(x: cx + r * 0.78, y: cy - r * 0.2)
            }
            .frame(width: side, height: side)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Spacing.sm) {
                legendDot(Color.btPrimary, language.text(.learnSpinRadius).replacingOccurrences(of: "{radius}", with: String(format: "%.1f", Double(limitFraction))))
                legendDot(Color.btSuccess, language.text(.learnSpinInside))
                legendDot(Color.btDestructive, language.text(.learnSpinOutside))
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Spacing.md)
        .frame(maxWidth: .infinity, minHeight: 180)
        .background(Color.btTableFelt.opacity(0.35), in: RoundedRectangle(cornerRadius: BTRadius.md))
        .overlay(RoundedRectangle(cornerRadius: BTRadius.md).stroke(Color.btSeparator, lineWidth: 1))
    }

    private func legendDot(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(text)
                .font(.btCaption)
                .foregroundStyle(.btText)
        }
    }
}

// MARK: - Cushion english qualitative figure

private struct CushionEnglishFigure: View {
    @Environment(\.cueLanguage) private var language
    var body: some View {
        // Static teaching scene in table meters (X–Z); not engine-sampled.
        let cue = CGPoint(x: -0.35, y: 0.05)
        let impact = CGPoint(x: -0.02, y: 0.42)
        let noSpin = CGPoint(x: 0.38, y: 0.18)
        let running = CGPoint(x: 0.22, y: 0.32)
        let reverse = CGPoint(x: 0.48, y: 0.02)

        BTTableFigure(orientation: .landscape,
                      closeup: (center: CGPoint(x: 0.08, y: 0.22), halfHeight: 0.42)) { proj in
            let c = proj.point(x: cue.x, z: cue.y)
            let hit = proj.point(x: impact.x, z: impact.y)
            let a0 = proj.point(x: noSpin.x, z: noSpin.y)
            let aRun = proj.point(x: running.x, z: running.y)
            let aRev = proj.point(x: reverse.x, z: reverse.y)
            let d = proj.ballDiameter

            ZStack {
                // Cushion guide through the rebound vertex in this schematic.
                Path { p in
                    let y = hit.y
                    p.move(to: CGPoint(x: 8, y: y))
                    p.addLine(to: CGPoint(x: proj.size.width - 8, y: y))
                }
                .stroke(FigureLine.hint, lineWidth: 3)

                Path { p in p.move(to: c); p.addLine(to: hit) }
                    .stroke(FigureLine.aim, lineWidth: proj.lineHintWidth)

                Path { p in p.move(to: hit); p.addLine(to: a0) }
                    .stroke(FigureLine.separation,
                            style: StrokeStyle(lineWidth: proj.lineMainWidth, dash: [5, 3]))
                Path { p in p.move(to: hit); p.addLine(to: aRun) }
                    .stroke(FigureLine.guide, lineWidth: proj.lineMainWidth)
                Path { p in p.move(to: hit); p.addLine(to: aRev) }
                    .stroke(FigureLine.effect, lineWidth: proj.lineMainWidth)

                BTFigureBall(diameter: d).position(c)
                BTContactDot(diameter: max(4, d * 0.22)).position(hit)

                BTFigureTag(text: language.text(.learnSpinIncoming), color: FigureLine.aim)
                    .accessibilityLabel(language.text(.learnSpinRailEntry))
                    .position(spinAlongLabel(from: c, to: hit, t: 0.45, offset: -23))
                // The two shallower paths have a steeper path above them.
                // Keep their tags below and beyond each tip, inside the cushion.
                TheoryCueLabelLayout(target: CGPoint(x: a0.x + 19, y: a0.y + 21)) {
                    BTFigureTag(text: language.text(.learnSpinPlain), color: FigureLine.separation)
                        .accessibilityLabel(language.text(.learnSpinRailNoSide))
                }
                .frame(width: proj.size.width, height: proj.size.height)
                TheoryCueLabelLayout(target: CGPoint(x: aRun.x + 30, y: aRun.y + 12)) {
                    BTFigureTag(text: language.text(.learnSpinOpens), color: FigureLine.guide)
                        .accessibilityLabel(language.text(.learnSpinWider))
                }
                .frame(width: proj.size.width, height: proj.size.height)
                TheoryCueLabelLayout(target: CGPoint(x: aRev.x, y: aRev.y - 14)) {
                    BTFigureTag(text: language.text(.learnSpinCloses), color: FigureLine.effect)
                        .accessibilityLabel(language.text(.learnSpinNarrower))
                }
                .frame(width: proj.size.width, height: proj.size.height)
            }
        }
    }
}

// MARK: - Label helper

private func spinAlongLabel(from a: CGPoint, to b: CGPoint,
                            t: CGFloat, offset: CGFloat) -> CGPoint {
    let pt = CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    let dx = b.x - a.x, dy = b.y - a.y
    let len = max(sqrt(dx * dx + dy * dy), 0.001)
    return CGPoint(x: pt.x - dy / len * offset, y: pt.y + dx / len * offset)
}

#Preview("Light") {
    NavigationStack { SpinAndEnglishView() }
}

#Preview("Dark") {
    NavigationStack { SpinAndEnglishView() }
        .preferredColorScheme(.dark)
}
