import SwiftUI

/// 球理详情页「反向规划」（v30 W3：战术定理批）。
///
/// - **取材**：`16.billiard_theory/theory/theorems/T05-backwards-planning.md` §1–§5 +
///   vendored `Theory/contracts/theorem-tags.json` 的 T05 条目。
///   逐段取舍见 `docs/research/20260807-v30理论转写模板.md` §5.8。
/// - **配图判类**：B 战术决策类 → 非球形抽象图示 `BackwardsPlanningChainFigure`
///   （末端 → 关键球 → 关键球二 → 当前一杆）。⛔ 不画具体球形局面（红线 5）；
///   候选局面登记见真源 §七。
struct TheoryT05View: View {
    @Environment(\.cueLanguage) private var language
    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xxl) {
                TheoryPageHeader(
                    pageID: .t05,
                    headline: language.text(.theoryT05Heading),
                    detail: language.text(.theoryT05Lead),
                    caption: language.text(.theoryT05Caption)
                )

                whyItWorks
                fiveSteps
                scope
                whenItBreaks

                TheoryMistakeCard(mistakes: mistakes)

                footerLinks
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxxxl)
        }
        .theoryPageChrome(title: language.text(.theoryBackward))
        .accessibilityIdentifier("theoryPage_t05")
    }

    // MARK: - 为什么要倒推（T05 §2）

    private var whyItWorks: some View {
        LearnDocSectionCard(title: language.text(.theoryT05Why)) {
            LearnDocText.body(language.text(.theoryT05WhyDetail))

            BackwardsPlanningChainFigure()
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityElement(children: .ignore)
                .accessibilityIdentifier("theoryT05.chainFigure")
                .accessibilityLabel(language.text(.theoryT05ChainAX))

            LearnDocText.footnote(language.text(.theoryT05DirectionNote))

            LearnDocText.body(language.text(.theoryT05SaveOptions))
            LearnDocText.body(language.text(.theoryT05ThreeShots))
        }
    }

    // MARK: - 五步固定解（T05 §5）

    private var fiveSteps: some View {
        LearnDocSectionCard(title: language.text(.theoryT05Steps)) {
            TheoryNumberedList(steps: [
                .init(
                    language.text(.theoryT05LastStep),
                    detail: language.text(.theoryT05LastDetail)
                ),
                .init(
                    language.text(.theoryT05ZoneStep),
                    detail: language.text(.theoryT05ZoneDetail)
                ),
                .init(
                    language.text(.theoryT05KeyStep),
                    detail: language.text(.theoryT05KeyDetail)
                ),
                .init(
                    language.text(.theoryT05BeforeStep),
                    detail: language.text(.theoryT05BeforeDetail)
                ),
                .init(
                    language.text(.theoryT05NowStep),
                    detail: language.text(.theoryT05NowDetail)
                ),
            ])
            LearnDocFormulaNest(title: language.text(.theoryT05Review)) {
                LearnDocText.footnote(language.text(.theoryT05ReviewDetail))
            }
            LearnDocText.body(language.text(.theoryT05Commit))
        }
    }

    // MARK: - 适用边界（T05 §4）

    private var scope: some View {
        LearnDocSectionCard(title: language.text(.theoryT05Scope)) {
            LearnDocText.body(language.text(.theoryT05Few))
            LearnDocText.body(language.text(.theoryT05Start))
            LearnDocText.body(language.text(.theoryT05Middle))
        }
    }

    private var whenItBreaks: some View {
        LearnDocSectionCard(title: language.text(.theoryT05Priority)) {
            LearnDocText.body(language.text(.theoryT05Opening))
            LearnDocText.body(language.text(.theoryT05Safety))
            LearnDocText.body(language.text(.theoryT05LastTwo))
        }
    }

    // MARK: - 常见误区（contracts T05.common_errors）

    private var mistakes: [TheoryMistakeCard.Mistake] {
        [
            .init(
                wrong: language.text(.theoryT05EasyWrong),
                right: language.text(.theoryT05EasyRight)
            ),
            .init(
                wrong: language.text(.theoryT05OrderWrong),
                right: language.text(.theoryT05OrderRight)
            ),
            .init(
                wrong: language.text(.theoryT05ForceWrong),
                right: language.text(.theoryT05ForceRight)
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
                title: language.text(.theoryLinkRiskQuestions),
                destination: language.text(.theoryLinkRiskDetail)
                    .replacingOccurrences(of: "{page}", with: language.text(.theoryRisk)),
                route: .theoryPage(.t08)
            )

            LearnDocTextLink(
                title: language.text(.theoryKeyBall),
                subtitle: language.text(.theoryLinkKeepKey),
                route: .theoryPage(.t06)
            )
            LearnDocTextLink(
                title: language.text(.theoryClusters),
                subtitle: language.text(.theoryLinkPlanCluster),
                route: .theoryPage(.t07)
            )
            LearnDocTextLink(
                title: language.text(.theoryTangent),
                subtitle: language.text(.theoryLinkPositionZone),
                route: .theoryPage(.t03)
            )

            LearnDocText.footnote(language.text(.theoryT05PracticeNote))
        }
    }
}

