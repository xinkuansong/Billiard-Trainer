import SwiftUI

/// 球理详情页「风险报酬决策矩阵」（v30 W1 试点：战术决策模板样板；返工 r1 加抽象图示 + 风格收敛）。
///
/// - **取材**：`16.billiard_theory/theory/theorems/T08-risk-reward-matrix.md` §1–§5 +
///   vendored `Theory/contracts/theorem-tags.json` 的 T08 条目（`thresholds` / `common_errors` /
///   `tom_ross_quantification`）。逐段取舍见 `docs/research/20260807-v30理论转写模板.md` §五 T08 对照表。
/// - **配图策略（r1 改）**：⛔ 受 v30 红线 5 约束（AI 不生成球形坐标，战术示意局面必须
///   人工编排台录制），本页**不画任何具体球形局面**；改用两张**非球形抽象图示**，
///   走 `GeometryReader` + 设计 token 色（范式同现有学页打点盘 / 曲线图）：
///   ① `ThreeQuestionFlowFigure` 三问判定流程；② `RiskRewardZoneFigure` 风险 / 把握分区。
///   候选真实局面图已按要求登记为文字描述，交人工录制（见返工汇报「待人工录制」）。
/// - 2026-10-16 核查：撤下缺少实证的分级概率阈值，改为比较方案的条件。
///   依据与上游差异见 `docs/research/20261016-理文章重写与理论核查.md`。
struct TheoryT08View: View {
    @Environment(\.cueLanguage) private var language
    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xxl) {
                TheoryPageHeader(
                    pageID: .t08,
                    usesSimplifiedArticle: false,
                    headline: language.text(.theoryT08Lead),
                    detail: language.text(.theoryT08Detail),
                    caption: language.text(.theoryT08Caption)
                )

                whyItWorks
                threeQuestions
                thresholds
                costOfMissing
                whenToLoosen

                TheoryMistakeCard(mistakes: mistakes)

                footerLinks
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxxxl)
        }
        .theoryPageChrome(title: language.text(.theoryRisk))
        .accessibilityIdentifier("theoryPage_t08")
    }

    // MARK: - 为什么这三问管用（T08 §2 直觉）+ 分区图

    private var whyItWorks: some View {
        LearnDocSectionCard(title: language.text(.theoryT08Why)) {
            LearnDocText.body(language.text(.theoryT08Pocket))

            RiskRewardZoneFigure()
                .frame(height: 210)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityIdentifier("theoryT08.zoneFigure")

            LearnDocText.footnote(language.text(.theoryT08ZoneNote))

            LearnDocText.body(language.text(.theoryT08Checklist))
            LearnDocText.body(language.text(.theoryT08Goal))
        }
    }

    // MARK: - 三问清单（T08 §5 固定解）+ 流程图

    private var threeQuestions: some View {
        LearnDocSectionCard(title: language.text(.theoryT08Questions)) {
            TheoryNumberedList(steps: [
                .init(language.text(.theoryT08PotQ), detail: language.text(.theoryT08PotA)),
                .init(language.text(.theoryT08ShapeQ), detail: language.text(.theoryT08ShapeA)),
                .init(language.text(.theoryT08CostQ), detail: language.text(.theoryT08CostA)),
            ])

            ThreeQuestionFlowFigure()
                .frame(height: 260)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityIdentifier("theoryT08.flowFigure")

            LearnDocFormulaNest(title: language.text(.theoryT08Hooked)) {
                LearnDocText.footnote(language.text(.theoryT08HookedNote))
            }
            LearnDocText.body(language.text(.theoryT08Compare))
        }
    }

    // MARK: - 把握与代价的比较

    private var thresholds: some View {
        LearnDocSectionCard(title: language.text(.theoryT08Evidence)) {
            TheoryMatrixTable(
                columnTitles: [language.text(.theoryT08Watch), language.text(.theoryT08Measure), language.text(.theoryT08Use)],
                rows: [
                    .init(language.text(.theoryT08Pot), [language.text(.theoryT08Similar), language.text(.theoryT08Record), language.text(.theoryT08All)]),
                    .init(language.text(.theoryT08Position), [language.text(.theoryT08Leave), language.text(.theoryT08Area), language.text(.theoryT08Both)]),
                    .init(language.text(.theoryT08Cost), [language.text(.theoryT08Opponent), language.text(.theoryT08Replay), language.text(.theoryT08Ability)]),
                    .init(language.text(.theoryT08Other), [language.text(.theoryT08Alternatives), language.text(.theoryT08Outcomes), language.text(.theoryT08Value)]),
                ]
            ).routineTableWidth(308)
            LearnDocText.footnote(language.text(.theoryT08Threshold))
            LearnDocFormulaNest(title: language.text(.theoryT08End)) {
                LearnDocText.footnote(language.text(.theoryT08EndNote))
            }
        }
    }

    // MARK: - 打不进的代价有多大（T08 §4 Tom Ross 量化）

    private var costOfMissing: some View {
        LearnDocSectionCard(title: language.text(.theoryT08CostTitle)) {
            LearnDocText.body(language.text(.theoryT08CostBody))
            LearnDocFormulaNest(title: language.text(.theoryT08Eight)) {
                LearnDocText.footnote(language.text(.theoryT08EightNote))
            }
            LearnDocText.body(language.text(.theoryT08Resources))
        }
    }

    // MARK: - 什么时候可以松一点（T08 §4 球类调整 + 球数优势）

    private var whenToLoosen: some View {
        LearnDocSectionCard(title: language.text(.theoryT08Factors)) {
            LearnDocText.body(language.text(.theoryT08FactorsBody))
            LearnDocText.body(language.text(.theoryT08Games))
            LearnDocText.body(language.text(.theoryT08Numbers))
        }
    }

    // MARK: - 常见误区（contracts T08.common_errors 三条展开）

    private var mistakes: [TheoryMistakeCard.Mistake] { [
        .init(
            wrong: language.text(.theoryT08WrongFinal),
            right: language.text(.theoryT08RightFinal)
        ),
        .init(
            wrong: language.text(.theoryT08WrongPerfect),
            right: language.text(.theoryT08RightPerfect)
        ),
        .init(
            wrong: language.text(.theoryT08WrongSafe),
            right: language.text(.theoryT08RightSafe)
        ),
    ] }

    // MARK: - 页尾互链（组件规范 §六：「相关页面」.btTitle + PracticeCTA ≤2 + 文字链）

    private var footerLinks: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.theoryRelatedPages))
                .font(.btTitle)
                .foregroundStyle(.btText)


            LearnDocTextLink(
                title: language.text(.theorySafety),
                subtitle: language.text(.theoryLinkSafetyFactors),
                route: .theoryPage(.t10)
            )
            LearnDocTextLink(
                title: language.text(.theoryKeyBall),
                subtitle: language.text(.theoryLinkWorthRisk),
                route: .theoryPage(.t06)
            )
            LearnDocText.footnote(language.text(.theoryT08PracticeNote))
        }
    }
}

