import SwiftUI

/// 球理详情页「安全球三维度模型」（v30 W3：战术定理批）。
///
/// - **取材**：`16.billiard_theory/theory/theorems/T10-safety-hierarchy.md` §1–§5 +
///   vendored `Theory/contracts/theorem-tags.json` 的 T10 条目。
///   逐段取舍见 `docs/research/20260807-v30理论转写模板.md` §5.11。
/// - **配图判类**：B 战术决策类 → 非球形抽象图示
///   `SafetyDimensionFigure`（三维并列）+ `SafetyDegradeLadderFigure`（按维度数降级）。
///   层级清单用 `TheoryNumberedList`（参照风险报酬页）。⛔ 不画具体球形局面。
struct TheoryT10View: View {
    @Environment(\.cueLanguage) private var language
    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xxl) {
                TheoryPageHeader(
                    pageID: .t10,
                    usesSimplifiedArticle: false,
                    headline: language.text(.theoryT10Lead),
                    detail: language.text(.theoryT10Detail),
                    caption: language.text(.theoryT10Caption)
                )

                whyItWorks
                dimensions
                degradePath
                checklist
                scope

                TheoryMistakeCard(mistakes: mistakes)

                footerLinks
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxxxl)
        }
        .theoryPageChrome(title: language.text(.theorySafety))
        .accessibilityIdentifier("theoryPage_t10")
    }

    // MARK: - 直觉（T10 §2）

    private var whyItWorks: some View {
        LearnDocSectionCard(title: language.text(.theoryT10Why)) {
            LearnDocText.body(language.text(.theoryT10Purpose))

            SafetyDimensionFigure()
                .frame(height: 230)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityElement(children: .ignore)
                .accessibilityIdentifier("theoryT10.dimensionFigure")
                .accessibilityLabel(language.text(.theoryT10FactorsAX))

            LearnDocText.footnote(language.text(.theoryT10Links))
        }
    }

    // MARK: - 三维度详解（T10 §3）

    private var dimensions: some View {
        LearnDocSectionCard(title: language.text(.theoryT10How)) {
            TheoryNumberedList(steps: [
                .init(
                    language.text(.theoryT10Separate),
                    detail: language.text(.theoryT10DistanceBody)
                ),
                .init(
                    language.text(.theoryT10Rail),
                    detail: language.text(.theoryT10RailBody)
                ),
                .init(
                    language.text(.theoryT10Block),
                    detail: language.text(.theoryT10BlockBody)
                ),
            ])
            LearnDocFormulaNest(title: language.text(.theoryT10Shadow)) {
                LearnDocText.footnote(language.text(.theoryT10ShadowBody))
            }
        }
    }

    // MARK: - 降级路径（T10 §5）

    private var degradePath: some View {
        LearnDocSectionCard(title: language.text(.theoryT10Simplify)) {
            SafetyDegradeLadderFigure()
                .frame(height: 260)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityElement(children: .ignore)
                .accessibilityIdentifier("theoryT10.ladderFigure")
                .accessibilityLabel(language.text(.theoryT10StepsAX))

            TheoryNumberedList(steps: [
                .init(language.text(.theoryT10Resources), detail: language.text(.theoryT10ResourcesBody)),
                .init(language.text(.theoryT10Combine), detail: language.text(.theoryT10CombineBody)),
                .init(language.text(.theoryT10Pair), detail: language.text(.theoryT10PairBody)),
                .init(language.text(.theoryT10Single), detail: language.text(.theoryT10SingleBody)),
                .init(language.text(.theoryT10Priority), detail: language.text(.theoryT10PriorityBody)),
            ])
            TheoryMatrixTable(
                columnTitles: [language.text(.theoryT10Gain), language.text(.theoryT10Check)],
                rows: [
                    .init(language.text(.theoryT10One), [language.text(.theoryT10OneGain), language.text(.theoryT10OneCheck)]),
                    .init(language.text(.theoryT10Two), [language.text(.theoryT10TwoGain), language.text(.theoryT10TwoCheck)]),
                    .init(language.text(.theoryT10Three), [language.text(.theoryT10ThreeGain), language.text(.theoryT10ThreeCheck)]),
                ]
            )
        }
    }

    // MARK: - 自检（T10 §5 六问精简）

    private var checklist: some View {
        LearnDocSectionCard(title: language.text(.theoryT10Before)) {
            TheoryNumberedList(steps: [
                .init(language.text(.theoryT10FarQ), detail: language.text(.theoryT10FarA)),
                .init(language.text(.theoryT10RailQ), detail: language.text(.theoryT10RailA)),
                .init(language.text(.theoryT10BlockQ), detail: language.text(.theoryT10BlockA)),
                .init(language.text(.theoryT10AimQ), detail: language.text(.theoryT10AimA)),
                .init(language.text(.theoryT10MissQ), detail: language.text(.theoryT10MissA)),
                .init(language.text(.theoryT10AreaQ), detail: language.text(.theoryT10AreaA)),
            ])
            LearnDocText.body(language.text(.theoryT10Execute))
        }
    }

    // MARK: - 适用边界（T10 §4）

    private var scope: some View {
        LearnDocSectionCard(title: language.text(.theoryT10When)) {
            LearnDocText.body(language.text(.theoryT10WhenBody))
            LearnDocText.body(language.text(.theoryT10Early))
            LearnDocText.body(language.text(.theoryT10Rules))
            LearnDocText.body(language.text(.theoryT10Opponent))
        }
    }

    // MARK: - 常见误区（contracts T10 + 原文反例合并）

    private var mistakes: [TheoryMistakeCard.Mistake] { [
        .init(
            wrong: language.text(.theoryT10WrongHide),
            right: language.text(.theoryT10RightHide)
        ),
        .init(
            wrong: language.text(.theoryT10WrongBoth),
            right: language.text(.theoryT10RightBoth)
        ),
        .init(
            wrong: language.text(.theoryT10WrongRail),
            right: language.text(.theoryT10RightRail)
        ),
        .init(
            wrong: language.text(.theoryT10WrongFirst),
            right: language.text(.theoryT10RightFirst)
        ),
    ] }

    // MARK: - 页尾互链

    private var footerLinks: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.theoryRelatedPages))
                .font(.btTitle)
                .foregroundStyle(.btText)


            PracticeCTA(
                title: language.text(.theoryLinkSafetyOutcome),
                destination: language.text(.theoryLinkRiskDetail)
                    .replacingOccurrences(of: "{page}", with: language.text(.theoryRisk)),
                route: .theoryPage(.t08)
            )
            LearnDocTextLink(
                title: language.text(.theoryClusters),
                subtitle: language.text(.theoryLinkUseCluster),
                route: .theoryPage(.t07)
            )
            LearnDocTextLink(
                title: language.text(.theoryTangent),
                subtitle: language.text(.theoryLinkInitialPath),
                route: .theoryPage(.t03)
            )
            LearnDocTextLink(
                title: language.text(.theorySpeeds),
                subtitle: language.text(.theoryLinkMatchSpeed),
                route: .theoryPage(.t04)
            )

            LearnDocText.footnote(language.text(.theoryT10PracticeNote))
        }
    }
}

