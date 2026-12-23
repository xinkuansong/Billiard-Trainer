import SwiftUI

/// 球理详情页「切线法则」（v30 W1 试点：物理定理模板样板；返工 r1 加页内说明图 + 风格收敛）。
///
/// - **取材**：`16.billiard_theory/theory/theorems/T03-tangent-line.md` §1–§5 +
///   vendored `Theory/contracts/theorem-tags.json` 的 T03 条目（`common_errors` / `key_data`）。
///   逐段取舍见 `docs/research/20260807-v30理论转写模板.md` §五 T03 对照表。
/// - **配图策略（r1 改）**：两张页内真台说明图，都用共享栈 `BTTableFigure` + `FigureLine` +
///   `BTFigureBall` / `BTGhostCircle` / `BTContactDot` / `BTFigureTag`（⛔ 无 Theory 专用绘图件）：
///   ① `TangentPerpendicularFigure`（本文件）画「切线 ⊥ 连心线」；
///   ② 三条参考线复用现有学页的 `SeparationPathsFigure`（`SpinAndEnglishView.swift`，
///      `emphasizeAll: true` 三条同显）。深链降级为「看更多」。
/// - **几何真源**：`SpinAndEnglishGeometry.scene / tangentDir / objectBallEnd` +
///   `AimingMethodsGeometry.scene`（后者被前者转调）。⛔ 页内零手填坐标常量；
///   只有「线段画多长」这类纯视觉长度是本页常量（`Metrics`，米）。
/// - **坐标契约回显**（技能 `geometry-spatial-reasoning` §1）：本页图走
///   SceneKit 世界台面米坐标，水平面 = X–Z（`CGPoint.x` = 世界 X，`.y` = 世界 Z），Y 朝上，
///   原点台心，单位米；`BTTableFigure(orientation: .landscape)` ⇒ 屏幕右 = +X、屏幕上 = −Z。
///   世界 → 视图为**均匀缩放**线性映射（`Backdrop.imagePoint` 与 `TableFigureProjection.point`
///   的 x/z 系数同为 `H/(2·orthoScale)`），故世界里的直角在屏上仍是直角。
/// - **正文几何纪律**：文字表述只用两球相对关系（切线 ⊥ 连心线、连心线 = 目标球入袋方向），
///   不含依赖球桌朝向的方位词，故无 portrait / landscape 屏幕系歧义。
struct TheoryT03View: View {
    @Environment(\.cueLanguage) private var language
    /// 共享切角 θ（5°–75°，对齐 `LearnControlStrip.Theta` 默认档）：只驱动球形。
    /// 切线本身由连心线决定 ⇒ 拖动 θ 时切线不动，正是本页要讲的「切线是纯几何」。
    @State private var cutAngleDeg: Double = AngleSceneCalculator.halfBall.cutAngleDegrees

