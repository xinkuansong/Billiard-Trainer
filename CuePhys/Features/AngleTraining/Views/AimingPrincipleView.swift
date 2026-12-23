import SwiftUI
import SceneKit

/// 瞄准原理（问题集合条 1 生产级重组 → v14 B3 文档学页壳）：
/// ① 名词系统（母球/目标球/假想球/瞄准线/进球线/瞄准点/接触点，配图逐一标注）
/// ② 为什么用角度瞄准（第三人称角度 → 第一人称瞄准点的转化）
/// ③ 什么是切角（θ 标在瞄准线与进球线**反向延长线**的夹角处）
/// ④ 公式推导（D-v14-5：次级卡收拢）⑤ 核心公式速查（同上）
/// ⑥ 假想球法三步 ⑦ 厚薄球对照 ⑧ 练习导流（D-v14-6：学→练 CTA + 轻量互链）
struct AimingPrincipleView: View {
    @Environment(\.cueLanguage) private var language
    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xxl) {
                termsSection
                whyAngleSection
                cutAngleSection
                derivationSection
                coreFormulaSection
                ghostBallSection
                thicknessSection
                // 学→练导流（T-P18-51）：原理学完 → 抽象估角第 1 步。大卡 ≤2（本页 1）。
                PracticeCTA(title: language.text(.historyCognitivePrediction),
                            destination: language.text(.aimCheck),
                            route: .geometricQuiz)
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxxxl)
            .learnDocumentWidth()
        }
        .background(.btBG)
        .background { DailyTableOrientation(landscape: false, allowsTabletRotation: true) }
        .navigationTitle(language.text(.practiceHomeAiming))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    // MARK: - Section 1: 名词系统

    private var termsSection: some View {
        LearnDocSectionCard(title: language.text(.aimTerms)) {
            LearnDocText.body(language.text(.aimIntro))

            AimingFigure(showsGlossaryLabels: true)
                .frame(height: 250)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))

            VStack(alignment: .leading, spacing: Spacing.sm) {
                termRow(language.text(.tableCueBall), language.text(.aimCueDefinition))
                termRow(language.text(.tableObjectBall), language.text(.aimTargetDefinition))
                termRow(language.text(.tableGhost), language.text(.aimGhostDefinition))
                termRow(language.text(.settingsAimLine), language.text(.aimLineDefinition))
                termRow(language.text(.sceneObjectLine), language.text(.aimPocketDefinition))
                termRow(language.text(.chartAim), language.text(.aimPointDefinition))
                termRow(language.text(.aimTouchTitle), language.text(.aimTouchDefinition))
            }

            // P1.3：接触点 ≠ 瞄准点——误区旁注保持次级色。
            HStack(alignment: .top, spacing: Spacing.sm) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(.btTeachingGuide)
                LearnDocText.footnote(language.text(.aimContactGuide))
            }
            .padding(Spacing.md)
            .background(Color.btTeachingGuide.opacity(0.10))
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
        }
    }

    private func termRow(_ term: String, _ desc: String) -> some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            Text(term)
                .font(.btSubheadlineMedium)
                .foregroundStyle(.btPrimary)
                .frame(width: language == .english ? 82 : 52, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            Text(desc)
                .learnDocBodyStyle()
        }
    }

    // MARK: - Section 2: 为什么用角度瞄准

    private var whyAngleSection: some View {
        LearnDocSectionCard(title: language.text(.aimWhy)) {
            LearnDocText.body(language.text(.aimTop))
            LearnDocText.body(language.text(.aimPerspective))
            LearnDocText.body(language.text(.aimRelationship))

            // D-v14-6：同「学」互链用轻量文字行，不占 PracticeCTA 大卡配额。
            LearnDocTextLink(
                title: language.text(.practiceHomeMethods),
                subtitle: language.text(.adjustMethodsLink),
                route: .aimingMethods
            )
        }
    }

    // MARK: - Section 3: 什么是切角

    private var cutAngleSection: some View {
        LearnDocSectionCard(title: language.text(.aimDefinition)) {
            AimingFigure(showsGlossaryLabels: false)
                .frame(height: 250)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))

            LearnDocText.body(language.text(.aimDefinitionBody))
        }
    }

    // MARK: - Section 4: 公式推导（D-v14-5 次级收拢）

    private var derivationSection: some View {
        LearnDocSectionCard(title: language.text(.aimDerive), titleLevel: .subsection) {
            LearnDocText.body(language.text(.aimDeriveBody))

            LearnDocFormulaNest(title: language.text(.aimTriangle)) {
                DerivationFigure()
                    .frame(height: 210)
                    .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))

                VStack(alignment: .leading, spacing: Spacing.sm) {
                    derivationStep(1, language.text(.aimTriangleOne))
                    derivationStep(2, language.text(.aimTriangleTwo))
                    derivationStep(3, language.text(.aimTriangleThree))
                }

                LearnDocText.footnote(language.text(.aimTriangleSide))
            }
        }
    }

    private func derivationStep(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            Text("\(n)")
                .font(.btCaption2)
                .foregroundStyle(.white)
                .frame(width: 18, height: 18)
                .background(Color.btPrimary, in: Circle())
            Text(text)
                .learnDocFootnoteStyle()
        }
    }

    // MARK: - Section 5: 核心公式速查（D-v14-5 次级收拢）

    private var coreFormulaSection: some View {
        LearnDocSectionCard(title: language.text(.aimFormula), titleLevel: .subsection) {
            LearnDocText.body(language.text(.aimFormulaBody))

            LearnDocFormulaNest(title: language.text(.aimQuick)) {
                HStack {
                    Spacer()
                    Text("d = 2R × sin(θ)")
                        .font(.system(size: 18, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.btPrimary)
                        .padding(.horizontal, Spacing.lg)
                        .padding(.vertical, Spacing.sm)
                        .background(Color.btPrimaryMuted)
                        .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
                    Spacer()
                }

                VStack(alignment: .leading, spacing: Spacing.xs) {
                    formulaRow("d", language.text(.aimVariableD))
                    formulaRow("R", language.text(.aimVariableR))
                    formulaRow("θ", language.text(.aimVariableCut))
                    formulaRow("d/R", language.text(.aimVariableRatio))
                }

                formulaExampleCanvas
                    .frame(height: 140)
                    .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))

                LearnDocText.footnote(language.text(.aimHalfExample))

                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(language.text(.aimDerived))
                        .font(.btCaption)
                        .fontWeight(.semibold)
                        .foregroundStyle(.btText)
                    Text(language.text(.aimContactFormula))
                        .font(.system(size: 14, design: .monospaced))
                        .foregroundStyle(.btText)
                    LearnDocText.footnote(language.text(.aimContactHalf))
                }
            }
        }
    }

    private func formulaRow(_ symbol: String, _ desc: String) -> some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            Text(symbol)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundStyle(.btPrimary)
                .frame(width: 30, alignment: .trailing)
            Text(desc)
                .learnDocFootnoteStyle()
        }
    }

    private var formulaExampleCanvas: some View {
        FormulaFigure()
    }

    // MARK: - Section 6: Ghost Ball Method

    private var ghostBallSection: some View {
        LearnDocSectionCard(title: language.text(.aimGhostMethod)) {
            ghostBallStep(number: 1, title: language.text(.aimPocketStep),
                         description: language.text(.aimPocketStepBody))

            ghostBallStep(number: 2, title: language.text(.aimGhostStep),
                         description: language.text(.aimGhostStepBody))

            ghostBallStep(number: 3, title: language.text(.aimStrokeStep),
                         description: language.text(.aimStrokeStepBody))
        }
    }

    private func ghostBallStep(number: Int, title: String, description: String) -> some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            Text(language.countText(.aimStep, number))
                .fixedSize(horizontal: true, vertical: false)
                .font(.btCaption2)
                .foregroundStyle(.white)
                .padding(.horizontal, Spacing.sm)
                .padding(.vertical, Spacing.xs)
                .background(Color.btPrimary)
                .clipShape(Capsule())

            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(title)
                    .font(.btHeadline)
                    .foregroundStyle(.btText)
                LearnDocText.body(description)
            }
        }
    }

    // MARK: - Section 7: Thickness Concept

    private var thicknessSection: some View {
        LearnDocSectionCard(title: language.text(.aimFullness)) {
            LearnDocText.body(language.text(.aimOverlap))
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())],
                      spacing: Spacing.lg) {
                thicknessCard(from: AngleSceneCalculator.fullBall, offset: "0%")
                thicknessCard(from: AngleSceneCalculator.threeQuarterBall, offset: "25%")
                thicknessCard(from: AngleSceneCalculator.halfBall, offset: "50%")
                thicknessCard(from: AngleSceneCalculator.thinBall, offset: "100%")
            }
        }
    }

    private func thicknessCard(from thickness: AngleSceneCalculator.NamedBallThickness,
                               offset: String) -> some View {
        let angleText = thickness.cutAngleDegrees == thickness.cutAngleDegrees.rounded()
            ? "\(Int(thickness.cutAngleDegrees))°"
            : String(format: "%.1f°", thickness.cutAngleDegrees)
        let dOverRText = thickness.dOverR == thickness.dOverR.rounded()
            ? String(format: "%.0f", thickness.dOverR)
            : String(format: "%.2f", thickness.dOverR)
        return thicknessCard(
            name: thickness.displayName(in: language),
            angle: angleText,
            offset: offset,
            dOverR: dOverRText,
            overlapFraction: CGFloat(thickness.overlap)
        )
    }

    private func thicknessCard(name: String, angle: String, offset: String, dOverR: String, overlapFraction: CGFloat) -> some View {
        VStack(spacing: Spacing.sm) {
            thicknessCanvas(overlapFraction: overlapFraction)
                .frame(height: 80)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))

            Text(name)
                .font(.btSubheadlineMedium)
                .foregroundStyle(.btText)

            Text("\(angle) | d/R \(dOverR)")
                .font(.btCaption)
                .foregroundStyle(.btText)
        }
    }

    private func thicknessCanvas(overlapFraction: CGFloat) -> some View {
        // 真台特写（T-P18-46）：真实台呢底 + 真球面，错位量按真实球径几何。
        let r = CGFloat(AngleSceneCalculator.ballRadius)
        return BTTableFigure(orientation: .landscape,
                             closeup: (center: .zero, halfHeight: r * 1.65)) { proj in
            let d = proj.ballDiameter
            let sep = d * (1 - overlapFraction)
            // 目标球居右，母球居左错位重叠：θ 越大错位越多（越"薄"）。
            BTFigureBall(number: 1, diameter: d, showsShadow: false)
                .position(x: proj.size.width / 2 + sep / 2, y: proj.size.height / 2)
            BTFigureBall(diameter: d, showsShadow: false)
                .position(x: proj.size.width / 2 - sep / 2, y: proj.size.height / 2)
        }
    }
}

