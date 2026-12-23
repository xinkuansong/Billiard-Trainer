import SwiftUI

// MARK: - 时间预算（可测数据）

/// 5 步流程的练习用时示例（秒），不是水平分级或比赛时限。
///
/// 数值**逐字**取仓内 vendored `CuePhys/Resources/Theory/contracts/run-out-flow.json`
/// 的 `states[].duration_target_s` 与 `time_budget_seconds`（转写模板 §2.4 数值纪律：
/// 不四舍五入、不换算）。运行时**不读 JSON**（D-v30-1 裁定硬编码），
/// 但 `TheoryFlowContentTests` 会拿这份硬编码值与 vendored JSON 逐项比对，防止漂移。
enum TheoryFlowTimeBudget {
    struct Step: Identifiable {
        var id: String { stateId }
        /// vendored JSON 里的状态 id，仅作测试比对锚点（⛔ 不上屏）。
        let stateId: String
        /// 上屏用的中文步骤名。
        let name: String
        let novice: Int
        let intermediate: Int
        let expert: Int
    }

    static let steps: [Step] = [
        .init(stateId: "step_1_survey", name: "全桌扫描", novice: 15, intermediate: 10, expert: 5),
        .init(stateId: "step_2_plan", name: "反向规划", novice: 30, intermediate: 15, expert: 10),
        .init(stateId: "step_3_check", name: "风险评估", novice: 10, intermediate: 5, expert: 3),
        .init(stateId: "step_4_execute", name: "执行", novice: 20, intermediate: 10, expert: 8),
        .init(stateId: "step_5_reflect", name: "复盘", novice: 5, intermediate: 3, expert: 2),
    ]

    static var noviceTotal: Int { steps.reduce(0) { $0 + $1.novice } }
    static var intermediateTotal: Int { steps.reduce(0) { $0 + $1.intermediate } }
    static var expertTotal: Int { steps.reduce(0) { $0 + $1.expert } }
}

// MARK: - 页面

