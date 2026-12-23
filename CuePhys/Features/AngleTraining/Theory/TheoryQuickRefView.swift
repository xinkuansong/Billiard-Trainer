import SwiftUI

/// 速查手册里的一条「速记 → 详情页」条目。
///
/// 标题不在这里写死：一律从 `TheoryCatalog` 取页名，保证「索引页条目标题 =
/// 导航标题 = 互链文案」三处逐字一致（组件规范 §一）。
struct TheoryQuickRefRow: Identifiable {
    var id: TheoryPageID { page }
    let page: TheoryPageID
    /// 速查用的一句话，取材 16 `quick-reference.md` 的对应行。
    let line: String

    func summary(in language: CueLanguage) -> String {
        guard language != .simplified else { return line }
        switch page {
        case .flow: return language.text(.theoryQuickFlow)
        case .t01: return language.text(.theoryQuickT01)
        case .t02: return language.text(.theoryQuickT02)
        case .t03: return language.text(.theoryQuickT03)
        case .t04: return language.text(.theoryQuickT04)
        case .t09: return language.text(.theoryQuickT09)
        case .t05: return language.text(.theoryQuickT05)
        case .t06: return language.text(.theoryQuickT06)
        case .t07: return language.text(.theoryQuickT07)
        case .t08: return language.text(.theoryQuickT08)
        case .t10: return language.text(.theoryQuickT10)
        case .quickRef: return line
        }
    }
}

/// 球理详情页「清台速查手册」（v30 W4：流程与速查批）。
///
/// - **取材**：`16.billiard_theory/theory/quick-reference.md`（本就面向业余读者，
///   接近原样转写）+ 仓内 vendored `Theory/contracts/*.json` 的对应条目。
///   逐段取舍见 `docs/research/20260807-v30理论转写模板.md` §5.13。
/// - **深链**：按主题分节，每条速记都链回对应球理详情页
///   （`AngleRoute.theoryPage`）。链接目标与页名由 `TheoryFlowContentTests` 守。
/// - **配图判类**：B 战术决策类 → 非球形抽象图示 `QuickRefRouteFigure`
///   （五步流程各自会用到哪几条球理的导航图）。⛔ 不画球形局面（红线 5）。
/// - **语域**：⛔ 原文的 定理 / 模块编号、英文术语、人名与来源一律不上屏；
///   固定解模块（未上线）一律用人话展开（红线 3 / 红线 4）。
struct TheoryQuickRefView: View {
    @Environment(\.cueLanguage) private var language

    // MARK: - 速查条目（可测数据）

    static let flowRow = TheoryQuickRefRow(
        page: .flow,
        line: "扫桌 → 规划 → 评估 → 执行 → 复盘；先想清打法，打完按实际角度和通道更新计划"
    )

    static let collisionRows: [TheoryQuickRefRow] = [
        .init(page: .t01, line: "到球时自然滚动、约 1/4–3/4 球厚度，母球稳定后的方向相对入射方向偏约 30°；不是从出手起一直走直线"),
        .init(page: .t02, line: "到球时没有前后旋的斯登击球，理想模型中两球出射方向相差 90°；实际偏差不是固定 85°"),
        .init(page: .t03, line: "切线垂直于碰撞时连心线；理想斯登时母球沿平行于切线的方向离开，前后旋会改变后续路线"),
    ]

    static let controlRows: [TheoryQuickRefRow] = [
        .init(page: .t04, line: "9 档是建立力度参照的方法；用稳定的运杆幅度与节奏练习，按球形和台况校准，不能直接当成到球速度"),
        .init(page: .t09, line: "先看不加左右塞的路线；加塞要有明确用途，并综合考虑挤偏、弧线和投掷。能用较少的塞量完成，就不必多加"),
    ]

    static let decisionRows: [TheoryQuickRefRow] = [
        .init(page: .t05, line: "从最后一颗的落位区往回找衔接；可从三杆练起，每杆检查角度和通道，变化影响后续时就调整"),
        .init(page: .t06, line: "关键球为收尾安排母球，关键球二衔接关键球；分别检查可达、角度、备用路线和碰球风险，再连起来验证"),
        .init(page: .t07, line: "尽早识别问题球，选好处理时机；找顺路碰球的机会和保险球，用足够打开所需通道的力度"),
        .init(page: .t08, line: "一起看进球把握、走位把握和失败代价，再与其他进攻及防守比较；没有通用概率及格线"),
        .init(page: .t10, line: "从距离、库位和障碍检查防守；数量不等于质量，还要看执行把握和对手实际的应对路线"),
    ]