// MARK: - Aiming geometry figures

/// 切角全景（真台化，T-P18-46 / G1 口径）：真实 USDZ 台底图上，用 §1.2 线语言画出
/// 母球 / 目标球 / 假想球（虚线圈，无球心红点）/ 进球线（绑球色，带文字标签）/
/// 瞄准线（白实线，带文字标签）/ θ 弧——标在两线**反向延长线**的夹角处（条 1.3）。
/// 瞄准点（红点）按 G1 定义 = 目标球心到瞄准线的垂足，位于「过目标球心、垂直于
/// 瞄准线的直线」（白色细虚线）与瞄准线的交点处。
/// 几何走世界坐标真源：假想球 = 目标球心 − 2R×进球方向，瞄向索引 1 袋口。
/// 「右上角袋」为 landscape 屏幕名（本图 `BTTableFigure.orientation == .landscape`，DR-063 对照列）。
private struct AimingFigure: View {
    @Environment(\.cueLanguage) private var language
    /// 名词系统模式：加标「瞄准点 / 接触点」详注（条 1.1 配图）。
    var showsGlossaryLabels = false

    /// 教学示例切角（°）：中等偏厚的一杆，θ 弧展开清晰。
    private let cutAngleDeg: CGFloat = 32
    private let targetNumber = 1