/// 球理详情页「清台 5 步决策流程」（v30 W4：流程与速查批）。
///
/// - **结构来源**：仓内 vendored `Theory/contracts/run-out-flow.json`（5 个状态的目的 /
///   任务 / 产出 / 时间预算 / 违规模式）。⚠️ D-v30-1 裁定**运行时不读 JSON**——这里是
///   硬编码步骤卡，JSON 只作转写来源与数值比对基准（见 `TheoryFlowContentTests`）。
/// - **正文来源**：`16.billiard_theory/theory/execution-guide.md`。
///   逐段取舍见 `docs/research/20260807-v30理论转写模板.md` §5.12。
/// - **配图判类**：B 战术决策类（判据：讲「什么条件下按什么顺序做」，与具体球位无关）
///   → 非球形抽象图示 `FiveStepFlowFigure`（五步主链 + 不通过的防守支路）+
///   `TimeBudgetFigure`（三档总时长分段条）。⛔ 不画球形局面（红线 5）。
/// - **语域**：JSON 的字段名与模块编号只作转写来源，⛔ 一律不上屏（红线 3 / 红线 4）。
struct TheoryFlowView: View {
    @Environment(\.cueLanguage) private var language
    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xxl) {
                TheoryPageHeader(
                    pageID: .flow,
                    usesSimplifiedArticle: false,
                    headline: language.text(.flowLead),
                    detail: language.text(.flowIntro),
                    caption: language.text(.flowScope)
                )

                whyOrder
                step1
                step2
                step3
                step4
                step5
                timeBudget
                entryAndExit
                violations

                TheoryMistakeCard(mistakes: mistakes)

                footerLinks
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxxxl)
        }
        .theoryPageChrome(title: language.text(.theoryFlow))
        .accessibilityIdentifier("theoryPage_flow")
    }

    // MARK: - 为什么要按顺序（execution-guide 总览 + 违规放大）

    private var whyOrder: some View {
        LearnDocSectionCard(title: language.text(.flowBefore)) {
            LearnDocText.body(language.text(.flowBeforeBody))

            FiveStepFlowFigure()
                .frame(height: 300)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityElement(children: .ignore)
                .accessibilityIdentifier("theoryFlow.stepsFigure")
                .accessibilityLabel(language.text(.flowDiagramAX))

            LearnDocText.footnote(language.text(.flowBranch))

            LearnDocText.body(language.text(.flowLoop))
        }
    }

    // MARK: - 第 1 步

    private var step1: some View {
        LearnDocSectionCard(title: language.text(.flowSurveyTitle)) {
            LearnDocText.body(language.text(.flowSurveyBody))

            TheoryNumberedList(steps: [
                .init(language.text(.flowView), detail: language.text(.flowViewDetail)),
                .init(language.text(.flowCount), detail: language.text(.flowCountDetail)),
                .init(language.text(.flowMarkClusters), detail: language.text(.flowMarkDetail)),
                .init(language.text(.flowDifficult), detail: language.text(.flowDifficultDetail)),
                .init(language.text(.flowHangers), detail: language.text(.flowHangerDetail)),
            ])

            LearnDocFormulaNest(title: language.text(.flowTakeaway)) {
                LearnDocText.footnote(language.text(.flowSurveyResult))
            }
        }
    }

    // MARK: - 第 2 步

    private var step2: some View {
        LearnDocSectionCard(title: language.text(.flowPlanTitle)) {
            LearnDocText.body(language.text(.flowPlanBody))

            TheoryNumberedList(steps: [
                .init(language.text(.flowHorizon), detail: language.text(.flowHorizonDetail)),
                .init(language.text(.flowOrder), detail: language.text(.flowOrderDetail)),
                .init(language.text(.flowTarget), detail: language.text(.flowTargetDetail)),
            ])

            LearnDocFormulaNest(title: language.text(.flowTakeaway)) {
                LearnDocText.footnote(language.text(.flowPlanResult))
            }

            LearnDocText.body(language.text(.flowIncomplete))

            LearnDocText.body(language.text(.flowInsurance))
        }
    }

    // MARK: - 第 3 步

    private var step3: some View {
        LearnDocSectionCard(title: language.text(.flowAssessTitle)) {
            LearnDocText.body(language.text(.flowAssessBody))

            TheoryNumberedList(steps: [
                .init(language.text(.theoryT08PotQ)),
                .init(language.text(.theoryT08ShapeQ)),
                .init(language.text(.flowCost)),
            ])

            // run-out-flow 3.2 checks for a hook separately from the three T08 questions.
            LearnDocFormulaNest(title: language.text(.flowBlocked)) {
                LearnDocText.body(language.text(.flowBlockedNote))
            }

            let riskTable = TheoryMatrixTable(
                columnTitles: [language.text(.flowPriority), language.text(.flowCompare), language.text(.flowAvoid)],
                rows: [
                    .init(language.text(.flowMiddle), [language.text(.flowNext), language.text(.flowProblem), language.text(.flowEasy)]),
                    .init(language.text(.flowFinish), [language.text(.flowProtect), language.text(.flowMissLeave), language.text(.flowOdds)]),
                    .init(language.text(.flowGap), [language.text(.flowAvailable), language.text(.flowSafetyOptions), language.text(.flowRatio)]),
                    .init(language.text(.flowPressure), [language.text(.flowKnown), language.text(.flowControl), language.text(.flowConfidence)]),
                ],
                labelWidth: 84
            )
            if language == .english {
                ViewThatFits(in: .horizontal) {
                    riskTable.frame(minWidth: 432, idealWidth: 432)
                    compactRiskTable(riskTable)
                }
            } else {
                riskTable.routineTableWidth(432)
            }
            LearnDocText.footnote(language.text(.flowThreshold))

            LearnDocFormulaNest(title: language.text(.flowTakeaway)) {
                LearnDocText.footnote(language.text(.flowAssessResult))
            }
        }
    }

    // Keep the situation visible while a single horizontal swipe moves all three data columns.
    private func compactRiskTable(_ table: TheoryMatrixTable) -> some View {
        ScrollView(.horizontal) {
            VStack(spacing: 0) {
                riskRow(nil, cells: table.columnTitles, shade: .btBGTertiary)
                ForEach(Array(table.rows.enumerated()), id: \.offset) { index, row in
                    riskRow(row.label, cells: row.cells,
                            shade: index.isMultiple(of: 2) ? .clear : Color.btBGTertiary.opacity(0.5))
                }
            }
            .foregroundStyle(.btText)
        }
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
    }

    private func riskRow(_ label: String?, cells: [String], shade: Color) -> some View {
        let labelWidth: CGFloat = 56
        let inset = Spacing.sm
        let situation = Text(label ?? "")
            .font(.btCaption.weight(.semibold))
            .fixedSize(horizontal: false, vertical: true)
            .frame(width: labelWidth, alignment: .leading)
        return HStack(alignment: .top, spacing: inset) {
            situation.hidden() // Reserve the actual label height even when it wraps.
            ForEach(cells, id: \.self) { cell in
                Text(cell)
                    .font(label == nil ? .btCaption2 : .btSubheadline)
                    .fixedSize(horizontal: false, vertical: true)
                    .containerRelativeFrame(.horizontal, alignment: .leading) { width, _ in
                        // Two complete data columns, two gaps and both outer insets.
                        max(0, (width - labelWidth - 4 * inset) / 2)
                    }
            }
        }
        .padding(inset)
        .background(shade)
        .overlay {
            GeometryReader { row in
                situation.padding(inset)
                    .frame(height: row.size.height, alignment: .topLeading)
                    .background(shade)
                    .background(.btBGSecondary)
                    .offset(x: max(0, -row.frame(in: .scrollView(axis: .horizontal)).minX))
            }
        }
    }

    // MARK: - 第 4 步

    private var step4: some View {
        LearnDocSectionCard(title: language.text(.flowPlayTitle)) {
            LearnDocText.body(language.text(.flowPlayBody))

            TheoryNumberedList(steps: [
                .init(language.text(.flowCheckLine), detail: language.text(.flowCheckLineBody)),
                .init(language.text(.flowSetSpeed), detail: language.text(.flowSetSpeedBody)),
                .init(language.text(.flowChooseSpin), detail: language.text(.flowChooseSpinBody)),
            ])
            LearnDocText.footnote(language.text(.flowOrderNote))

            LearnDocText.body(language.text(.flowGoals))

            LearnDocFormulaNest(title: language.text(.flowRoutine)) {
                LearnDocText.footnote(language.text(.flowRoutineDetail))
            }

            LearnDocFormulaNest(title: language.text(.flowTakeaway)) {
                LearnDocText.footnote(language.text(.flowPlayResult))
            }
        }
    }

    // MARK: - 第 5 步

    private var step5: some View {
        LearnDocSectionCard(title: language.text(.flowReviewTitle)) {
            LearnDocText.body(language.text(.flowReviewBody))

            TheoryMatrixTable(
                columnTitles: [language.text(.flowAction)],
                rows: [
                    .init(language.text(.flowUsable), [language.text(.flowContinue)]),
                    .init(language.text(.flowAngleChanged), [language.text(.flowAdjust)]),
                    .init(language.text(.flowRouteChanged), [language.text(.flowRestart)]),
                ],
                labelWidth: 96
            )

            LearnDocText.body(language.text(.flowChange))

            LearnDocText.body(language.text(.flowDiagnose))

            LearnDocFormulaNest(title: language.text(.flowTakeaway)) {
                LearnDocText.footnote(language.text(.flowReviewResult))
            }
        }
    }

    // MARK: - 时间预算

    private var timeBudget: some View {
        LearnDocSectionCard(title: language.text(.flowTime)) {
            TimeBudgetFigure()
                .frame(height: 210)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityElement(children: .ignore)
                .accessibilityIdentifier("theoryFlow.timeFigure")
                .accessibilityLabel(language.text(.flowTimeAX))

            TheoryMatrixTable(
                columnTitles: [language.text(.flowExampleA), language.text(.flowExampleB), language.text(.flowExampleC)],
                rows: TheoryFlowTimeBudget.steps.map { step in
                    TheoryMatrixTable.Row(
                        step.displayName(in: language),
                        [language.countText(.flowSeconds, step.novice), language.countText(.flowSeconds, step.intermediate), language.countText(.flowSeconds, step.expert)]
                    )
                } + [
                    TheoryMatrixTable.Row(language.text(.flowTotal), [
                        language.countText(.flowSeconds, TheoryFlowTimeBudget.noviceTotal),
                        language.countText(.flowSeconds, TheoryFlowTimeBudget.intermediateTotal),
                        language.countText(.flowSeconds, TheoryFlowTimeBudget.expertTotal),
                    ]),
                ]
            ).routineTableWidth(302)

            LearnDocText.body(language.text(.flowTimeNote))
        }
    }

    // MARK: - 入口与出口

    private var entryAndExit: some View {
        LearnDocSectionCard(title: language.text(.flowWhen)) {
            LearnDocText.body(language.text(.flowBallInHand))
            LearnDocText.body(language.text(.flowReturn))
        }
    }

    // MARK: - 违规模式

    private var violations: some View {
        LearnDocSectionCard(title: language.text(.flowSkipped)) {
            TheoryMatrixTable(
                columnTitles: [language.text(.flowEffect)],
                rows: [
                    .init(language.text(.flowSkipScan), [language.text(.flowSkipScanNote)]),
                    .init(language.text(.flowSkipPlan), [language.text(.flowSkipPlanNote)]),
                    .init(language.text(.flowSkipRisk), [language.text(.flowSkipRiskNote)]),
                    .init(language.text(.flowSkipShot), [language.text(.flowSkipShotNote)]),
                    .init(language.text(.flowSkipReview), [language.text(.flowSkipReviewNote)]),
                ],
                labelWidth: 96
            )
            LearnDocText.footnote(language.text(.flowSkippedNote))
        }
    }

    // MARK: - 常见误区（取材 run-out-flow.json 的违规模式）

    private var mistakes: [TheoryMistakeCard.Mistake] { [
        .init(
            wrong: language.text(.flowRush),
            right: language.text(.flowRushFix)
        ),
        .init(
            wrong: language.text(.flowLate),
            right: language.text(.flowLateFix)
        ),
        .init(
            wrong: language.text(.flowAttack),
            right: language.text(.flowAttackFix)
        ),
        .init(
            wrong: language.text(.flowStick),
            right: language.text(.flowStickFix)
        ),
    ] }

    // MARK: - 页尾互链

    private var footerLinks: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.theoryRelatedPages))
                .font(.btTitle)
                .foregroundStyle(.btText)

            PracticeCTA(
                title: language.text(.theoryLinkOnePage),
                destination: language.text(.theoryLinkReviewTime)
                    .replacingOccurrences(of: "{page}", with: language.text(.theoryReference)),
                route: .theoryPage(.quickRef)
            )
            PracticeCTA(
                title: language.text(.theoryLinkAssess),
                destination: language.text(.theoryLinkRiskDetail)
                    .replacingOccurrences(of: "{page}", with: language.text(.theoryRisk)),
                route: .theoryPage(.t08)
            )

            LearnDocTextLink(
                title: language.text(.theoryBackward),
                subtitle: language.text(.theoryLinkOrder),
                route: .theoryPage(.t05)
            )
            LearnDocTextLink(
                title: language.text(.theoryKeyBall),
                subtitle: language.text(.theoryLinkProtect),
                route: .theoryPage(.t06)
            )
            LearnDocTextLink(
                title: language.text(.theoryClusters),
                subtitle: language.text(.theoryLinkTiming),
                route: .theoryPage(.t07)
            )
            LearnDocTextLink(
                title: language.text(.theorySafety),
                subtitle: language.text(.theoryLinkSafetyOption),
                route: .theoryPage(.t10)
            )
            LearnDocTextLink(
                title: language.text(.theoryTangent),
                subtitle: language.text(.theoryLinkSpinGeometry),
                route: .theoryPage(.t03)
            )
            LearnDocTextLink(
                title: language.text(.theorySpeeds),
                subtitle: language.text(.theoryLinkEliminate),
                route: .theoryPage(.t04)
            )
            LearnDocTextLink(
                title: language.text(.theorySidespin),
                subtitle: language.text(.theoryLinkCompensate),
                route: .theoryPage(.t09)
            )

            LearnDocText.footnote(language.text(.theoryFlowPracticeNote))
        }
    }
}