    /// 全部深链条目（测试用：必须覆盖除本页外的 11 篇，且每篇都已上线）。
    static var allRows: [TheoryQuickRefRow] {
        [flowRow] + collisionRows + controlRows + decisionRows
    }

    // MARK: - Body

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xxl) {
                TheoryPageHeader(
                    pageID: .quickRef,
                    usesSimplifiedArticle: false,
                    headline: language.text(.refLead),
                    detail: language.text(.refIntro),
                    caption: language.text(.refScope)
                )

                flowSection
                collisionSection
                controlSection
                decisionSection
                jumpTable
                keyNumbers
                goldenLines

                TheoryMistakeCard(mistakes: mistakes)

                footerLinks
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxxxl)
        }
        .theoryPageChrome(title: language.text(.theoryReference))
        .accessibilityIdentifier("theoryPage_quickRef")
    }

    // MARK: - 五步流程

    private var flowSection: some View {
        LearnDocSectionCard(title: language.text(.refFlow)) {
            TheoryNumberedList(steps: [
                .init(language.text(.flowSurvey), detail: language.text(.refScan)),
                .init(language.text(.theoryBackward), detail: language.text(.refPlan)),
                .init(language.text(.flowAssess), detail: language.text(.refAssess)),
                .init(language.text(.flowPlay), detail: language.text(.refPlay)),
                .init(language.text(.flowReview), detail: language.text(.refReview)),
            ])

            QuickRefRouteFigure()
                .frame(height: 250)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityElement(children: .ignore)
                .accessibilityIdentifier("theoryQuickRef.routeFigure")
                .accessibilityLabel(language.text(.refDiagramAX))

            refLink(Self.flowRow)
        }
    }

    // MARK: - 碰撞与瞄准

    private var collisionSection: some View {
        LearnDocSectionCard(title: language.text(.theoryGroupCollision)) {
            ForEach(Self.collisionRows) { row in
                refLink(row)
            }
            LearnDocFormulaNest(title: language.text(.refPair)) {
                LearnDocText.footnote(language.text(.refZone))
                LearnDocText.footnote(language.text(.refHanger))
            }
        }
    }

    // MARK: - 力度与加塞

    private var controlSection: some View {
        LearnDocSectionCard(title: language.text(.refSpin)) {
            ForEach(Self.controlRows) { row in
                refLink(row)
            }

            TheoryMatrixTable(
                columnTitles: [language.text(.refLevel), language.text(.refControl)],
                rows: [
                    .init(language.text(.refOne), [language.text(.refOneGoal), language.text(.refOneTip)]),
                    .init(language.text(.refSoft), [language.text(.refSoftGoal), language.text(.refSoftTip)]),
                    .init(language.text(.refMedium), [language.text(.refMediumGoal), language.text(.refMediumTip)]),
                    .init(language.text(.refFirm), [language.text(.refFirmGoal), language.text(.refFirmTip)]),
                    .init(language.text(.refNine), [language.text(.refNineGoal), language.text(.refNineTip)]),
                ],
                labelWidth: 62
            ).routineTableWidth(330)

            LearnDocFormulaNest(title: language.text(.refSpeedRules)) {
                LearnDocText.footnote(language.text(.refStop))
                LearnDocText.footnote(language.text(.refRail))
                LearnDocText.footnote(language.text(.refSide))
            }
        }
    }

    // MARK: - 决策与安全球

    private var decisionSection: some View {
        LearnDocSectionCard(title: language.text(.refSafety)) {
            ForEach(Self.decisionRows) { row in
                refLink(row)
            }

            TheoryMatrixTable(
                columnTitles: [language.text(.refHow)],
                rows: [
                    .init(language.text(.refDistance), [language.text(.refDistanceNote)]),
                    .init(language.text(.refUseRail), [language.text(.refUseRailNote)]),
                    .init(language.text(.refBlock), [language.text(.refBlockNote)]),
                ],
                labelWidth: 96
            )
            LearnDocText.footnote(language.text(.refTradeoff))
        }
    }

    // MARK: - 局面 → 立刻做什么

    private var jumpTable: some View {
        LearnDocSectionCard(title: language.text(.refSituations)) {
            TheoryMatrixTable(
                columnTitles: [language.text(.refFocus)],
                rows: [
                    .init(language.text(.refCluster), [language.text(.refClusterNote)]),
                    .init(language.text(.refChoices), [language.text(.refChoicesNote)]),
                    .init(language.text(.refFinish), [language.text(.refFinishNote)]),
                    .init(language.text(.refObstacle), [language.text(.refObstacleNote)]),
                    .init(language.text(.refUncertain), [language.text(.refUncertainNote)]),
                    .init(language.text(.refDecided), [language.text(.refDecidedNote)]),
                    .init(language.text(.refInHand), [language.text(.refInHandNote)]),
                    .init(language.text(.refNear), [language.text(.refNearNote)]),
                ],
                labelWidth: 108
            )
            LearnDocText.footnote(language.text(.refCurve))
        }
    }

    // MARK: - 关键数字

    private var keyNumbers: some View {
        LearnDocSectionCard(title: language.text(.refNumbers)) {
            TheoryMatrixTable(
                columnTitles: [language.text(.refMeaning)],
                rows: [
                    .init(language.text(.refThirty), [language.text(.refThirtyNote)]),
                    .init("33.7°", [language.text(.refMaxNote)]),
                    .init("90°", [language.text(.refStunNote)]),
                    .init(language.text(.refWeights), [language.text(.refWeightsNote)]),
                    .init(language.text(.refThree), [language.text(.refThreeNote)]),
                    .init(language.text(.refNineScale), [language.text(.refNineScaleNote)]),
                    .init(language.text(.refQuestions), [language.text(.refQuestionsNote)]),
                    .init(language.text(.refFactors), [language.text(.refFactorsNote)]),
                    .init(language.text(.refSpinSteps), [language.text(.refSpinStepsNote)]),
                    .init(language.text(.refFive), [language.text(.refFiveNote)]),
                ],
                labelWidth: 92
            )
        }
    }

    // MARK: - 金句

    private var goldenLines: some View {
        LearnDocSectionCard(title: language.text(.refReminders)) {
            TheoryNumberedList(steps: [
                .init(language.text(.refSpinFirst)),
                .init(language.text(.refConnect)),
                .init(language.text(.refKey)),
                .init(language.text(.refBreakout)),
                .init(language.text(.refCompare)),
                .init(language.text(.refAdjust)),
                .init(language.text(.refOpponent)),
                .init(language.text(.refUpdate)),
            ])
        }
    }

    // MARK: - 常见误区（取材 quick-reference 第八节失败模式 Top 10）
    //
    // 只取「与流程本身无关」的四条：跳过扫桌 / 不倒推 / 跳过三问 / 失位不复盘
    // 已由清台 5 步决策流程页的误区卡承载，本页不重复（不重复原则）。

    private var mistakes: [TheoryMistakeCard.Mistake] { [
        .init(
            wrong: language.text(.refForce),
            right: language.text(.refForceFix)
        ),
        .init(
            wrong: language.text(.refHabit),
            right: language.text(.refHabitFix)
        ),
        .init(
            wrong: language.text(.refLastOpen),
            right: language.text(.refLastOpenFix)
        ),
        .init(
            wrong: language.text(.refEasyKey),
            right: language.text(.refEasyKeyFix)
        ),
    ] }

    // MARK: - 页尾互链

    private var footerLinks: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.theoryRelatedPages))
                .font(.btTitle)
                .foregroundStyle(.btText)

            PracticeCTA(
                title: language.text(.theoryLinkRoutine),
                destination: language.text(.theoryLinkRoutineDetail)
                    .replacingOccurrences(of: "{page}", with: language.text(.theoryFlow)),
                route: .theoryPage(.flow)
            )

            LearnDocText.footnote(language.text(.theoryQuickRefPracticeNote))
        }
    }

    // MARK: - Row rendering

    private func refLink(_ row: TheoryQuickRefRow) -> some View {
        LearnDocTextLink(
            title: language.text(row.page.practiceCardKeys.title),
            subtitle: row.summary(in: language),
            route: .theoryPage(row.page)
        )
        .accessibilityValue(row.summary(in: language))
        .accessibilityIdentifier("quickRefLink_\(row.page.rawValue)")
    }
}