// MARK: - 抽象图示 ①：三问判定流程

/// 三问判定流程图（非球形抽象图示，红线 5 合规）。
///
/// 只画「依次考虑三问，并与其他方案比较」的决策顺序，
/// ⛔ 不引入任何球位、坐标、概率数字。布局按 `GeometryReader` 比例算，色只取设计 token。
private struct ThreeQuestionFlowFigure: View {
    @Environment(\.cueLanguage) private var language
    private var questions: [String] { [language.text(.theoryT08Q1), language.text(.theoryT08Q2), language.text(.theoryT08Q3)] }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let nodeW = w * 0.44
            let nodeH = h * 0.16
            let nodeX = w * 0.30
            let ys = [h * 0.12, h * 0.38, h * 0.64]
            let busX = w * 0.62
            let safetyX = w * 0.82
            let safetyWidth = w * 0.31
            let safetyY = h * 0.38
            let outcomeY = h * 0.90

            ZStack {
                RoundedRectangle(cornerRadius: BTRadius.md)
                    .fill(Color.btBGTertiary.opacity(0.45))
                    .overlay(
                        RoundedRectangle(cornerRadius: BTRadius.md)
                            .stroke(Color.btSeparator, lineWidth: 1)
                    )

                // 竖向「过」链：问 1 → 问 2 → 问 3 → 开打。
                ForEach(0..<3, id: \.self) { i in
                    let from = CGPoint(x: nodeX, y: ys[i] + nodeH / 2)
                    let to = CGPoint(x: nodeX, y: (i < 2 ? ys[i + 1] : outcomeY) - nodeH / 2)
                    FlowArrow(from: from, to: to, color: .btPrimary)
                    Text(language.text(.theoryT08Next))
                        .font(.btCaption2)
                        .foregroundStyle(.btPrimary)
                        .position(x: nodeX - 14, y: (from.y + to.y) / 2)
                }

                // 横向「不过」链：三问各自右出 → 汇流 → 安全球。
                ForEach(0..<3, id: \.self) { i in
                    let from = CGPoint(x: nodeX + nodeW / 2, y: ys[i])
                    FlowArrow(from: from, to: CGPoint(x: busX, y: ys[i]),
                              color: .btWarning, showsHead: false)
                    Text(language.text(.theoryT08Review))
                        .font(.btCaption2)
                        .foregroundStyle(.btWarning)
                        .position(x: (from.x + busX) / 2, y: ys[i] - 11)
                }
                Path { p in
                    p.move(to: CGPoint(x: busX, y: ys[0]))
                    p.addLine(to: CGPoint(x: busX, y: ys[2]))
                }
                .stroke(Color.btWarning, lineWidth: 1.5)
                FlowArrow(from: CGPoint(x: busX, y: safetyY),
                          to: CGPoint(x: safetyX - safetyWidth / 2 - 1, y: safetyY),
                          color: .btWarning)

                ForEach(Array(questions.enumerated()), id: \.offset) { i, text in
                    FlowNode(text: text, tint: .btPrimary)
                        .frame(width: nodeW, height: nodeH)
                        .position(x: nodeX, y: ys[i])
                }

                FlowNode(text: language.text(.theoryT08Attack), tint: .btPrimary, emphasized: true)
                    .frame(width: nodeW * 0.62, height: nodeH)
                    .position(x: nodeX, y: outcomeY)

                FlowNode(text: language.text(.theoryT08CompareNode), tint: .btWarning, emphasized: true)
                    .frame(width: safetyWidth, height: h * 0.24)
                    .position(x: safetyX, y: safetyY)

                // 硬性项：无条件直连安全球（虚线，不进三问顺序）。
                Path { p in
                    p.move(to: CGPoint(x: safetyX, y: safetyY + h * 0.14))
                    p.addLine(to: CGPoint(x: safetyX, y: h * 0.74))
                }
                .stroke(Color.btWarning.opacity(0.7),
                        style: StrokeStyle(lineWidth: 1.2, dash: [4, 3]))
                Text(language.text(.theoryT08Blocked))
                    .font(.btCaption2)
                    .foregroundStyle(.btTextSecondary)
                    .multilineTextAlignment(.center)
                    .frame(width: w * 0.34)
                    .position(x: safetyX, y: h * 0.82)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(language.text(.theoryT08FlowAX))
    }
}