// MARK: - 抽象图示：倒推链条

/// 末端 → 关键球 → 关键球二 → 当前一杆（非球形，红线 5 合规）。
private struct BackwardsPlanningChainFigure: View {
    @Environment(\.cueLanguage) private var language
    private var nodes: [(String, String)] {
        [
            (language.text(.theoryT05FinalBall), language.text(.theoryT05PickZone)),
            (language.text(.theoryT05KeyBall), language.text(.theoryT05SendCue)),
            (language.text(.theoryT05Previous), language.text(.theoryT05StepBack)),
            (language.text(.theoryT05Current), language.text(.theoryT05Connect)),
        ]
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ViewThatFits(in: .horizontal) {
            chain(vertical: false)
            chain(vertical: true)
        }
        .padding(Spacing.md)
        .frame(maxWidth: .infinity, minHeight: 250)
        .background(Color.btBGTertiary.opacity(0.45), in: RoundedRectangle(cornerRadius: BTRadius.md))
        .overlay(RoundedRectangle(cornerRadius: BTRadius.md).stroke(Color.btSeparator, lineWidth: 1))
    }

    private func chain(vertical: Bool) -> some View {
        let direction = vertical ? "arrow.down" : "arrow.right"
        let layout = vertical
            ? AnyLayout(VStackLayout(spacing: Spacing.xs))
            : AnyLayout(HStackLayout(spacing: Spacing.xs))
        let items = nodes
        return VStack(spacing: Spacing.sm) {
            HStack(spacing: Spacing.xs) {
                Text(language.text(.theoryT05Direction))
                Image(systemName: direction)
            }
            .font(.btCaption2)
            .foregroundStyle(.btTextSecondary)

            layout {
                ForEach(Array(items.enumerated()), id: \.offset) { i, node in
                    if i > 0 {
                        Image(systemName: direction)
                            .font(.btCaption.weight(.semibold))
                            .foregroundStyle(.btPrimary)
                    }
                    step(node, first: i == 0, vertical: vertical)
                }
            }
            .fixedSize(horizontal: !vertical, vertical: true)

            Text(language.text(.theoryT05Recheck))
                .font(.btCaption2)
                .foregroundStyle(.btWarning)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func step(_ node: (String, String), first: Bool, vertical: Bool) -> some View {
        let sideBySide = vertical && typeSize < .xxLarge
        let layout = sideBySide
            ? AnyLayout(HStackLayout(spacing: Spacing.sm))
            : AnyLayout(VStackLayout(spacing: Spacing.xs))
        return layout {
            Text(node.0)
                .font(.btCaption.weight(.semibold))
                .foregroundStyle(first ? Color.btPrimary : Color.btText)
                .fixedSize(horizontal: !vertical, vertical: true)
            if sideBySide { Spacer(minLength: 0) }
            Text(node.1)
                .font(.btCaption2)
                .foregroundStyle(.btTextSecondary)
                .multilineTextAlignment(sideBySide ? .trailing : .center)
                .fixedSize(horizontal: !vertical, vertical: true)
        }
        .padding(Spacing.sm)
        .frame(maxWidth: .infinity, minHeight: vertical ? nil : 90)
        .background(first ? Color.btPrimary.opacity(0.14) : Color.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.sm))
        .overlay(RoundedRectangle(cornerRadius: BTRadius.sm).stroke(first ? Color.btPrimary.opacity(0.7) : Color.btSeparator, lineWidth: 1))
    }
}

#if DEBUG
#Preview("Light") {
    NavigationStack { TheoryT05View() }
}

#Preview("Dark") {
    NavigationStack { TheoryT05View() }
        .preferredColorScheme(.dark)
}
#endif