// MARK: - 抽象图示 ①：五步主链 + 防守支路

/// 五步主链（竖排）+ 第 3 步不通过时的防守支路（非球形，红线 5 合规）。
///
/// 只画正文已有的断言：五步顺序、第 3 步二分、防守回到执行。⛔ 不标任何连续标度。
private struct FiveStepFlowFigure: View {
    @Environment(\.cueLanguage) private var language
    private var steps: [(String, String)] { [
        (language.text(.flowFigScan), language.text(.flowFigLook)),
        (language.text(.flowFigPlan), language.text(.flowFigThink)),
        (language.text(.flowFigRisk), language.text(.flowFigChoose)),
        (language.text(.flowFigPlay), language.text(.flowFigStroke)),
        (language.text(.flowFigReview), language.text(.flowFigLearn)),
    ] }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let cardW = w * 0.52
            let cardH = h * 0.13
            let mainX = w * 0.34
            let ys = (0..<5).map { h * (0.11 + 0.175 * CGFloat($0)) }
            let branchX = w * 0.88

            ZStack {
                RoundedRectangle(cornerRadius: BTRadius.md)
                    .fill(Color.btBGTertiary.opacity(0.45))
                    .overlay(
                        RoundedRectangle(cornerRadius: BTRadius.md)
                            .stroke(Color.btSeparator, lineWidth: 1)
                    )

                // 主链箭头。
                ForEach(0..<4, id: \.self) { i in
                    arrow(
                        from: CGPoint(x: mainX, y: ys[i] + cardH * 0.5),
                        to: CGPoint(x: mainX, y: ys[i + 1] - cardH * 0.5),
                        color: .btPrimary
                    )
                }

                // 第 3 步不通过 → 防守支路 → 回到执行。
                Path { p in
                    p.move(to: CGPoint(x: mainX + cardW * 0.5, y: ys[2]))
                    p.addLine(to: CGPoint(x: branchX, y: ys[2]))
                    p.addLine(to: CGPoint(x: branchX, y: ys[3]))
                    p.addLine(to: CGPoint(x: mainX + cardW * 0.5, y: ys[3]))
                }
                .stroke(Color.btWarning,
                        style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))