/// 流程图节点（token 色，无球形）。
private struct FlowNode: View {
    let text: String
    let tint: Color
    var emphasized: Bool = false

    var body: some View {
        Text(text)
            .font(.btCaption)
            .foregroundStyle(emphasized ? tint : Color.btText)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: BTRadius.sm)
                    .fill(emphasized ? tint.opacity(0.14) : Color.btBGSecondary)
            )
            .overlay(
                RoundedRectangle(cornerRadius: BTRadius.sm)
                    .stroke(emphasized ? tint.opacity(0.7) : Color.btSeparator, lineWidth: 1)
            )
    }
}

/// 流程箭头（直线 + 可选箭头头）。
private struct FlowArrow: View {
    let from: CGPoint
    let to: CGPoint
    let color: Color
    var showsHead: Bool = true

    var body: some View {
        let dx = to.x - from.x
        let dy = to.y - from.y
        let len = max(sqrt(dx * dx + dy * dy), 0.001)
        let ux = dx / len, uy = dy / len
        let head: CGFloat = 6
        return ZStack {
            Path { p in p.move(to: from); p.addLine(to: to) }
                .stroke(color, lineWidth: 1.5)
            if showsHead {
                Path { p in
                    p.move(to: to)
                    p.addLine(to: CGPoint(x: to.x - ux * head - uy * head * 0.6,
                                          y: to.y - uy * head + ux * head * 0.6))
                    p.addLine(to: CGPoint(x: to.x - ux * head + uy * head * 0.6,
                                          y: to.y - uy * head - ux * head * 0.6))
                    p.closeSubpath()
                }
                .fill(color)
            }
        }
    }
}