    private var isHalfBall: Bool {
        abs(cutAngleDeg - AngleSceneCalculator.halfBall.cutAngleDegrees) < 0.5
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xxl) {
                TheoryPageHeader(
                    pageID: .t03,
                    headline: language.text(.theoryT03Heading),
                    detail: language.text(.theoryT03Lead),
                    caption: language.text(.theoryT03Caption)
                )

                LearnControlStrip.Theta(
                    cutAngleDeg: $cutAngleDeg,
                    caption: isHalfBall
                        ? language.text(.theoryT03Default)
                        : language.text(.theoryT03Adjusted),
                    accessibilityIdentifier: "theoryT03.thetaSlider"
                )

                whyItWorks
                referenceLines
                curveDelay
                findTangent
                pickPosition
                scope

                TheoryMistakeCard(mistakes: mistakes)

                footerLinks
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxxxl)
            .learnDocumentWidth()
        }
        .background { DailyTableOrientation(landscape: false, allowsTabletRotation: true) }
        .theoryPageChrome(title: language.text(.theoryTangent), stableReadingNavigation: true)
        .accessibilityIdentifier("theoryPage_t03")
    }

    // MARK: - 为什么一定是切线（T03 §2 直觉）+ 主图

    private var whyItWorks: some View {
        LearnDocSectionCard(title: language.text(.theoryT03Why)) {
            LearnDocText.body(language.text(.theoryT03Geometry))

            TheoryCutFigureLayout {
                TangentPerpendicularFigure(cutAngleDeg: CGFloat(cutAngleDeg))
            }
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("theoryT03.tangentFigure")

            LearnDocText.footnote(language.text(.theoryT03Legend))

            LearnDocText.body(language.text(.theoryT03Mechanics))
            LearnDocText.body(language.text(.theoryT03Baselines))
        }
    }

    // MARK: - 三条参考线（T03 §3 reference line 表）+ 复用三路径图

    private var referenceLines: some View {
        LearnDocSectionCard(title: language.text(.theoryT03References)) {
            LearnDocText.body(language.text(.theoryT03Compare))

            TheoryCutFigureLayout {
                SeparationPathsFigure(
                    selected: .stun,
                    cutAngleDeg: CGFloat(cutAngleDeg),
                    emphasizeAll: true
                )
            }
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("theoryT03.pathsFigure")

            TheoryMatrixTable(
                columnTitles: [language.text(.theoryT03SpinColumn), language.text(.theoryT03PathColumn)],
                rows: [
                    .init(language.text(.theoryT03Stun), [language.text(.theoryT03StunSpin), language.text(.theoryT03StunPath)]),
                    .init(language.text(.theoryT03Roll), [language.text(.theoryT03RollSpin), language.text(.theoryT03RollPath)]),
                    .init(language.text(.theoryT03Backspin), [language.text(.theoryT03DrawSpin), language.text(.theoryT03DrawPath)]),
                ]
            )
            LearnDocText.footnote(language.text(.theoryT03Schematic).replacingOccurrences(of: "{page}", with: language.text(.practiceHomeSeparationChart)))
            LearnDocText.footnote(language.text(.theoryT03Sliding))
        }
    }

    // MARK: - 沿切线能走多远（T03 §3 curve delay + 抛物线）

    private var curveDelay: some View {
        LearnDocSectionCard(title: language.text(.theoryT03Early)) {
            LearnDocText.body(language.text(.theoryT03Curve))
            LearnDocText.body(language.text(.theoryT03Check))
        }
    }

    // MARK: - 怎么在台上找到切线（T03 §5 三种可视化）

    private var findTangent: some View {
        LearnDocSectionCard(title: language.text(.theoryT03Find)) {
            LearnDocText.body(language.text(.theoryT03Ghost))
            TheoryNumberedList(steps: [
                .init(
                    language.text(.theoryT03Cue),
                    detail: language.text(.theoryT03CueDetail)
                ),
                .init(
                    language.text(.theoryT03Fingers),
                    detail: language.text(.theoryT03FingersDetail)
                ),
                .init(
                    language.text(.theoryT01Gesture),
                    detail: language.text(.theoryT03GestureDetail)
                ),
            ])
        }
    }

    // MARK: - 用切线挑走位（T03 §5.4 Come into the Line）

    private var pickPosition: some View {
        LearnDocSectionCard(title: language.text(.theoryT03Position)) {
            LearnDocText.body(language.text(.theoryT03NextLine))
            LearnDocText.body(language.text(.theoryT03Zone))
        }
    }

    // MARK: - 适用边界（T03 §4）

    private var scope: some View {
        LearnDocSectionCard(title: language.text(.theoryRuleScope)) {
            LearnDocText.body(language.text(.theoryT03FullHit))
            LearnDocFormulaNest(title: language.text(.theoryT03Distinctions)) {
                LearnDocText.footnote(language.text(.theoryT03Finish))
                LearnDocText.footnote(language.text(.theoryT03Cut))
            }
        }
    }

    // MARK: - 常见误区（contracts T03.common_errors 三条展开）

    private var mistakes: [TheoryMistakeCard.Mistake] {
        [
            .init(
                wrong: language.text(.theoryT03MistakeFinish),
                right: language.text(.theoryT03ExplainFinish)
            ),
            .init(
                wrong: language.text(.theoryT03MistakeHigh),
                right: language.text(.theoryT03ExplainHigh)
            ),
            .init(
                wrong: language.text(.theoryT03MistakeLine),
                right: language.text(.theoryT03ExplainLine)
            ),
        ]
    }

    // MARK: - 页尾互链（组件规范 §六：「相关页面」.btTitle + PracticeCTA ≤2 + 文字链）

    private var footerLinks: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.theoryRelatedPages))
                .font(.btTitle)
                .foregroundStyle(.btText)

            PracticeCTA(
                title: language.text(.theoryLinkTangentPosition),
                destination: language.text(.theoryLinkShotPath)
                    .replacingOccurrences(of: "{page}", with: language.text(.practiceHomeComposer)),
                route: .shotSimulation
            )

            LearnDocTextLink(
                title: language.text(.practiceHomeSpin),
                subtitle: language.text(.theoryLinkSpinAtContact),
                route: .spinAndEnglish
            )
            LearnDocTextLink(
                title: language.text(.practiceHomeSeparationChart),
                subtitle: language.text(.theoryLinkEightHeights),
                route: .separationAngleAtlas
            )

            LearnDocTextLink(
                title: language.text(.theoryNaturalAngle),
                subtitle: language.text(.theoryLinkRollingRange),
                route: .theoryPage(.t01)
            )
            LearnDocTextLink(
                title: language.text(.theoryStun),
                subtitle: language.text(.theoryLinkIdealStun),
                route: .theoryPage(.t02)
            )
            LearnDocText.footnote(language.text(.theoryT01PracticeNote))
        }
    }
}

