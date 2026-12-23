import SwiftUI

/// 球理详情页「30° 法则」（v30 W2：物理定理批）。
///
/// - **取材**：`16.billiard_theory/theory/theorems/T01-30-degree-rule.md` §1–§5 +
///   vendored `Theory/contracts/theorem-tags.json` 的 T01 条目（`key_data` / `common_errors`）。
///   逐段取舍见 `docs/research/20260807-v30理论转写模板.md` §5.4。
/// - **配图判类**：A 物理几何类 → 页内真台标注图 `RollThirtyDegreeFigure`。
///   几何真源：`SpinAndEnglishGeometry.scene / rollingFollowDir / rollingDeflectionDegrees`
///   + `AimingMethodsGeometry.scene`（被前者转调）。偏折角按 contract T01 `key_formula`
///   随切角连续求解（半球 33.7°，14°–49° 落在 27°–33.7°），⛔ 不复用「旋转与加塞」页
///   相对进球方向固定 60° 的教学折线——那条只在半球与本页命题重合。
/// - **坐标契约回显**（技能 `geometry-spatial-reasoning` §1）：SceneKit 世界台面米坐标，
///   水平面 = X–Z（`CGPoint.x` = 世界 X，`.y` = 世界 Z），Y 朝上，原点台心，单位米；
///   `BTTableFigure(orientation: .landscape)` ⇒ 屏幕右 = +X、屏幕上 = −Z。
///   世界 → 视图为均匀缩放线性映射 ⇒ 世界夹角在屏上保持。
struct TheoryT01View: View {
    @Environment(\.cueLanguage) private var language
    @State private var cutAngleDeg: Double = AngleSceneCalculator.halfBall.cutAngleDegrees

    /// 当前切角下的实际偏折角（contract T01 `key_formula`），图与文案同取一处。
    private var deflectionDeg: Double {
        Double(SpinAndEnglishGeometry.rollingDeflectionDegrees(cutAngleDeg: CGFloat(cutAngleDeg)))
    }