    private struct Layout {
        let target: CGPoint
        let pocket: CGPoint
        let ghost: CGPoint
        let cue: CGPoint
        let contact: CGPoint
        /// G1 瞄准点：目标球心到瞄准线的垂足。
        let aimPoint: CGPoint
        let d: CGFloat
        let potAngle: CGFloat
        let aimAngle: CGFloat
        let arcR: CGFloat
        let extLen: CGFloat
    }

    var body: some View {
        // 半台特写取景（覆盖右上 1/4 台 + 袋口方向）：底图是同一张真台（含真实库边）。
        // P1.1（问题集合 v3）：母球沿瞄准线距假想球拉开到 0.42m（旧 0.24m），取景
        // halfHeight 0.30→0.36、中心 x 0.50→0.40——数值核验（aspect≈1.44）：
        // 视窗 X∈[−0.12,0.92]、Z∈[−0.52,0.20]；cue≈(−0.018,−0.084) 全球在框内
        //（左缘余量 ≈0.10m），进球线可见段 ≈0.56m（旧取景下几乎不可见）。
        BTTableFigure(orientation: .landscape,
                      closeup: (center: CGPoint(x: 0.40, y: -0.16), halfHeight: 0.36)) { proj in
            let l = layout(proj)
            ZStack {
                // 进球线（目标球 → 袋口）：绑目标球本色（线语言 v2 虚线）。
                Path { p in p.move(to: l.target); p.addLine(to: l.pocket) }
                    .stroke(FigureLine.pot(number: targetNumber),
                            style: StrokeStyle(lineWidth: proj.lineMainWidth, dash: [6, 4]))

                // 瞄准线（母球 → 假想球，延伸至 G1 瞄准点）：白实线 lineMain。
                Path { p in p.move(to: l.cue); p.addLine(to: l.aimPoint) }
                    .stroke(FigureLine.aim, lineWidth: proj.lineMainWidth)

                // 反向延长线（细虚线）：两条线过假想球心向后延伸，θ 标在这里（条 1.3）。
                Path { p in
                    p.move(to: l.ghost)
                    p.addLine(to: CGPoint(x: l.ghost.x - l.extLen * cos(l.potAngle),
                                          y: l.ghost.y - l.extLen * sin(l.potAngle)))
                }
                .stroke(FigureLine.pot(number: targetNumber).opacity(0.55),
                        style: StrokeStyle(lineWidth: proj.lineHintWidth, dash: [3, 3]))
                Path { p in
                    p.move(to: l.ghost)
                    p.addLine(to: CGPoint(x: l.ghost.x - l.extLen * cos(l.aimAngle),
                                          y: l.ghost.y - l.extLen * sin(l.aimAngle)))
                }
                .stroke(FigureLine.aim.opacity(0.55),
                        style: StrokeStyle(lineWidth: proj.lineHintWidth, dash: [3, 3]))

                // θ 弧（品牌绿）：顶点 = 假想球心，展开在反向延长线之间。
                Path { p in
                    p.addArc(center: l.ghost, radius: l.arcR,
                             startAngle: .radians(l.aimAngle + .pi),
                             endAngle: .radians(l.potAngle + .pi),
                             clockwise: l.aimAngle > l.potAngle)
                }
                .stroke(FigureLine.contact, lineWidth: proj.lineHintWidth)

                // G1 垂线（过目标球心、垂直于瞄准线，白色细虚线）：与瞄准线交于瞄准点。
                // 方向 = 目标球心 → 垂足，向两端各延一段。
                if showsGlossaryLabels {
                    let v = CGPoint(x: l.aimPoint.x - l.target.x,
                                    y: l.aimPoint.y - l.target.y)
                    let vLen = max(hypot(v.x, v.y), 0.001)
                    let u = CGPoint(x: v.x / vLen, y: v.y / vLen)
                    let ext = l.d * 0.8
                    Path { p in
                        p.move(to: CGPoint(x: l.target.x - u.x * ext,
                                           y: l.target.y - u.y * ext))
                        p.addLine(to: CGPoint(x: l.aimPoint.x + u.x * ext,
                                              y: l.aimPoint.y + u.y * ext))
                    }
                    .stroke(FigureLine.hint.opacity(0.7),
                            style: StrokeStyle(lineWidth: proj.lineHintWidth, dash: [4, 3]))
                }

                BTGhostCircle(diameter: l.d, showsAimPoint: false).position(l.ghost)
                BTFigureBall(number: targetNumber, diameter: l.d).position(l.target)
                BTFigureBall(diameter: l.d).position(l.cue)
                // 接触点画在球面之上（与场景页 contactDot 浮于球面同序）。
                BTContactDot(diameter: max(4, l.d * 0.22)).position(l.contact)
                // G1 瞄准点（红点）：目标球心到瞄准线的垂足，画在瞄准线上。
                BTAimPointDot(diameter: max(4, l.d * 0.14)).position(l.aimPoint)

                BTFigureTag(text: "θ \(Int(cutAngleDeg))°")
                    .position(x: l.ghost.x - (l.arcR + 18) * cos((l.potAngle + l.aimAngle) / 2),
                              y: l.ghost.y - (l.arcR + 18) * sin((l.potAngle + l.aimAngle) / 2))
                // 窄图中母球靠左。让胶囊按本地化宽度向右避让，放在球上方避开下方的瞄准线标签。
                let inset: CGFloat = 4
                BTFigureTag(text: language.text(.tableCueBall))
                    .accessibilityIdentifier(showsGlossaryLabels ? "aim.terms.cue" : "aim.cut.cue")
                    .frame(minWidth: max(0, 2 * (l.cue.x - inset)))
                    .fixedSize()
                    .frame(width: max(0, proj.size.width - 2 * inset), alignment: .leading)
                    .position(x: proj.size.width / 2, y: l.cue.y - l.d / 2 - 12)
                if !showsGlossaryLabels {
                    BTFigureTag(text: language.text(.tableObjectBall)).position(x: l.target.x + l.d * 0.8, y: l.target.y + l.d / 2 + 14)
                    BTFigureTag(text: language.text(.tableGhost), color: FigureLine.contact)
                        .position(x: l.ghost.x - l.d * 0.9, y: l.ghost.y - l.d / 2 - 12)
                }

                // 线标签（条 1.2）：贴线段靠端点 30% 处外侧，避开假想球标注群。
                BTFigureTag(text: language.text(.settingsAimLine))
                    .position(alongLabel(from: l.cue, to: l.ghost, t: 0.32, offset: 14))
                // t=0.35：取景右缘约在 target→pocket 的 t≈0.53 处，再靠外会被裁掉。
                BTFigureTag(text: language.text(.theoryObjectTag), color: FigureLine.pot(number: targetNumber))
                    .position(alongLabel(from: l.target, to: l.pocket, t: 0.35, offset: -14))

                if showsGlossaryLabels {
                    let dx = max(48, l.d * 1.8), dy = max(32, l.d * 1.4)
                    pointLabel(language.text(.tableGhost), anchor: l.ghost,
                        at: CGPoint(x: l.ghost.x - dx, y: l.ghost.y - dy), color: FigureLine.contact)
                    pointLabel(language.text(.aimContactTag), anchor: l.contact,
                        at: CGPoint(x: l.target.x + dx, y: l.target.y - dy), color: FigureLine.contact)
                    pointLabel(language.text(.tableObjectBall), anchor: l.target,
                        at: CGPoint(x: l.target.x + dx, y: l.target.y), color: .white)
                    pointLabel(language.text(.chartAim), anchor: l.aimPoint,
                        at: CGPoint(x: l.aimPoint.x + dx, y: l.aimPoint.y + dy), color: FigureLine.aimPoint)
                }
            }
        }
    }