// MARK: - 主图：切线 ⊥ 连心线

/// 「切线 ⊥ 连心线」真台说明图。
///
/// 每条线都由几何真源函数给出，本视图只负责画：
/// - 连心线：`scene.ghost` → `scene.target`（= `scene.potDir` 方向，两球心距恒 2R），向两端各延一段；
/// - 切线：过接触点 `scene.contact`，方向 `SpinAndEnglishGeometry.tangentDir`（真源里
///   由「瞄准方向在 ⊥n 分量」构造 ⇒ 与 n 的点积恒为 0，单测锁定）；
/// - 直角标记：两边分别沿 `tangentDir` 与 `−potDir`，故屏上直角与世界直角同一件事；
/// - 瞄准线：`scene.cue` → `scene.ghost`；进球线：`scene.target` →
///   `SpinAndEnglishGeometry.objectBallEnd`。
private struct TangentPerpendicularFigure: View {
    @Environment(\.cueLanguage) private var language
    let cutAngleDeg: CGFloat

    /// 纯视觉长度（世界米）：只决定线段画多长 / 直角标记画多大，不参与任何几何断言。
    private enum Metrics {
        static let tangentHalfLength: CGFloat = 0.20
        static let centerLineBackExtend: CGFloat = 0.13
        static let centerLineFrontExtend: CGFloat = 0.03
        static let rightAngleSide: CGFloat = CGFloat(AngleSceneCalculator.ballRadius) * 0.85
    }