    /// 口诀成立区间（contract `valid_cut_range_deg`）。
    private var isInConstantRange: Bool {
        (14.0...49.0).contains(cutAngleDeg)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xxl) {
                TheoryPageHeader(
                    pageID: .t01,
                    headline: language.text(.theoryT01Heading),
                    detail: language.text(.theoryT01Lead),
                    caption: language.text(.theoryT01Caption)
                )

                LearnControlStrip.Theta(
                    cutAngleDeg: $cutAngleDeg,
                    caption: isInConstantRange
                        ? language.text(.theoryT01InRange)
                            .replacingOccurrences(of: "{angle}", with: String(format: "%.0f", deflectionDeg))
                        : language.text(.theoryT01OutOfRange)
                            .replacingOccurrences(of: "{angle}", with: String(format: "%.0f", deflectionDeg)),
                    accessibilityIdentifier: "theoryT01.thetaSlider"
                )

                whyItWorks
                constantRange
                howToUse
                hangerHalfBall
                scope

                TheoryMistakeCard(mistakes: mistakes)

                footerLinks
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxxxl)
            .learnDocumentWidth()
        }
        .background { DailyTableOrientation(landscape: false, allowsTabletRotation: true) }
        .theoryPageChrome(title: language.text(.theoryNaturalAngle), stableReadingNavigation: true)
        .accessibilityIdentifier("theoryPage_t01")
    }

    // MARK: - 为什么会偏约 30°

    private var whyItWorks: some View {
        LearnDocSectionCard(title: language.text(.theoryT01Why)) {
            LearnDocText.body(language.text(.theoryT01Friction))

            TheoryCutFigureLayout {
                RollThirtyDegreeFigure(cutAngleDeg: CGFloat(cutAngleDeg))
            }
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("theoryT01.rollFigure")

            LearnDocText.footnote(language.text(.theoryT01Legend))

            LearnDocText.body(language.text(.theoryT01Curve))
        }
    }

    // MARK: - 30° 恒定区间与半球

    private var constantRange: some View {
        LearnDocSectionCard(title: language.text(.theoryT01Range)) {
            LearnDocText.body(language.text(.theoryT01Overlap))

            TheoryMatrixTable(
                columnTitles: [language.text(.dynamicCut), language.text(.theoryT01TurnColumn)],
                rows: [
                    .init(language.text(.theoryT01Quarter), [language.text(.theoryT01CutQuarter), language.text(.theoryT01NearLimit)]),
                    .init(language.text(.theoryT01NearHalf), [language.text(.theoryT01CutPeak), language.text(.theoryT01Peak)]),
                    .init(language.text(.theoryT01Half), ["30°", language.text(.theoryT01TurnHalf)]),
                    .init(language.text(.theoryT01ThreeQuarters), [language.text(.theoryT01CutThreeQuarters), language.text(.theoryT01NearLimit)]),
                ]
            )
            LearnDocText.footnote(language.text(.theoryT01Model))

            LearnDocFormulaNest(title: language.text(.theoryT01VectorTitle)) {
                LearnDocText.footnote(language.text(.theoryT01Vector))
            }
        }
    }

    // MARK: - 怎么用

    private var howToUse: some View {
        LearnDocSectionCard(title: language.text(.theoryOnTable)) {
            TheoryNumberedList(steps: [
                .init(
                    language.text(.theoryT01CheckRoll),
                    detail: language.text(.theoryT01CheckRollDetail)
                ),
                .init(
                    language.text(.theoryT01GaugeHit),
                    detail: language.text(.theoryT01GaugeHitDetail)
                ),
                .init(
                    language.text(.theoryT01Gesture),
                    detail: language.text(.theoryT01GestureDetail)
                ),
                .init(
                    language.text(.theoryT01Speed),
                    detail: language.text(.theoryT01SpeedDetail)
                ),
            ])
        }
    }

    // MARK: - 袋口球半球双规则

    private var hangerHalfBall: some View {
        LearnDocSectionCard(title: language.text(.theoryT01Hanger)) {
            LearnDocText.body(language.text(.theoryT01HangerDetail))
            TheoryMatrixTable(
                columnTitles: [language.text(.theoryT01HangerColumn)],
                rows: [
                    .init(language.text(.theoryT01HangerRail), [language.text(.theoryT01HangerRailResult)]),
                    .init(language.text(.theoryT01HangerAcross), [language.text(.theoryT01HangerAcrossResult)]),
                ]
            )
            LearnDocText.footnote(language.text(.theoryT01HangerLimit))
        }
    }

    // MARK: - 适用边界

    private var scope: some View {
        LearnDocSectionCard(title: language.text(.theoryRuleScope)) {
            LearnDocText.body(language.text(.theoryT01Limits))
            LearnDocFormulaNest(title: language.text(.theoryT01Exceptions)) {
                LearnDocText.footnote(language.text(.theoryT01Extreme))
                LearnDocText.footnote(language.text(.theoryT01Spin))
                LearnDocText.footnote(language.text(.theoryT01Sidespin))
                LearnDocText.footnote(language.text(.theoryT01FullHit))
            }
        }
    }

    // MARK: - 常见误区（contracts T01.common_errors）

    private var mistakes: [TheoryMistakeCard.Mistake] {
        [
            .init(
                wrong: language.text(.theoryT01MistakeStop),
                right: language.text(.theoryT01ExplainStop)
            ),
            .init(
                wrong: language.text(.theoryT01MistakeInstant),
                right: language.text(.theoryT01ExplainInstant)
            ),
        ]
    }

    // MARK: - 页尾互链

    private var footerLinks: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.theoryRelatedPages))
                .font(.btTitle)
                .foregroundStyle(.btText)

            PracticeCTA(
                title: language.text(.theoryLinkSpinChange),
                destination: language.text(.theoryLinkShotPath)
                    .replacingOccurrences(of: "{page}", with: language.text(.practiceHomeComposer)),
                route: .shotSimulation
            )

            LearnDocTextLink(
                title: language.text(.theoryStun),
                subtitle: language.text(.theoryLinkStunAngle),
                route: .theoryPage(.t02)
            )
            LearnDocTextLink(
                title: language.text(.theoryTangent),
                subtitle: language.text(.theoryLinkTangentFollow),
                route: .theoryPage(.t03)
            )
            LearnDocTextLink(
                title: language.text(.practiceHomeSeparationChart),
                subtitle: language.text(.theoryLinkTipHeight),
                route: .separationAngleAtlas
            )
            LearnDocTextLink(
                title: language.text(.practiceHomeAiming),
                subtitle: language.text(.theoryLinkAim),
                route: .aimingPrinciple
            )

            LearnDocText.footnote(language.text(.theoryT01PracticeNote))
        }
    }
}

// MARK: - 主图：自然滚动偏约 30°（相对瞄准线）

