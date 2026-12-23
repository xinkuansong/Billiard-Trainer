import SwiftUI

/// 球理详情页「球团管理」（v30 W3：战术定理批）。
///
/// - **取材**：`16.billiard_theory/theory/theorems/T07-cluster-management.md` §1–§5 +
///   vendored `Theory/contracts/theorem-tags.json` 的 T07 条目。
///   逐段取舍见 `docs/research/20260807-v30理论转写模板.md` §5.10。
/// - **配图判类**：B 战术决策类 → 非球形抽象图示 `ClusterPhaseFigure`
///   （识别 → 绑定 → 顺序）。⛔ 不画具体球形局面（红线 5）。
struct TheoryT07View: View {
    @Environment(\.cueLanguage) private var language
    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xxl) {
                TheoryPageHeader(
                    pageID: .t07,
                    headline: language.text(.theoryT07Heading),
                    detail: language.text(.theoryT07Lead),
                    caption: language.text(.theoryT07Caption)
                )

                whyItWorks
                threePhases
                taboos
                scope

                TheoryMistakeCard(mistakes: mistakes)

                footerLinks
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxxxl)
        }
        .theoryPageChrome(title: language.text(.theoryClusters))
        .accessibilityIdentifier("theoryPage_t07")
    }

    // MARK: - 为什么要早处理（T07 §2）

    private var whyItWorks: some View {
        LearnDocSectionCard(title: language.text(.theoryT07Why)) {
            LearnDocText.body(language.text(.theoryT07WhyDetail))

            ClusterPhaseFigure()
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityElement(children: .ignore)
                .accessibilityIdentifier("theoryT07.phaseFigure")
                .accessibilityLabel(language.text(.theoryT07PhaseAX))

            LearnDocText.footnote(language.text(.theoryT07Insurance))

            LearnDocText.body(language.text(.theoryT07Outcomes))
        }
    }

    // MARK: - 三段式（T07 §5）

    private var threePhases: some View {
        LearnDocSectionCard(title: language.text(.theoryT07Steps)) {
            TheoryNumberedList(steps: [
                .init(
                    language.text(.theoryT07Identify),
                    detail: language.text(.theoryT07IdentifyDetail)
                ),
                .init(
                    language.text(.theoryT07Pair),
                    detail: language.text(.theoryT07PairDetail)
                ),
                .init(
                    language.text(.theoryT07Timing),
                    detail: language.text(.theoryT07TimingDetail)
                ),
            ])
            LearnDocFormulaNest(title: language.text(.theoryT07Priority)) {
                LearnDocText.footnote(language.text(.theoryT07PriorityDetail))
            }
        }
    }

    // MARK: - 四禁忌（T07 §5）

    private var taboos: some View {
        LearnDocSectionCard(title: language.text(.theoryT07Checks)) {
            TheoryNumberedList(steps: [
                .init(language.text(.theoryT07Leave), detail: language.text(.theoryT07LeaveDetail)),
                .init(language.text(.theoryT07Late), detail: language.text(.theoryT07LateDetail)),
                .init(language.text(.theoryT07Both), detail: language.text(.theoryT07BothDetail)),
                .init(language.text(.theoryT07Spread), detail: language.text(.theoryT07SpreadDetail)),
            ])
        }
    }

    // MARK: - 适用边界（T07 §4）

    private var scope: some View {
        LearnDocSectionCard(title: language.text(.theoryT07Scope)) {
            LearnDocText.body(language.text(.theoryT07Change))
            LearnDocText.body(language.text(.theoryT07NoBackup))
            LearnDocText.body(language.text(.theoryT07Defend))
            LearnDocText.body(language.text(.theoryT07Intent))
        }
    }

    // MARK: - 常见误区（contracts T07.common_errors）

    private var mistakes: [TheoryMistakeCard.Mistake] {
        [
            .init(
                wrong: language.text(.theoryT07IgnoreWrong),
                right: language.text(.theoryT07IgnoreRight)
            ),
            .init(
                wrong: language.text(.theoryT07LastWrong),
                right: language.text(.theoryT07LastRight)
            ),
            .init(
                wrong: language.text(.theoryT07HardWrong),
                right: language.text(.theoryT07HardRight)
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
                title: language.text(.theoryLinkBreakoutChoice),
                destination: language.text(.theoryLinkBreakoutRisk)
                    .replacingOccurrences(of: "{page}", with: language.text(.theoryRisk)),
                route: .theoryPage(.t08)
            )

            LearnDocTextLink(
                title: language.text(.theoryBackward),
                subtitle: language.text(.theoryLinkBreakoutOrder),
                route: .theoryPage(.t05)
            )
            LearnDocTextLink(
                title: language.text(.theoryKeyBall),
                subtitle: language.text(.theoryLinkKeepFinish),
                route: .theoryPage(.t06)
            )
            LearnDocTextLink(
                title: language.text(.theorySafety),
                subtitle: language.text(.theoryLinkClusterSafety),
                route: .theoryPage(.t10)
            )
            LearnDocTextLink(
                title: language.text(.theorySpeeds),
                subtitle: language.text(.theoryLinkReliableSpeed),
                route: .theoryPage(.t04)
            )

            LearnDocText.footnote(language.text(.theoryT07PracticeNote))
        }
    }
}