                Text("\(language.text(.flowSafe))\n\(language.text(.flowCommit))")
                    .font(.btMicro)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.btWarning)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .frame(width: w * 0.25)
                    .position(x: (mainX + cardW * 0.5 + branchX) / 2, y: (ys[2] + ys[3]) / 2)

                ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 4) {
                            Text(step.0)
                                .font(.btCaption.weight(.semibold))
                                .foregroundStyle(.btPrimary)
                            Spacer(minLength: 4)
                            Text(step.1)
                                .font(.btCaption2)
                                .foregroundStyle(.btTextSecondary)
                        }
                        .fixedSize(horizontal: true, vertical: false)
                        VStack(spacing: 1) {
                            Text(step.0).font(.btCaption.weight(.semibold)).foregroundStyle(.btPrimary)
                            Text(step.1).font(.btCaption2).foregroundStyle(.btTextSecondary)
                        }
                    }
                    .padding(.horizontal, Spacing.sm)
                    .frame(width: cardW, height: cardH)
                    .background(
                        RoundedRectangle(cornerRadius: BTRadius.sm)
                            .fill(Color.btBGSecondary)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: BTRadius.sm)
                            .stroke(Color.btSeparator, lineWidth: 1)
                    )
                    .position(x: mainX, y: ys[i])
                }

                Text(language.text(.flowFigFooter))
                    .font(.btCaption2)
                    .foregroundStyle(.btTextSecondary)
                    .position(x: w * 0.5, y: h * 0.955)
            }
        }
    }

    private func arrow(from: CGPoint, to: CGPoint, color: Color) -> some View {
        ZStack {
            Path { p in
                p.move(to: from)
                p.addLine(to: to)
            }
            .stroke(color, lineWidth: 1.5)
            Path { p in
                p.move(to: to)
                p.addLine(to: CGPoint(x: to.x - 4, y: to.y - 6))
                p.addLine(to: CGPoint(x: to.x + 4, y: to.y - 6))
                p.closeSubpath()
            }
            .fill(color)
        }
    }
}

