import SwiftUI

/// 球理详情页「关键球原理」（v30 W3：战术定理批）。
///
/// - **取材**：`16.billiard_theory/theory/theorems/T06-key-ball-doctrine.md` §1–§5 +
///   vendored `Theory/contracts/theorem-tags.json` 的 T06 条目。
///   逐段取舍见 `docs/research/20260807-v30理论转写模板.md` §5.9。
/// - **配图判类**：B 战术决策类 → 非球形抽象图示 `KeyBallLayerFigure`
///   （最后一颗 ← 关键球 ← 关键球二）。⛔ 不画具体球形局面（红线 5）。
struct TheoryT06View: View {
    @Environment(\.cueLanguage) private var language
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xxl) {
                TheoryPageHeader(
                    pageID: .t06,
                    headline: language.text(.theoryT06Heading),
                    detail: language.text(.theoryT06Lead),
                    caption: language.text(.theoryT06Caption)
                )

                whyItWorks
                fourQuestions
                hangers
                scope

                TheoryMistakeCard(mistakes: mistakes)

                footerLinks
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxxxl)
        }
        .theoryPageChrome(title: language.text(.theoryKeyBall))
        .accessibilityIdentifier("theoryPage_t06")
    }

    // MARK: - 为什么关键球决定成败（T06 §2）

    private var whyItWorks: some View {
        LearnDocSectionCard(title: language.text(.theoryT06Why)) {
            LearnDocText.body(language.text(.theoryT06WhyDetail))

            KeyBallLayerFigure()
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityElement(children: .ignore)
                .accessibilityIdentifier("theoryT06.layerFigure")
                .accessibilityLabel(language.text(.theoryT06LayerAX))

            LearnDocText.footnote(language.text(.theoryT06DirectionNote))

            LearnDocText.body(language.text(.theoryT06Review))
        }
    }

    // MARK: - 四问（T06 §5）

    private var fourQuestions: some View {
        LearnDocSectionCard(title: language.text(.theoryT06Questions)) {
            LearnDocText.body(language.text(.theoryT06Compare))
            TheoryNumberedList(steps: [
                .init(
                    language.text(.theoryT06Reach),
                    detail: language.text(.theoryT06ReachDetail)
                ),
                .init(
                    language.text(.theoryT06Angle),
                    detail: language.text(.theoryT06AngleDetail)
                ),
                .init(
                    language.text(.theoryT06Margin),
                    detail: language.text(.theoryT06MarginDetail)
                ),
                .init(
                    language.text(.theoryT06Risk),
                    detail: language.text(.theoryT06RiskDetail)
                ),
            ])
            LearnDocFormulaNest(title: language.text(.theoryT06Before)) {
                LearnDocText.footnote(language.text(.theoryT06Repeat))
            }
            LearnDocText.body(language.text(.theoryT06Stop))
        }
    }

    // MARK: - 袋口球（T06 §4 hangers 修订）

    private var hangers: some View {
        LearnDocSectionCard(title: language.text(.theoryT06Hanger)) {
            LearnDocText.body(language.text(.theoryT06HangerDetail))
            let headings = [language.text(.theoryT06Keep), language.text(.theoryT06Caution)]
            let rows: [TheoryMatrixTable.Row] = [
                .init(language.text(.theoryT06Approach), [language.text(.theoryT06ApproachGood), language.text(.theoryT06ApproachRisk)]),
                .init(language.text(.theoryT06Route), [language.text(.theoryT06RouteGood), language.text(.theoryT06RouteRisk)]),
                .init(language.text(.theoryT06Next), [language.text(.theoryT06NextGood), language.text(.theoryT06NextRisk)]),
            ]
            if typeSize >= .xxLarge {
                ForEach(rows) { row in
                    LearnDocFormulaNest(title: row.label) {
                        ForEach(Array(headings.enumerated()), id: \.offset) { index, heading in
                            VStack(alignment: .leading, spacing: Spacing.xs) {
                                Text(heading)
                                    .font(.btCaption.weight(.semibold))
                                    .foregroundStyle(.btTextSecondary)
                                LearnDocText.body(row.cells[index])
                            }
                            .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            } else {
                TheoryMatrixTable(columnTitles: headings, rows: rows)
            }
            LearnDocText.footnote(language.text(.theoryT06Half))
            LearnDocText.body(language.text(.theoryT06When))
        }
    }

    // MARK: - 适用边界（T06 §4）

    private var scope: some View {
        LearnDocSectionCard(title: language.text(.theoryRuleScope)) {
            LearnDocText.body(language.text(.theoryT06ScopeOrder))
            LearnDocText.body(language.text(.theoryT06Reassess))
            LearnDocText.body(language.text(.theoryT06NoKey))
            LearnDocFormulaNest(title: language.text(.theoryT06Special)) {
                LearnDocText.footnote(language.text(.theoryT06SpecialDetail))
            }
        }
    }

    // MARK: - 常见误区（contracts T06.common_errors）

    private var mistakes: [TheoryMistakeCard.Mistake] {
        [
            .init(
                wrong: language.text(.theoryT06EasyWrong),
                right: language.text(.theoryT06EasyRight)
            ),
            .init(
                wrong: language.text(.theoryT06PairWrong),
                right: language.text(.theoryT06PairRight)
            ),
            .init(
                wrong: language.text(.theoryT06StickWrong),
                right: language.text(.theoryT06StickRight)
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
                title: language.text(.theoryLinkPlanBack),
                destination: language.text(.theoryLinkPlanBackDetail)
                    .replacingOccurrences(of: "{page}", with: language.text(.theoryBackward)),
                route: .theoryPage(.t05)
            )

            LearnDocTextLink(
                title: language.text(.theoryClusters),
                subtitle: language.text(.theoryLinkKeepOptions),
                route: .theoryPage(.t07)
            )
            LearnDocTextLink(
                title: language.text(.theoryRisk),
                subtitle: language.text(.theoryLinkFinishRisk),
                route: .theoryPage(.t08)
            )
            LearnDocTextLink(
                title: language.text(.theoryNaturalAngle),
                subtitle: language.text(.theoryLinkHanger),
                route: .theoryPage(.t01)
            )

            LearnDocText.footnote(language.text(.theoryT06PracticeNote))
        }
    }
}

// MARK: - 抽象图示：关键球双层

/// 最后一颗 ← 关键球 ← 关键球二（非球形，红线 5 合规）。
private struct KeyBallLayerFigure: View {
    @Environment(\.cueLanguage) private var language
    private var layers: [(title: String, detail: String, tint: Bool)] {
        [
            (language.text(.theoryT05FinalBall), language.text(.theoryT06LastDetail), true),
            (language.text(.theoryT05KeyBall), language.text(.theoryT06KeyDetail), false),
            (language.text(.theoryT05Previous), language.text(.theoryT06PreviousDetail), false),
        ]
    }

    var body: some View {
        let items = layers
        VStack(spacing: Spacing.xs) {
            Text(language.text(.theoryT06Layers))
                .font(.btCaption2)
                .foregroundStyle(.btPrimary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(Array(items.enumerated()), id: \.offset) { i, layer in
                if i > 0 {
                    Image(systemName: "arrow.up")
                        .font(.btCaption.weight(.semibold))
                        .foregroundStyle(.btPrimary)
                }
                HStack(spacing: Spacing.sm) {
                    Text("\(i + 1)")
                        .font(.btCaption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(Spacing.xs)
                        .frame(minWidth: 22, minHeight: 22)
                        .background(Circle().fill(layer.tint ? Color.btPrimary : Color.btTextTertiary))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(layer.title)
                            .font(.btCaption.weight(.semibold))
                            .foregroundStyle(layer.tint ? Color.btPrimary : Color.btText)
                        Text(layer.detail)
                            .font(.btCaption2)
                            .foregroundStyle(.btTextSecondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.sm)
                .background(layer.tint ? Color.btPrimary.opacity(0.14) : Color.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.sm))
                .overlay(RoundedRectangle(cornerRadius: BTRadius.sm).stroke(layer.tint ? Color.btPrimary.opacity(0.7) : Color.btSeparator, lineWidth: 1))
            }
        }
        .padding(Spacing.md)
        .frame(maxWidth: .infinity, minHeight: 250)
        .background(Color.btBGTertiary.opacity(0.45), in: RoundedRectangle(cornerRadius: BTRadius.md))
        .overlay(RoundedRectangle(cornerRadius: BTRadius.md).stroke(Color.btSeparator, lineWidth: 1))
    }
}

#if DEBUG
#Preview("Light") {
    NavigationStack { TheoryT06View() }
}

#Preview("Dark") {
    NavigationStack { TheoryT06View() }
        .preferredColorScheme(.dark)
}
#endif