    private func pointLabel(_ title: String, anchor: CGPoint, at point: CGPoint, color: Color) -> some View {
        ZStack {
            Path { $0.move(to: anchor); $0.addLine(to: point) }
                .stroke(color.opacity(0.5), lineWidth: 0.8)
            BTFigureTag(text: title, color: color).position(point)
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

    private func layout(_ proj: TableFigureProjection) -> Layout {
        let r = CGFloat(AngleSceneCalculator.ballRadius)

        // 世界几何（米）：目标球 → pocket index 1（landscape 屏幕「右上角袋」，DR-063）。
        let targetW = CGPoint(x: 0.45, y: -0.12)
        let pocketW3 = AngleSceneCalculator.pocketMarkerPositions(surfaceY: 0)[1]
        let pocketW = CGPoint(x: CGFloat(pocketW3.x), y: CGFloat(pocketW3.z))
        let potDir = unit(from: targetW, to: pocketW)
        let ghostW = CGPoint(x: targetW.x - 2 * r * potDir.x,
                             y: targetW.y - 2 * r * potDir.y)
        // 瞄准方向 = 进球方向绕假想球旋 θ（母球从另一侧来）。
        let a: CGFloat = cutAngleDeg * .pi / 180
        let cosA: CGFloat = cos(a)
        let sinA: CGFloat = sin(a)
        let aimDir = CGPoint(x: potDir.x * cosA - potDir.y * sinA,
                             y: potDir.x * sinA + potDir.y * cosA)
        // P1.1：母球沿瞄准线距假想球 0.42m（旧 0.24m 过近致文字拥挤）。
        let cueW = CGPoint(x: ghostW.x - aimDir.x * 0.42, y: ghostW.y - aimDir.y * 0.42)

        let target = proj.point(x: targetW.x, z: targetW.y)
        let pocket = proj.point(x: pocketW.x, z: pocketW.y)
        let ghost = proj.point(x: ghostW.x, z: ghostW.y)
        let cue = proj.point(x: cueW.x, z: cueW.y)
        let d = proj.ballDiameter

        // G1 瞄准点：目标球心到瞄准线（cue→ghost）的垂足（投影为仿射变换，
        // 视图坐标下计算与世界坐标等价）。
        let aimPoint = AimPointGeometry.aimPoint(
            lineOrigin: cue,
            direction: CGPoint(x: ghost.x - cue.x, y: ghost.y - cue.y),
            targetCenter: target)

        return Layout(target: target,
                      pocket: pocket,
                      ghost: ghost,
                      cue: cue,
                      contact: CGPoint(x: (target.x + ghost.x) / 2,
                                       y: (target.y + ghost.y) / 2),
                      aimPoint: aimPoint,
                      d: d,
                      potAngle: atan2(pocket.y - ghost.y, pocket.x - ghost.x),
                      aimAngle: atan2(ghost.y - cue.y, ghost.x - cue.x),
                      arcR: d * 1.15,
                      extLen: d * 2.1)
    }

    private func unit(from a: CGPoint, to b: CGPoint) -> CGPoint {
        let dx = b.x - a.x
        let dy = b.y - a.y
        let len = sqrt(dx * dx + dy * dy)
        guard len > 0.0001 else { return .zero }
        return CGPoint(x: dx / len, y: dy / len)
    }
}

/// 公式推导图（条 1.5）：直角三角形的几何来历。
/// 假想球心 G — 目标球心 T 连线（= 进球线反向，长 2R，斜边）；
/// 过 G 的瞄准线（白实线）；从 T 向瞄准线作垂线（金，= 横移量 d）；θ 弧标在 G。
private struct DerivationFigure: View {
    @Environment(\.cueLanguage) private var language
    private let thetaDeg: CGFloat = 32

    var body: some View {
        let r = CGFloat(AngleSceneCalculator.ballRadius)
        BTTableFigure(orientation: .landscape,
                      closeup: (center: CGPoint(x: 0.03, y: 0), halfHeight: r * 3.4)) { proj in
            let d = proj.ballDiameter
            let theta = thetaDeg * .pi / 180

            // 世界坐标：G 在原点左侧，瞄准线水平向右；T 在瞄准线上方旋 θ。
            let gW = CGPoint(x: -r * 0.9, y: 0)
            let tW = CGPoint(x: gW.x + 2 * r * cos(theta), y: -2 * r * sin(theta))
            // 垂足 F：T 在瞄准线（y = gW.y 水平线）上的投影。
            let fW = CGPoint(x: tW.x, y: gW.y)

            let g = proj.point(x: gW.x, z: gW.y)
            let t = proj.point(x: tW.x, z: tW.y)
            let f = proj.point(x: fW.x, z: fW.y)
            let aimEnd = proj.point(x: gW.x + r * 3.4, z: gW.y)
            let aimStart = proj.point(x: gW.x - r * 1.0, z: gW.y)

            ZStack {
                // 瞄准线（白实线，过 G 水平）。
                Path { p in p.move(to: aimStart); p.addLine(to: aimEnd) }
                    .stroke(FigureLine.aim, lineWidth: proj.lineMainWidth)

                // 斜边 G→T（进球线反向，绑球色虚线）：长 2R。
                Path { p in p.move(to: g); p.addLine(to: t) }
                    .stroke(FigureLine.pot(number: 1),
                            style: StrokeStyle(lineWidth: proj.lineMainWidth, dash: [6, 4]))

                // 垂线 T→F（金 = 量值 d）。
                Path { p in p.move(to: t); p.addLine(to: f) }
                    .stroke(Color.btTeachingGuide, lineWidth: 1.8)
                // 直角小方块。
                Path { p in
                    let s: CGFloat = 7
                    p.move(to: CGPoint(x: f.x - s, y: f.y))
                    p.addLine(to: CGPoint(x: f.x - s, y: f.y - s))
                    p.addLine(to: CGPoint(x: f.x, y: f.y - s))
                }
                .stroke(Color.white.opacity(0.6), lineWidth: 1)

                // θ 弧在 G（瞄准线与斜边之间）。
                Path { p in
                    p.addArc(center: g, radius: d * 0.85,
                             startAngle: .radians(0),
                             endAngle: .radians(atan2(t.y - g.y, t.x - g.x)),
                             clockwise: true)
                }
                .stroke(FigureLine.contact, lineWidth: proj.lineHintWidth)

                BTGhostCircle(diameter: d, showsAimPoint: false).position(g)
                BTFigureBall(number: 1, diameter: d).position(t)
                // G1 瞄准点 = 垂足 F（红点，在瞄准线上）。
                BTAimPointDot(diameter: max(4, d * 0.14)).position(f)

                BTFigureTag(text: language.text(.aimCenterG), color: FigureLine.contact)
                    .position(x: g.x - d * 0.3, y: g.y + d / 2 + 12)
                BTFigureTag(text: language.text(.aimCenterT))
                    .position(x: t.x + d * 0.4, y: t.y - d / 2 - 11)
                BTFigureTag(text: language.text(.aimCenterF), color: FigureLine.aimPoint)
                    .position(x: f.x + d * 0.2, y: f.y + d * 0.5 + 10)
                BTFigureTag(text: "θ", color: FigureLine.contact)
                    .position(x: g.x + d * 1.28, y: g.y - d * 0.42)

                Text("2R")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.9))
                    .position(x: (g.x + t.x) / 2 - 12, y: (g.y + t.y) / 2 - 10)
                Text("d = 2R·sin(θ)")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Color.btTeachingGuide)
                    .position(x: f.x + 14, y: (t.y + f.y) / 2)
            }
        }
    }
}

