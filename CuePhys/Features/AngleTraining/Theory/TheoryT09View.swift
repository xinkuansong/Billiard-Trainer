import SwiftUI

/// 球理详情页「最少加塞原则」（v30 W2：物理定理批）。
///
/// - **取材**：`16.billiard_theory/theory/theorems/T09-minimum-english.md` §1–§5 +
///   vendored `Theory/contracts/theorem-tags.json` 的 T09 条目。
///   逐段取舍见 `docs/research/20260807-v30理论转写模板.md` §5.6。
/// - **配图判类**：B 战术/控制决策类（与具体球位无关）→ 非球形抽象图示
///   `EnglishErrorCouplingFigure`（三种影响）+ `EnglishLevelLadderFigure`（四级优先）。
///   ⛔ 不画具体球形局面（红线 5）。术语：挤偏 / 弧线 / 投掷（⛔ 不用「塞偏」）。
struct TheoryT09View: View {
    @Environment(\.cueLanguage) private var language
    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xxl) {
                TheoryPageHeader(
                    pageID: .t09,
                    headline: language.text(.theoryT09Heading),
                    detail: language.text(.theoryT09Lead),
                    caption: language.text(.theoryT09Caption)
                )

                whyItWorks
                mythBusting
                levels
                decisionSteps
                scope

                TheoryMistakeCard(mistakes: mistakes)

                footerLinks
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxxxl)
        }
        .theoryPageChrome(title: language.text(.theorySidespin))
        .accessibilityIdentifier("theoryPage_t09")
    }

    // MARK: - 为什么少加塞

    private var whyItWorks: some View {
        LearnDocSectionCard(title: language.text(.theoryT09Effects)) {
            LearnDocText.body(language.text(.theoryT09Phases))

            EnglishErrorCouplingFigure()
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityIdentifier("theoryT09.errorFigure")

            LearnDocText.footnote(language.text(.theoryT09Combine))

            LearnDocText.body(language.text(.theoryT09Distance))
        }
    }

    // MARK: - 流派神话破除（T09 §3 Spin/Speed）

    private var mythBusting: some View {
        LearnDocSectionCard(title: language.text(.theoryT09Technique)) {
            LearnDocText.body(language.text(.theoryT09Stroke))
            LearnDocText.body(language.text(.theoryT09Experiment))
            LearnDocFormulaNest(title: language.text(.theoryT09Equipment)) {
                LearnDocText.footnote(language.text(.theoryT09Shaft))
            }
        }
    }

    // MARK: - 四级优先

    private var levels: some View {
        LearnDocSectionCard(title: language.text(.theoryT09Order)) {
            EnglishLevelLadderFigure()
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityIdentifier("theoryT09.levelFigure")

            TheoryMatrixTable(
                columnTitles: [language.text(.theoryT09Amount), language.text(.theoryT09When)],
                rows: [
                    .init("0", [language.text(.theoryT09None), language.text(.theoryT09NoneDetail)]),
                    .init("1", [language.text(.theoryT09Little), language.text(.theoryT09LittleDetail)]),
                    .init("2", [language.text(.theoryT09More), language.text(.theoryT09MoreDetail)]),
                    .init("3", [language.text(.theoryT09Far), language.text(.theoryT09FarDetail)]),
                ],
                labelWidth: 24
            )
            LearnDocText.footnote(language.text(.theoryT09OrderScope))
        }
    }

    // MARK: - 决策三步 + 四问

    private var decisionSteps: some View {
        LearnDocSectionCard(title: language.text(.theoryT09Choose)) {
            TheoryNumberedList(steps: [
                .init(
                    language.text(.theoryT09CheckRoute),
                    detail: language.text(.theoryT09CheckRouteDetail)
                ),
                .init(
                    language.text(.theoryT09Vertical),
                    detail: language.text(.theoryT09VerticalDetail)
                ),
                .init(
                    language.text(.theoryT09Purpose),
                    detail: language.text(.theoryT09PurposeDetail)
                ),
                .init(
                    language.text(.theoryT09Long),
                    detail: language.text(.theoryT09LongDetail)
                ),
            ])

            LearnDocFormulaNest(title: language.text(.theoryT09Questions)) {
                LearnDocText.footnote(language.text(.theoryT09What))
                LearnDocText.footnote(language.text(.theoryT09Less))
                LearnDocText.footnote(language.text(.theoryT09Tried))
                LearnDocText.footnote(language.text(.theoryT09Combined))
            }
        }
    }

    // MARK: - 适用边界

    private var scope: some View {
        LearnDocSectionCard(title: language.text(.theoryT09Useful)) {
            LearnDocText.body(language.text(.theoryT09Reliable))
            LearnDocText.body(language.text(.theoryT09Elevation))
        }
    }

    // MARK: - 常见误区（contracts T09.common_errors）

    private var mistakes: [TheoryMistakeCard.Mistake] {
        [
            .init(
                wrong: language.text(.theoryT09MistakeHabit),
                right: language.text(.theoryT09ExplainHabit)
            ),
            .init(
                wrong: language.text(.theoryT09MistakeWrist),
                right: language.text(.theoryT09ExplainWrist)
            ),
            .init(
                wrong: language.text(.theoryT09MistakePro),
                right: language.text(.theoryT09ExplainPro)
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
                title: language.text(.theoryLinkIdentifySpin),
                destination: language.text(.theoryLinkSpinEffects)
                    .replacingOccurrences(of: "{page}", with: language.text(.practiceHomeSpin)),
                route: .spinAndEnglish
            )

            LearnDocTextLink(
                title: language.text(.practiceHomeCorrection),
                subtitle: language.text(.theoryLinkAimEffects),
                route: .aimingCorrection
            )
            .accessibilityIdentifier("theoryT09.aimingCorrection")
            LearnDocTextLink(
                title: language.text(.practiceHomeRailChart),
                subtitle: language.text(.theoryLinkSideRebound),
                route: .cushionEnglishAtlas
            )
            LearnDocTextLink(
                title: language.text(.theoryTangent),
                subtitle: language.text(.theoryLinkTangentGuide),
                route: .theoryPage(.t03)
            )

            LearnDocText.footnote(language.text(.theoryT09PracticeNote))
        }
    }
}