    var body: some View {
        let scene = SpinAndEnglishGeometry.scene(cutAngleDeg: cutAngleDeg)
        let n = scene.potDir
        let t = SpinAndEnglishGeometry.tangentDir(scene: scene)
        let obEnd = SpinAndEnglishGeometry.objectBallEnd(scene: scene)

        // 取景同现有学页三路径图 / 切角全景图（`SeparationPathsFigure` / `AimingFigure`）。
        return BTTableFigure(orientation: .landscape,
                             closeup: (center: CGPoint(x: 0.40, y: -0.16), halfHeight: 0.36)) { proj in
            let d = proj.ballDiameter
            let cue = proj.point(x: scene.cue.x, z: scene.cue.y)
            let ghost = proj.point(x: scene.ghost.x, z: scene.ghost.y)
            let target = proj.point(x: scene.target.x, z: scene.target.y)
            let q = proj.point(x: scene.contact.x, z: scene.contact.y)
            let potFar = proj.point(x: obEnd.x, z: obEnd.y)

            let centerBack = Self.view(proj, Self.offset(scene.ghost, n, -Metrics.centerLineBackExtend))
            let centerFront = Self.view(proj, Self.offset(scene.target, n, Metrics.centerLineFrontExtend))
            let tanPlus = Self.view(proj, Self.offset(scene.contact, t, Metrics.tangentHalfLength))
            let tanMinus = Self.view(proj, Self.offset(scene.contact, t, -Metrics.tangentHalfLength))

            let s = Metrics.rightAngleSide
            let markA = Self.view(proj, Self.offset(scene.contact, t, s))
            let markB = Self.view(proj, Self.offset(Self.offset(scene.contact, t, s), n, -s))
            let markC = Self.view(proj, Self.offset(scene.contact, n, -s))
            let markTag = Self.view(
                proj, Self.offset(Self.offset(scene.contact, t, s * 3.8), n, -s * 3.8)
            )

            ZStack {
                // 瞄准线（母球 → 假想球）：白实线，主线宽保证在台呢底图上可读。
                Path { p in p.move(to: cue); p.addLine(to: ghost) }
                    .stroke(FigureLine.aim.opacity(0.75), lineWidth: proj.lineMainWidth)

                // 连心线（过两球心，含两端延长）：白虚线释义层。
                Path { p in p.move(to: centerBack); p.addLine(to: centerFront) }
                    .stroke(FigureLine.hint.opacity(0.85),
                            style: StrokeStyle(
                                lineWidth: proj.lineHintWidth,
                                dash: FigureLine.hintDashPattern(width: proj.lineHintWidth)
                            ))

                // 进球线（目标球 → 袋口方向）：绑目标球本色虚线。
                Path { p in p.move(to: target); p.addLine(to: potFar) }
                    .stroke(FigureLine.pot(number: 1),
                            style: StrokeStyle(lineWidth: proj.lineMainWidth, dash: [5, 3]))

                BTGhostCircle(diameter: d, showsAimPoint: false).position(ghost)
                BTFigureBall(number: 1, diameter: d).position(target)
                BTFigureBall(diameter: d).position(cue)

                // 切线（过接触点，⊥ 连心线）：品牌绿短虚线 = 90° 分离角释义线语言（DR-021）。
                Path { p in p.move(to: tanMinus); p.addLine(to: tanPlus) }
                    .stroke(FigureLine.separation,
                            style: StrokeStyle(
                                lineWidth: proj.lineMainWidth,
                                dash: FigureLine.hintDashPattern(width: proj.lineMainWidth)
                            ))

                // 直角标记：两边分别沿切线与连心线。
                Path { p in
                    p.move(to: markA)
                    p.addLine(to: markB)
                    p.addLine(to: markC)
                }
                .stroke(FigureLine.separation, lineWidth: proj.lineHintWidth)

                BTContactDot(diameter: max(4, d * 0.22)).position(q)

                BTFigureTag(text: "90°", color: FigureLine.separation)
                    .accessibilityLabel(language.text(.theoryT03RightAngle))
                    .position(markTag)
                BTFigureTag(text: language.text(.theoryTangentTag), color: FigureLine.separation)
                    .position(Self.alongLabel(from: q, to: tanPlus, t: 1, offset: -23))
                // 标签取「够读懂这张图」的最小集：假想球 / 接触点的解释由节内正文与
                // 三路径图承担，这里不再堆标签（两球心只隔 2R，标签会互叠）。
                BTFigureTag(text: language.text(.theoryT03Centers))
                    .accessibilityLabel(language.text(.theoryT03CentersAX))
                    .position(Self.alongLabel(from: centerBack, to: ghost, t: 0.02, offset: -24))
                BTFigureTag(text: language.text(.theoryObjectTag), color: FigureLine.pot(number: 1))
                    .accessibilityLabel(language.text(.sceneObjectLine))
                    .position(Self.alongLabel(from: target, to: potFar, t: 0.55, offset: -22))
                let clearance = min(12, max(0, (ghost.y - cue.y) * 0.4))
                TheoryCueLabelLayout(target: CGPoint(x: cue.x, y: cue.y + d / 2 + 12 + clearance)) {
                    BTFigureTag(text: language.text(.tableCueBall))
                }
                .frame(width: proj.size.width, height: proj.size.height)
            }
        }
    }

    /// 世界点沿单位方向平移（米）。
    private static func offset(_ p: CGPoint, _ dir: CGPoint, _ meters: CGFloat) -> CGPoint {
        CGPoint(x: p.x + dir.x * meters, y: p.y + dir.y * meters)
    }

    /// 世界台面点（`.x` = 世界 X，`.y` = 世界 Z）→ 视图点。
    private static func view(_ proj: TableFigureProjection, _ p: CGPoint) -> CGPoint {
        proj.point(x: p.x, z: p.y)
    }

    /// 视图系：沿线段取点后向法向偏移，放标签（同现有学页插图做法）。
    private static func alongLabel(from a: CGPoint, to b: CGPoint,
                                   t: CGFloat, offset: CGFloat) -> CGPoint {
        let pt = CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
        let dx = b.x - a.x, dy = b.y - a.y
        let len = max(sqrt(dx * dx + dy * dy), 0.001)
        return CGPoint(x: pt.x - dy / len * offset, y: pt.y + dx / len * offset)
    }
}

#if DEBUG
#Preview("Light") {
    NavigationStack {
        TheoryT03View()
    }
}

#Preview("Dark") {
    NavigationStack {
        TheoryT03View()
    }
    .preferredColorScheme(.dark)
}
#endif