// MARK: - 抽象图示：三段式流程

/// 识别 → 绑定 → 顺序（非球形，红线 5 合规）。
private struct ClusterPhaseFigure: View {
    @Environment(\.cueLanguage) private var language
    private var phases: [(String, String)] {
        [
            (language.text(.theoryT07PhaseOne), language.text(.theoryT07PhaseOneDetail)),
            (language.text(.theoryT07PhaseTwo), language.text(.theoryT07PhaseTwoDetail)),
            (language.text(.theoryT07PhaseThree), language.text(.theoryT07PhaseThreeDetail)),
        ]
    }

    var body: some View {
        VStack(spacing: Spacing.md) {
            ViewThatFits(in: .horizontal) {
                flow(vertical: false)
                    .fixedSize()
                flow(vertical: true)
            }
            Text(language.text(.theoryT07Warning))
                .font(.btCaption2)
                .foregroundStyle(.btWarning)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Spacing.md)
        .frame(maxWidth: .infinity, minHeight: 250)
        .background(Color.btBGTertiary.opacity(0.45), in: RoundedRectangle(cornerRadius: BTRadius.md))
        .overlay(RoundedRectangle(cornerRadius: BTRadius.md).stroke(Color.btSeparator, lineWidth: 1))
    }

    private func flow(vertical: Bool) -> some View {
        let layout = vertical
            ? AnyLayout(VStackLayout(spacing: Spacing.xs))
            : AnyLayout(HStackLayout(spacing: Spacing.xs))
        let items = phases
        return layout {
            ForEach(Array(items.enumerated()), id: \.offset) { i, phase in
                if i > 0 {
                    Image(systemName: vertical ? "arrow.down" : "arrow.right")
                        .font(.btCaption.weight(.semibold))
                        .foregroundStyle(.btPrimary)
                }
                VStack(spacing: Spacing.xs) {
                    Text(phase.0)
                        .font(.btCaption.weight(.semibold))
                        .foregroundStyle(.btPrimary)
                    Text(phase.1)
                        .font(.btCaption2)
                        .foregroundStyle(.btTextSecondary)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: !vertical, vertical: true)
                .padding(Spacing.sm)
                .frame(maxWidth: .infinity, minHeight: vertical ? nil : 96)
                .background(Color.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.sm))
                .overlay(RoundedRectangle(cornerRadius: BTRadius.sm).stroke(Color.btSeparator, lineWidth: 1))
            }
        }
    }
}

#if DEBUG
#Preview("Light") {
    NavigationStack { TheoryT07View() }
}

#Preview("Dark") {
    NavigationStack { TheoryT07View() }
        .preferredColorScheme(.dark)
}
#endif