// MARK: - 抽象图示 ①：三种加塞影响

/// 挤偏 / 弧线 / 投掷三种影响示意（非球形，红线 5 合规）。
private struct EnglishErrorCouplingFigure: View {
    @Environment(\.cueLanguage) private var language
    private var items: [(String, String)] {
        [
            (language.text(.theoryT09Squirt), language.text(.theoryT09SquirtDetail)),
            (language.text(.theoryT09Swerve), language.text(.theoryT09SwerveDetail)),
            (language.text(.theoryT09Throw), language.text(.theoryT09ThrowDetail)),
        ]
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stages = items
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xs))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Spacing.sm))
        VStack(spacing: Spacing.sm) {
            Text(language.text(.theoryT09Stages))
                .font(.btCaption2)
                .foregroundStyle(.btTextSecondary)
            ForEach(stages.indices, id: \.self) { i in
                layout {
                    Text(stages[i].0)
                        .font(.btCaption.weight(.semibold))
                        .foregroundStyle(.btWarning)
                        .fixedSize()
                    Text(stages[i].1)
                        .font(.btCaption2)
                        .foregroundStyle(.btTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(Spacing.sm)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.btWarning.opacity(0.10), in: RoundedRectangle(cornerRadius: BTRadius.sm))
                .overlay(RoundedRectangle(cornerRadius: BTRadius.sm).stroke(Color.btWarning.opacity(0.45), lineWidth: 1))
            }
            Text(language.text(.theoryT09Result))
                .font(.btCaption.weight(.semibold))
                .foregroundStyle(.btText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Spacing.md)
        .frame(maxWidth: .infinity, minHeight: 210)
        .background(Color.btBGTertiary.opacity(0.45), in: RoundedRectangle(cornerRadius: BTRadius.md))
        .overlay(RoundedRectangle(cornerRadius: BTRadius.md).stroke(Color.btSeparator, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(language.text(.theoryT09EffectsAX))
    }
}

// MARK: - 抽象图示 ②：四级优先阶梯

/// 加塞量 Level 0–3 优先阶梯（非球形，红线 5 合规）。
private struct EnglishLevelLadderFigure: View {
    @Environment(\.cueLanguage) private var language
    private var rows: [(String, String, Bool)] {
        [
            (language.text(.theoryT09RankZero), language.text(.theoryT09First), true),
            (language.text(.theoryT09RankOne), language.text(.theoryT09Test), false),
            (language.text(.theoryT09RankTwo), language.text(.theoryT09Adjust), false),
            (language.text(.theoryT09RankThree), language.text(.theoryT09Train), false),
        ]
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let levels = rows
        VStack(spacing: Spacing.sm) {
            ForEach(levels.indices, id: \.self) { i in
                let (label, detail, preferred) = levels[i]
                let name = Text(label)
                    .font(.btCaption.weight(.semibold))
                    .foregroundStyle(preferred ? Color.btPrimary : Color.btText)
                let advice = Text(detail)
                    .font(.btCaption2)
                    .foregroundStyle(.btTextSecondary)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Spacing.sm) {
                        name.fixedSize()
                        Spacer(minLength: 0)
                        advice.fixedSize()
                    }
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        name.fixedSize(horizontal: false, vertical: true)
                        advice.fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.sm)
                .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                .background(preferred ? Color.btPrimary.opacity(0.16) : Color.btBGSecondary,
                            in: RoundedRectangle(cornerRadius: BTRadius.sm))
                .overlay(
                    RoundedRectangle(cornerRadius: BTRadius.sm)
                        .stroke(preferred ? Color.btPrimary.opacity(0.6) : Color.btSeparator, lineWidth: 1)
                )
                .padding(.horizontal, typeSize.isAccessibilitySize ? 0 : CGFloat(i) * Spacing.sm)
            }
        }
        .padding(Spacing.md)
        .frame(maxWidth: .infinity, minHeight: 200)
        .background(Color.btBGTertiary.opacity(0.45))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(language.text(.theoryT09OrderAX))
    }
}

#if DEBUG
#Preview("Light") {
    NavigationStack { TheoryT09View() }
}

#Preview("Dark") {
    NavigationStack { TheoryT09View() }
        .preferredColorScheme(.dark)
}
#endif