/// 自然滚动碰后偏折示意：瞄准线 vs 滚动线，夹角随切角连续变化（半球 ≈34°，口诀取整 30°）。
///
/// 图元 ↔ 真源：
/// - 瞄准线 ← `scene.cue` → `scene.ghost`（方向 = `scene.aimDir`），过假想球后以白虚线延长，
///   延长线即偏折角的量角基准
/// - 滚动线 ← `SpinAndEnglishGeometry.rollingFollowDir` / `rollingFollowEnd`
/// - 夹角读数 ← `rollingDeflectionDegrees(cutAngleDeg:)`（contract T01 `key_formula`，单测对拍
///   「5/7 切线 + 2/7 瞄准线」向量法）；⛔ 不写死 30°，否则非半球档标签与图形自相矛盾
/// - 进球线 ← `objectBallEnd`；球形 ← `AimingMethodsGeometry.scene`
private struct RollThirtyDegreeFigure: View {
    @Environment(\.cueLanguage) private var language
    let cutAngleDeg: CGFloat

    /// 纯视觉长度（世界米）：只决定线画多长 / 角弧画多大，不参与几何断言。
    private enum Metrics {
        static let aimExtendFront: CGFloat = 0.20
        static let rollLength: CGFloat = 0.28
        static let angleArcRadius: CGFloat = 0.11
        /// 角标锚点：沿角平分线外推 + 朝滚动线一侧让位。
        /// 小切角时夹角只有十几度，标签放在角平分线上会压到目标球与进球线，故必须侧让。
        static let angleTagRadius: CGFloat = 0.105
        static let angleTagSideShift: CGFloat = 0.076
    }

    var body: some View {
        let scene = SpinAndEnglishGeometry.scene(cutAngleDeg: cutAngleDeg)
        let rollDir = SpinAndEnglishGeometry.rollingFollowDir(scene: scene)
        let rollWorldEnd = SpinAndEnglishGeometry.rollingFollowEnd(scene: scene,
                                                                   length: Metrics.rollLength)
        let deflection = SpinAndEnglishGeometry.rollingDeflectionDegrees(cutAngleDeg: cutAngleDeg)
        let obEnd = SpinAndEnglishGeometry.objectBallEnd(scene: scene)
        let aim = scene.aimDir

        return BTTableFigure(orientation: .landscape,
                             closeup: (center: CGPoint(x: 0.40, y: -0.16), halfHeight: 0.36)) { proj in
            let d = proj.ballDiameter
            let cue = proj.point(x: scene.cue.x, z: scene.cue.y)
            let ghost = proj.point(x: scene.ghost.x, z: scene.ghost.y)
            let target = proj.point(x: scene.target.x, z: scene.target.y)
            let q = proj.point(x: scene.contact.x, z: scene.contact.y)
            let rollEnd = proj.point(x: rollWorldEnd.x, z: rollWorldEnd.y)
            let potFar = proj.point(x: obEnd.x, z: obEnd.y)

            let aimFront = Self.view(proj, Self.offset(scene.ghost, aim, Metrics.aimExtendFront))
            let bisector = Self.unit(CGPoint(x: aim.x + rollDir.x, y: aim.y + rollDir.y))
            let sideShift = Self.unit(CGPoint(
                x: rollDir.x - bisector.x * (rollDir.x * bisector.x + rollDir.y * bisector.y),
                y: rollDir.y - bisector.y * (rollDir.x * bisector.x + rollDir.y * bisector.y)
            ))
            let arcControl = Self.view(
                proj, Self.offset(scene.ghost, bisector, Metrics.angleArcRadius * 1.12)
            )
            let arcTag = Self.view(
                proj,
                Self.offset(
                    Self.offset(scene.ghost, bisector, Metrics.angleTagRadius),
                    sideShift,
                    Metrics.angleTagSideShift
                )
            )

            ZStack {
                // 瞄准线（母球 → 假想球）：白实线主线，图上「原瞄准线」的本体。
                Path { p in p.move(to: cue); p.addLine(to: ghost) }
                    .stroke(FigureLine.aim.opacity(0.85), lineWidth: proj.lineMainWidth)

                // 瞄准线延长（假想球 → 前方）：白虚线对照层，偏折角就是从它量起。
                Path { p in p.move(to: ghost); p.addLine(to: aimFront) }
                    .stroke(FigureLine.hint.opacity(0.7),
                            style: StrokeStyle(
                                lineWidth: proj.lineHintWidth,
                                dash: FigureLine.hintDashPattern(width: proj.lineHintWidth)
                            ))

                Path { p in p.move(to: target); p.addLine(to: potFar) }
                    .stroke(FigureLine.pot(number: 1),
                            style: StrokeStyle(lineWidth: proj.lineMainWidth, dash: [5, 3]))

                Path { p in p.move(to: ghost); p.addLine(to: rollEnd) }
                    .stroke(FigureLine.separation, lineWidth: proj.lineMainWidth)

                // 夹角弧：两单位方向之间的短折线示意（非精确圆弧）。
                let a1 = Self.view(proj, Self.offset(scene.ghost, aim, Metrics.angleArcRadius))
                let a2 = Self.view(proj, Self.offset(scene.ghost, rollDir, Metrics.angleArcRadius))
                Path { p in
                    p.move(to: a1)
                    p.addQuadCurve(to: a2, control: arcControl)
                }
                .stroke(FigureLine.separation.opacity(0.85), lineWidth: proj.lineHintWidth)

                BTGhostCircle(diameter: d, showsAimPoint: false).position(ghost)
                BTFigureBall(number: 1, diameter: d).position(target)
                BTFigureBall(diameter: d).position(cue)
                BTContactDot(diameter: max(4, d * 0.22)).position(q)

                let turn = String(format: "%.0f", deflection)
                BTFigureTag(
                    text: language.text(.theoryT01TurnTag).replacingOccurrences(of: "{angle}", with: turn),
                    color: FigureLine.separation
                )
                .accessibilityLabel(language.text(.theoryT01TurnValue).replacingOccurrences(of: "{angle}", with: turn))
                .position(arcTag)
                BTFigureTag(text: language.text(.settingsAimLine))
                    .position(Self.alongLabel(from: cue, to: ghost, t: 0.59, offset: -25))
                BTFigureTag(text: language.text(.theoryT01RollTag), color: FigureLine.separation)
                    .accessibilityLabel(language.text(.theoryT01RollPath))
                    .position(Self.alongLabel(from: ghost, to: rollEnd, t: 1.0, offset: 14))
                BTFigureTag(text: language.text(.theoryObjectTag), color: FigureLine.pot(number: 1))
                    .accessibilityLabel(language.text(.sceneObjectLine))
                    .position(Self.alongLabel(from: target, to: potFar, t: 0.72, offset: -22))
                let clearance = min(12, max(0, (ghost.y - cue.y) * 0.4))
                TheoryCueLabelLayout(target: CGPoint(x: cue.x, y: cue.y + d / 2 + 12 + clearance)) {
                    BTFigureTag(text: language.text(.tableCueBall))
                }
                .frame(width: proj.size.width, height: proj.size.height)
            }
        }
    }