// MARK: - 抽象图示：五步 ↔ 球理导航

/// 五步流程各自会用到哪几条球理（非球形，红线 5 合规）。
///
/// 对应关系取自 16 `execution-guide.md` 每步的「调用」行，⛔ 不新增关系。
private struct QuickRefRouteFigure: View {
    @Environment(\.cueLanguage) private var language
    private var lanes: [(String, String)] { [
        (language.text(.refFigScan), language.text(.theoryClusters)),
        (language.text(.refFigPlan), language.text(.refFigKey)),
        (language.text(.refFigRisk), language.text(.refFigQuestions)),
        (language.text(.flowFigPlay), language.text(.refFigExecution)),
        (language.text(.refFigReview), language.text(.refFigBack)),
    ] }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let stepW = w * (language == .english ? 0.27 : 0.22)
            let laneH = h * 0.13
            let stepX = w * (language == .english ? 0.18 : 0.17)
            let tagX = w * (language == .english ? 0.66 : 0.63)
            let tagW = w * (language == .english ? 0.58 : 0.62)
            let ys = (0..<5).map { h * (0.20 + 0.155 * CGFloat($0)) }

            ZStack {
                RoundedRectangle(cornerRadius: BTRadius.md)
                    .fill(Color.btBGTertiary.opacity(0.45))
                    .overlay(
                        RoundedRectangle(cornerRadius: BTRadius.md)
                            .stroke(Color.btSeparator, lineWidth: 1)
                    )

                Text(language.text(.refFigTitle))
                    .font(.btCaption2.weight(.semibold))
                    .foregroundStyle(.btPrimary)
                    .position(x: w * 0.5, y: h * 0.08)

                // 最左侧竖脊：五步是有序的（贴在步骤卡外侧，不压字）。
                Path { p in
                    let spineX = stepX - stepW * 0.5 - w * 0.025
                    p.move(to: CGPoint(x: spineX, y: ys[0] - laneH * 0.5))
                    p.addLine(to: CGPoint(x: spineX, y: ys[4] + laneH * 0.5))
                }
                .stroke(Color.btPrimary.opacity(0.35), lineWidth: 1.5)

                ForEach(Array(lanes.enumerated()), id: \.offset) { i, lane in
                    Text(lane.0)
                        .font(.btCaption.weight(.semibold))
                        .foregroundStyle(.btPrimary)
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .frame(width: stepW, height: laneH)
                        .background(
                            RoundedRectangle(cornerRadius: BTRadius.sm)
                                .fill(Color.btPrimary.opacity(0.12))
                        )
                        .position(x: stepX, y: ys[i])

                    Path { p in
                        p.move(to: CGPoint(x: stepX + stepW * 0.5, y: ys[i]))
                        p.addLine(to: CGPoint(x: tagX - tagW * 0.5, y: ys[i]))
                    }
                    .stroke(Color.btSeparator, lineWidth: 1)

                    Text(lane.1)
                        .font(.btCaption2)
                        .foregroundStyle(.btTextSecondary)
                        .lineLimit(2)
                        .padding(.horizontal, Spacing.sm)
                        .frame(width: tagW, height: laneH, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: BTRadius.sm)
                                .fill(Color.btBGSecondary)
                        )
                        .position(x: tagX, y: ys[i])
                }

                Text(language.text(.refFigFoot))
                    .font(.btCaption2)
                    .foregroundStyle(.btTextSecondary)
                    .position(x: w * 0.5, y: h * 0.95)
            }
        }
    }
}

#if DEBUG
#Preview("Light") {
    NavigationStack { TheoryQuickRefView() }
}

#Preview("Dark") {
    NavigationStack { TheoryQuickRefView() }
        .preferredColorScheme(.dark)
}
#endif

// Keep the labels and data together when a narrow phone cannot fit all columns.
extension TheoryMatrixTable {
    func routineTableWidth(_ minimum: CGFloat) -> some View {
        ViewThatFits(in: .horizontal) {
            self.frame(minWidth: minimum, idealWidth: minimum)
            ScrollView(.horizontal) { self.frame(width: minimum) }
        }
    }
}
