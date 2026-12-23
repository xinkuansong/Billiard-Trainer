import SwiftUI

/// 球理详情页「90° 法则」（v30 W2：物理定理批；与 T01 成对——滑动 vs 自然滚动）。
///
/// - **取材**：`16.billiard_theory/theory/theorems/T02-90-degree-rule.md` §1–§5 +
///   vendored `Theory/contracts/theorem-tags.json` 的 T02 条目。
///   逐段取舍见 `docs/research/20260807-v30理论转写模板.md` §5.5。
/// - **配图判类**：A 物理几何类 → 页内真台标注图 `StunNinetyFigure`。
///   几何真源：`SpinAndEnglishGeometry.scene / tangentDir / departureDir(.stun) /
///   separationDegrees` + `objectBallEnd`。教学折线下任意 θ 分离角恒 90°。
/// - **坐标契约回显**：同 T01 / T03——SceneKit 台面米，X–Z 水平，`landscape` 屏右=+X、屏上=−Z。
struct TheoryT02View: View {
    @Environment(\.cueLanguage) private var language
    @State private var cutAngleDeg: Double = AngleSceneCalculator.halfBall.cutAngleDegrees

    private var isHalfBall: Bool {
        abs(cutAngleDeg - AngleSceneCalculator.halfBall.cutAngleDegrees) < 0.5
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xxl) {
                TheoryPageHeader(
                    pageID: .t02,
                    headline: language.text(.theoryT02Heading),
                    detail: language.text(.theoryT02Lead),
                    caption: language.text(.theoryT02Caption)
                )

                LearnControlStrip.Theta(
                    cutAngleDeg: $cutAngleDeg,
                    caption: isHalfBall
                        ? language.text(.theoryT02Default)
                        : language.text(.theoryT02Adjusted),
                    accessibilityIdentifier: "theoryT02.thetaSlider"
                )

                whyItWorks
                howToGetStun
                howToUse
                scope

                TheoryMistakeCard(mistakes: mistakes)

                footerLinks
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxxxl)
            .learnDocumentWidth()
        }
        .background { DailyTableOrientation(landscape: false, allowsTabletRotation: true) }
        .theoryPageChrome(title: language.text(.theoryStun), stableReadingNavigation: true)
        .accessibilityIdentifier("theoryPage_t02")
    }

    // MARK: - 为什么是 90°

    private var whyItWorks: some View {
        LearnDocSectionCard(title: language.text(.theoryT02Why)) {
            LearnDocText.body(language.text(.theoryT02Mechanics))

            TheoryCutFigureLayout {
                StunNinetyFigure(cutAngleDeg: CGFloat(cutAngleDeg))
            }
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("theoryT02.stunFigure")

            LearnDocText.footnote(language.text(.theoryT02Legend))

            LearnDocText.body(language.text(.theoryT02Stun))
            LearnDocText.body(language.text(.theoryT02Roll))
        }
    }

    // MARK: - 怎么做出滑动

    private var howToGetStun: some View {
        LearnDocSectionCard(title: language.text(.theoryT02How)) {
            LearnDocText.body(language.text(.theoryT02Timing))
            TheoryMatrixTable(
                columnTitles: [language.text(.theoryT02Adjustments)],
                rows: [
                    .init(language.text(.theoryT02Close), [language.text(.theoryT02CloseDetail)]),
                    .init(language.text(.theoryT02Far), [language.text(.theoryT02FarDetail)]),
                    .init(language.text(.theoryT02Change), [language.text(.theoryT02ChangeDetail)]),
                ]
            )
            LearnDocText.footnote(language.text(.theoryT02Practice))
        }
    }

    // MARK: - 怎么用

    private var howToUse: some View {
        LearnDocSectionCard(title: language.text(.theoryOnTable)) {
            TheoryNumberedList(steps: [
                .init(
                    language.text(.theoryT02FindLine),
                    detail: language.text(.theoryT02FindLineDetail)
                ),
                .init(
                    language.text(.theoryT02Match),
                    detail: language.text(.theoryT02MatchDetail)
                ),
                .init(
                    language.text(.theoryT02Margin),
                    detail: language.text(.theoryT02MarginDetail)
                ),
            ])
        }
    }

    // MARK: - 适用边界

    private var scope: some View {
        LearnDocSectionCard(title: language.text(.theoryRuleScope)) {
            LearnDocText.body(language.text(.theoryT02Limits))
            LearnDocFormulaNest(title: language.text(.theoryT02Exceptions)) {
                LearnDocText.footnote(language.text(.theoryT02FullHit))
                LearnDocText.footnote(language.text(.theoryT02Draw))
                LearnDocText.footnote(language.text(.theoryT02Follow))
                LearnDocText.footnote(language.text(.theoryT02Side))
            }
        }
    }

    // MARK: - 常见误区（contracts T02.common_errors）

    private var mistakes: [TheoryMistakeCard.Mistake] {
        [
            .init(
                wrong: language.text(.theoryT02MistakeStop),
                right: language.text(.theoryT02ExplainStop)
            ),
            .init(
                wrong: language.text(.theoryT02MistakeDistance),
                right: language.text(.theoryT02ExplainDistance)
            ),
            .init(
                wrong: language.text(.theoryT02MistakeStart),
                right: language.text(.theoryT02ExplainStart)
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
                title: language.text(.theoryLinkTangentPosition),
                destination: language.text(.theoryLinkShotPath)
                    .replacingOccurrences(of: "{page}", with: language.text(.practiceHomeComposer)),
                route: .shotSimulation
            )

            LearnDocTextLink(
                title: language.text(.theoryTangent),
                subtitle: language.text(.theoryLinkTangentCenter),
                route: .theoryPage(.t03)
            )
            LearnDocTextLink(
                title: language.text(.theoryNaturalAngle),
                subtitle: language.text(.theoryLinkRollingAngle),
                route: .theoryPage(.t01)
            )
            LearnDocTextLink(
                title: language.text(.practiceHomeSeparationChart),
                subtitle: language.text(.theoryLinkTipHeight),
                route: .separationAngleAtlas
            )

            LearnDocText.footnote(language.text(.theoryT02PracticeNote))
        }
    }
}