// MARK: - 抽象图示 ①：三维度并列

private struct SafetyDimensionFigure: View {
    @Environment(\.cueLanguage) private var language
    private var items: [(String, String)] { [
        (language.text(.theoryT10Distance), language.text(.theoryT10DistanceTag)),
        (language.text(.theoryT10Rails), language.text(.theoryT10RailsTag)),
        (language.text(.theoryT10Blockers), language.text(.theoryT10BlockTag)),
    ] }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let cardW = w * 0.28
            let cardH = h * 0.52
            let xs = [w * 0.18, w * 0.50, w * 0.82]
            let y = h * 0.42

            ZStack {
                RoundedRectangle(cornerRadius: BTRadius.md)
                    .fill(Color.btBGTertiary.opacity(0.45))
                    .overlay(
                        RoundedRectangle(cornerRadius: BTRadius.md)
                            .stroke(Color.btSeparator, lineWidth: 1)
                    )

                Text(language.text(.theoryT10FigureTitle))
                    .font(.btCaption2.weight(.semibold))
                    .foregroundStyle(.btPrimary)
                    .position(x: w * 0.50, y: h * 0.12)

                // 底部汇合线，表示可叠加。
                Path { p in
                    p.move(to: CGPoint(x: xs[0], y: h * 0.78))
                    p.addLine(to: CGPoint(x: xs[2], y: h * 0.78))
                }
                .stroke(Color.btPrimary.opacity(0.5),
                        style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))