// MARK: - 抽象图示 ②：风险 / 把握分区

/// 风险（打不进的代价）× 把握（进球 + 走位）分区示意（非球形抽象图示，红线 5 合规）。
///
/// 只表达正文原有断言：把握够高 **且** 代价够小 → 开打；其余 → 安全球；
/// 分界线位置 = 及格线，因人而异。⛔ 两轴不标数字（正文没有给连续标度）。
private struct RiskRewardZoneFigure: View {
    @Environment(\.cueLanguage) private var language
    var body: some View {
        GeometryReader { geo in
            let padL = max(language == .english ? 72 : 42, geo.size.width * 0.13)
            let padB = geo.size.height * 0.16
            let padT = geo.size.height * 0.08
            let padR = geo.size.width * 0.05
            let plot = CGRect(x: padL, y: padT,
                              width: geo.size.width - padL - padR,
                              height: geo.size.height - padT - padB)
            let midX = plot.minX + plot.width * 0.45
            let midY = plot.minY + plot.height * 0.45

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: BTRadius.md)
                    .fill(Color.btBGTertiary.opacity(0.45))

                // 该防守区（整块底）+ 该打区（左上角块）。
                Rectangle()
                    .fill(Color.btWarning.opacity(0.10))
                    .frame(width: plot.width, height: plot.height)
                    .offset(x: plot.minX, y: plot.minY)
                Rectangle()
                    .fill(Color.btPrimary.opacity(0.18))
                    .frame(width: midX - plot.minX, height: midY - plot.minY)
                    .offset(x: plot.minX, y: plot.minY)

                // 及格线（两条分界虚线）。
                Path { p in
                    p.move(to: CGPoint(x: midX, y: plot.minY))
                    p.addLine(to: CGPoint(x: midX, y: plot.maxY))
                    p.move(to: CGPoint(x: plot.minX, y: midY))
                    p.addLine(to: CGPoint(x: plot.maxX, y: midY))
                }
                .stroke(Color.btTextTertiary.opacity(0.7),
                        style: StrokeStyle(lineWidth: 1, dash: [4, 3]))

                // 坐标轴。
                Path { p in
                    p.move(to: CGPoint(x: plot.minX, y: plot.minY))
                    p.addLine(to: CGPoint(x: plot.minX, y: plot.maxY))
                    p.addLine(to: CGPoint(x: plot.maxX, y: plot.maxY))
                }
                .stroke(Color.btSeparator, lineWidth: 1.5)

                Text(language.text(.theoryT08Good))
                    .font(.btCaption.weight(.semibold))
                    .foregroundStyle(.btPrimary)
                    .position(x: (plot.minX + midX) / 2, y: (plot.minY + midY) / 2)

                Text(language.text(.theoryT08More))
                    .font(.btCaption.weight(.semibold))
                    .foregroundStyle(.btWarning)
                    .position(x: (midX + plot.maxX) / 2, y: (midY + plot.maxY) / 2)

                Text(language.text(.theoryT08High))
                    .font(.btCaption2)
                    .foregroundStyle(.btTextSecondary)
                    .multilineTextAlignment(.trailing)
                    .position(x: plot.minX - padL * 0.52, y: plot.minY + plot.height * 0.14)
                Text(language.text(.theoryT08Low))
                    .font(.btCaption2)
                    .foregroundStyle(.btTextSecondary)
                    .position(x: plot.minX - padL * 0.52, y: plot.maxY - plot.height * 0.06)
                Text(language.text(.theoryT08Axis))
                    .font(.btCaption2)
                    .foregroundStyle(.btTextSecondary)
                    .position(x: plot.midX, y: plot.maxY + padB * 0.5)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(language.text(.theoryT08ZoneAX))
    }
}

#if DEBUG
#Preview("Light") {
    NavigationStack {
        TheoryT08View()
    }
}

#Preview("Dark") {
    NavigationStack {
        TheoryT08View()
    }
    .preferredColorScheme(.dark)
}
#endif