// MARK: - 主图：滑动分离角 90°

/// 滑动碰后：切线 ⊥ 进球线（分离角 90°）。
///
/// 图元 ↔ 真源：
/// - 切线 / 滑动线 ← `tangentDir` / `departureDir(.stun)` / `pathEnd(.stun)`
/// - 进球线 ← `potDir` / `objectBallEnd`
/// - 直角 ← `separationDegrees(.stun)` 恒 90°（单测全域 θ 锁定）
private struct StunNinetyFigure: View {
    @Environment(\.cueLanguage) private var language
    let cutAngleDeg: CGFloat

    private enum Metrics {
        static let rightAngleSide: CGFloat = CGFloat(AngleSceneCalculator.ballRadius) * 0.9
    }

    var body: some View {
        let scene = SpinAndEnglishGeometry.scene(cutAngleDeg: cutAngleDeg)
        let n = scene.potDir
        let t = SpinAndEnglishGeometry.tangentDir(scene: scene)
        let stunEnd = SpinAndEnglishGeometry.pathEnd(scene: scene, state: .stun)
        let obEnd = SpinAndEnglishGeometry.objectBallEnd(scene: scene)

        return BTTableFigure(orientation: .landscape,
                             closeup: (center: CGPoint(x: 0.40, y: -0.16), halfHeight: 0.36)) { proj in
            let d = proj.ballDiameter
            let cue = proj.point(x: scene.cue.x, z: scene.cue.y)
            let ghost = proj.point(x: scene.ghost.x, z: scene.ghost.y)
            let target = proj.point(x: scene.target.x, z: scene.target.y)
            let q = proj.point(x: scene.contact.x, z: scene.contact.y)
            let pathFar = proj.point(x: stunEnd.x, z: stunEnd.y)
            let potFar = proj.point(x: obEnd.x, z: obEnd.y)

            let s = Metrics.rightAngleSide
            // 直角画在假想球心处：一边沿切线，一边沿进球方向。
            let markA = Self.view(proj, Self.offset(scene.ghost, t, s))
            let markB = Self.view(proj, Self.offset(Self.offset(scene.ghost, t, s), n, s))
            let markC = Self.view(proj, Self.offset(scene.ghost, n, s))
            let markTag = Self.view(
                proj, Self.offset(Self.offset(scene.ghost, t, s * 3.4), n, s * 3.4)
            )

            ZStack {
                // 瞄准线（母球 → 假想球）：白实线，主线宽保证在台呢底图上可读。
                Path { p in p.move(to: cue); p.addLine(to: ghost) }
                    .stroke(FigureLine.aim.opacity(0.75), lineWidth: proj.lineMainWidth)

                Path { p in p.move(to: target); p.addLine(to: potFar) }
                    .stroke(FigureLine.pot(number: 1),
                            style: StrokeStyle(lineWidth: proj.lineMainWidth, dash: [5, 3]))

                Path { p in p.move(to: ghost); p.addLine(to: pathFar) }
                    .stroke(FigureLine.separation,
                            style: StrokeStyle(
                                lineWidth: proj.lineMainWidth,
                                dash: FigureLine.hintDashPattern(width: proj.lineMainWidth)
                            ))

                Path { p in
                    p.move(to: markA)
                    p.addLine(to: markB)
                    p.addLine(to: markC)
                }
                .stroke(FigureLine.separation, lineWidth: proj.lineHintWidth)

                BTGhostCircle(diameter: d, showsAimPoint: false).position(ghost)
                BTFigureBall(number: 1, diameter: d).position(target)
                BTFigureBall(diameter: d).position(cue)
                BTContactDot(diameter: max(4, d * 0.22)).position(q)

                BTFigureTag(text: "90°", color: FigureLine.separation)
                    .accessibilityLabel(language.text(.theoryT02RightAngle))
                    .position(markTag)
                BTFigureTag(text: language.text(.settingsAimLine))
                    .position(Self.alongLabel(from: cue, to: ghost, t: 0.59, offset: -25))
                BTFigureTag(text: language.text(.theoryTangentTag), color: FigureLine.separation)
                    .accessibilityLabel(language.text(.theoryT02Tangent))
                    .position(Self.alongLabel(from: ghost, to: pathFar, t: 0.72, offset: 28))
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

    private static func offset(_ p: CGPoint, _ dir: CGPoint, _ meters: CGFloat) -> CGPoint {
        CGPoint(x: p.x + dir.x * meters, y: p.y + dir.y * meters)
    }

    private static func view(_ proj: TableFigureProjection, _ p: CGPoint) -> CGPoint {
        proj.point(x: p.x, z: p.y)
    }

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
    NavigationStack { TheoryT02View() }
}

#Preview("Dark") {
    NavigationStack { TheoryT02View() }
        .preferredColorScheme(.dark)
}
#endif