                ForEach(Array(items.enumerated()), id: \.offset) { i, item in
                    VStack(spacing: 6) {
                        Text(item.0)
                            .font(.btCaption.weight(.semibold))
                            .foregroundStyle(.btPrimary)
                        Text(item.1)
                            .font(.btCaption2)
                            .foregroundStyle(.btTextSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, language == .english ? Spacing.sm : 0)
                    .frame(width: cardW, height: cardH)
                    .background(
                        RoundedRectangle(cornerRadius: BTRadius.sm)
                            .fill(Color.btPrimary.opacity(0.10))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: BTRadius.sm)
                            .stroke(Color.btPrimary.opacity(0.45), lineWidth: 1)
                    )
                    .position(x: xs[i], y: y)

                    Path { p in
                        p.move(to: CGPoint(x: xs[i], y: y + cardH * 0.52))
                        p.addLine(to: CGPoint(x: xs[i], y: h * 0.78))
                    }
                    .stroke(Color.btPrimary.opacity(0.4), lineWidth: 1.2)
                }

                Text(language.text(.theoryT10FigureNote))
                    .font(.btCaption2)
                    .foregroundStyle(.btTextSecondary)
                    .position(x: w * 0.50, y: h * 0.90)
            }
        }
    }
}

// MARK: - 抽象图示 ②：按维度数降级阶梯

private struct SafetyDegradeLadderFigure: View {
    @Environment(\.cueLanguage) private var language
    private var rungs: [(String, String, Bool)] { [
        (language.text(.theoryT10All), language.text(.theoryT10AllTag), true),
        (language.text(.theoryT10TwoRung), language.text(.theoryT10PairTag), false),
        (language.text(.theoryT10OneRung), language.text(.theoryT10OneTag), false),
    ] }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            // 三档收紧到中上区域，避免元素级截图裁掉最底一档。
            let cardH = h * 0.18
            let widths: [CGFloat] = [0.86, 0.72, 0.58]
            let ys = [h * 0.24, h * 0.48, h * 0.72]

            ZStack {
                RoundedRectangle(cornerRadius: BTRadius.md)
                    .fill(Color.btBGTertiary.opacity(0.45))
                    .overlay(
                        RoundedRectangle(cornerRadius: BTRadius.md)
                            .stroke(Color.btSeparator, lineWidth: 1)
                    )

                Text(language.text(.theoryT10LadderTitle))
                    .font(.btCaption2)
                    .foregroundStyle(.btTextSecondary)
                    .position(x: w * 0.50, y: h * 0.08)

                ForEach(0..<2, id: \.self) { i in
                    Path { p in
                        p.move(to: CGPoint(x: w * 0.50, y: ys[i] + cardH * 0.55))
                        p.addLine(to: CGPoint(x: w * 0.50, y: ys[i + 1] - cardH * 0.55))
                    }
                    .stroke(Color.btWarning, lineWidth: 1.5)
                    Path { p in
                        let tip = CGPoint(x: w * 0.50, y: ys[i + 1] - cardH * 0.55)
                        p.move(to: tip)
                        p.addLine(to: CGPoint(x: tip.x - 4, y: tip.y - 6))
                        p.addLine(to: CGPoint(x: tip.x + 4, y: tip.y - 6))
                        p.closeSubpath()
                    }
                    .fill(Color.btWarning)
                }

                ForEach(Array(rungs.enumerated()), id: \.offset) { i, rung in
                    let cardW = w * widths[i]
                    HStack {
                        Text(rung.0)
                            .font(.btCaption.weight(.semibold))
                            .foregroundStyle(rung.2 ? Color.btPrimary : Color.btText)
                        Spacer(minLength: 8)
                        Text(rung.1)
                            .font(.btCaption2)
                            .foregroundStyle(.btTextSecondary)
                    }
                    .padding(.horizontal, Spacing.md)
                    .frame(width: cardW, height: cardH)
                    .background(
                        RoundedRectangle(cornerRadius: BTRadius.sm)
                            .fill(rung.2 ? Color.btPrimary.opacity(0.14) : Color.btBGSecondary)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: BTRadius.sm)
                            .stroke(rung.2 ? Color.btPrimary.opacity(0.7) : Color.btSeparator, lineWidth: 1)
                    )
                    .position(x: w * 0.50, y: ys[i])
                }
            }
        }
    }
}

#if DEBUG
#Preview("Light") {
    NavigationStack { TheoryT10View() }
}

#Preview("Dark") {
    NavigationStack { TheoryT10View() }
        .preferredColorScheme(.dark)
}
#endif