/// d = 2R·sin(θ) 的 30° 示例（真台特写）：目标球 + 假想球（错位一个半径），标注横移量 d。
/// 量值标注用金（§1.7：金管数值）。
private struct FormulaFigure: View {
    var body: some View {
        let r = CGFloat(AngleSceneCalculator.ballRadius)
        BTTableFigure(orientation: .landscape,
                      closeup: (center: .zero, halfHeight: r * 2.6)) { proj in
            let d = proj.ballDiameter
            // 世界坐标：目标球居中偏右，假想球沿 X 负向错位一个半径（d/R = 1 → 30°）。
            let target = proj.point(x: r * 0.55, z: 0)
            let ghost = proj.point(x: r * 0.55 - r, z: 0)
            let dimY = target.y - d / 2 - 14

            ZStack {
                // d 横移量标尺（金 = 量值）。
                Path { p in
                    p.move(to: CGPoint(x: ghost.x, y: dimY))
                    p.addLine(to: CGPoint(x: target.x, y: dimY))
                }
                .stroke(Color.btTeachingGuide, lineWidth: 1.6)

                Text("d / R = 1.0")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Color.btTeachingGuide)
                    .position(x: (ghost.x + target.x) / 2, y: dimY - 11)

                BTGhostCircle(diameter: d, showsAimPoint: false).position(ghost)
                BTFigureBall(number: 1, diameter: d).position(target)

                Text("sin(30°) = 0.5 → d = R")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.9))
                    .position(x: proj.size.width / 2, y: proj.size.height - 14)
            }
        }
    }
}

#Preview("Light") {
    NavigationStack { AimingPrincipleView() }
}

#Preview("Dark") {
    NavigationStack { AimingPrincipleView() }
        .preferredColorScheme(.dark)
}