    private static func offset(_ p: CGPoint, _ dir: CGPoint, _ meters: CGFloat) -> CGPoint {
        CGPoint(x: p.x + dir.x * meters, y: p.y + dir.y * meters)
    }

    private static func view(_ proj: TableFigureProjection, _ p: CGPoint) -> CGPoint {
        proj.point(x: p.x, z: p.y)
    }

    private static func unit(_ v: CGPoint) -> CGPoint {
        let len = hypot(v.x, v.y)
        guard len > 1e-9 else { return .zero }
        return CGPoint(x: v.x / len, y: v.y / len)
    }

    private static func alongLabel(from a: CGPoint, to b: CGPoint,
                                   t: CGFloat, offset: CGFloat) -> CGPoint {
        let pt = CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
        let dx = b.x - a.x, dy = b.y - a.y
        let len = max(sqrt(dx * dx + dy * dy), 0.001)
        return CGPoint(x: pt.x - dy / len * offset, y: pt.y + dx / len * offset)
    }
}

// Both close-ups use a 0.36 m half-height. At the widest point of the cue ball’s
// sweep, its outer edge is 0.447 m from the view center. Keep that edge in frame.
struct TheoryCutFigureLayout: Layout {
    static func height(for width: CGFloat) -> CGFloat {
        min(250, width / 1.26)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 315
        return CGSize(width: width, height: Self.height(for: width))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
    }
}

// Place the cue label below the ball, allowing for the measured capsule in each language.
struct TheoryCueLabelLayout: Layout {
    let target: CGPoint

    static func center(for target: CGPoint, label: CGSize, in size: CGSize) -> CGPoint {
        let dx = label.width / 2 + 2
        let dy = label.height / 2 + 2
        return CGPoint(x: min(max(dx, target.x), size.width - dx),
                       y: min(max(dy, target.y), size.height - dy))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let label = subviews.first else { return }
        let point = Self.center(for: target, label: label.sizeThatFits(.unspecified), in: bounds.size)
        label.place(at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y),
                    anchor: .center, proposal: .unspecified)
    }
}

#if DEBUG
#Preview("Light") {
    NavigationStack { TheoryT01View() }
}

#Preview("Dark") {
    NavigationStack { TheoryT01View() }
        .preferredColorScheme(.dark)
}
#endif