// MARK: - 抽象图示 ②：三档时间预算分段条

/// 三组练习用时示例，按五步分段（非球形，红线 5 合规）。
///
/// 分段比例直接由 `TheoryFlowTimeBudget` 的秒数算出——⛔ 不引入正文没有的标度。
private struct TimeBudgetFigure: View {
    @Environment(\.cueLanguage) private var language
    private struct Lane {
        let title: String
        let seconds: [Int]
        var total: Int { seconds.reduce(0, +) }
    }

    private var lanes: [Lane] {
        [
            .init(title: language.text(.flowExampleA), seconds: TheoryFlowTimeBudget.steps.map(\.novice)),
            .init(title: language.text(.flowExampleB), seconds: TheoryFlowTimeBudget.steps.map(\.intermediate)),
            .init(title: language.text(.flowExampleC), seconds: TheoryFlowTimeBudget.steps.map(\.expert)),
        ]
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let maxTotal = CGFloat(lanes.map(\.total).max() ?? 1)
            let labelW = w * 0.16
            let barMaxW = w * 0.66
            let barH = h * 0.13
            let ys = [h * 0.32, h * 0.52, h * 0.72]

            ZStack {
                RoundedRectangle(cornerRadius: BTRadius.md)
                    .fill(Color.btBGTertiary.opacity(0.45))
                    .overlay(
                        RoundedRectangle(cornerRadius: BTRadius.md)
                            .stroke(Color.btSeparator, lineWidth: 1)
                    )

                Text(language.text(.flowFigTime))
                    .font(.btCaption2.weight(.semibold))
                    .foregroundStyle(.btPrimary)
                    .position(x: w * 0.5, y: h * 0.12)

                ForEach(Array(lanes.enumerated()), id: \.offset) { laneIndex, lane in
                    Text(lane.title)
                        .lineLimit(1).minimumScaleFactor(0.75)
                        .font(.btCaption)
                        .foregroundStyle(.btTextSecondary)
                        .frame(width: labelW, alignment: .leading)
                        .position(x: w * 0.04 + labelW / 2, y: ys[laneIndex])

                    let laneW = barMaxW * CGFloat(lane.total) / maxTotal
                    HStack(spacing: 1.5) {
                        ForEach(Array(lane.seconds.enumerated()), id: \.offset) { i, seconds in
                            Rectangle()
                                .fill(Color.btPrimary.opacity(i.isMultiple(of: 2) ? 0.75 : 0.40))
                                .frame(width: max(1, laneW * CGFloat(seconds) / CGFloat(lane.total)))
                        }
                    }
                    .frame(width: laneW, height: barH, alignment: .leading)
                    .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
                    .position(x: w * 0.04 + labelW + laneW / 2, y: ys[laneIndex])

                    Text(language.countText(.flowSeconds, lane.total))
                        .lineLimit(1).minimumScaleFactor(0.75)
                        .frame(width: w * 0.13)
                        .font(.btCaption2)
                        .monospacedDigit()
                        .foregroundStyle(.btText)
                        .position(x: w * 0.04 + labelW + laneW + w * 0.07, y: ys[laneIndex])
                }

                Text(language.text(.flowFigPace))
                    .font(.btCaption2)
                    .foregroundStyle(.btTextSecondary)
                    .position(x: w * 0.5, y: h * 0.90)
            }
        }
    }
}

#if DEBUG
#Preview("Light") {
    NavigationStack { TheoryFlowView() }
}

#Preview("Dark") {
    NavigationStack { TheoryFlowView() }
        .preferredColorScheme(.dark)
}
#endif

extension TheoryFlowTimeBudget.Step {
    func displayName(in language: CueLanguage) -> String {
        switch stateId {
        case "step_1_survey": language.text(.flowSurvey)
        case "step_2_plan": language.text(.theoryBackward)
        case "step_3_check": language.text(.flowAssess)
        case "step_4_execute": language.text(.flowPlay)
        case "step_5_reflect": language.text(.flowReview)
        default: name
        }
    }
}
