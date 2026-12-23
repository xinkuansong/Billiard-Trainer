import SwiftUI

/// 球理详情页「母球速度分级」（v30 W2：物理定理批）。
///
/// - **取材**：`16.billiard_theory/theory/theorems/T04-speed-zones.md` §1–§5 +
///   vendored `Theory/contracts/theorem-tags.json` 的 T04 条目；
///   **App 五档数值**取自 `StrokePhysics.SpeedLevel`（`BTPhysicsConstants.swift`），
///   ⛔ 不凭 16 原文另造杆速。
///   逐段取舍见 `docs/research/20260807-v30理论转写模板.md` §5.7。
/// - **配图判类**：B 控制/分级决策类 → 非球形抽象图示 `AppSpeedSpectrumFigure`
///  （五档条形 + 代码真源杆速）。参数扫描叠加图本轮不做；页内不留「图待补」。
/// - **X-v30-7**：T03 §5.5「45° 入端库必经桌中央」**不**并入本页（见真源 §七复议结论）。
struct TheoryT04View: View {
    @Environment(\.cueLanguage) private var language

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.xxl) {
                TheoryPageHeader(
                    pageID: .t04,
                    headline: language.text(.theoryT04Headline),
                    detail: language.text(.theoryT04Intro),
                    caption: language.text(.theoryT04Caption)
                )

                whyItWorks
                appFiveLevels
                elimination
                cushionsAsBrakes
                scope

                TheoryMistakeCard(mistakes: mistakes)

                footerLinks
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxxxl)
        }
        .theoryPageChrome(title: language.text(.theorySpeeds))
        .accessibilityIdentifier("theoryPage_t04")
    }

    // MARK: - 为什么要分档

    private var whyItWorks: some View {
        LearnDocSectionCard(title: language.text(.theoryT04Why)) {
            LearnDocText.body(language.text(.theoryT04Recall))
            LearnDocText.body(language.text(.theoryT04Pace))
            LearnDocFormulaNest(title: language.text(.theoryT04NineTitle)) {
                LearnDocText.footnote(language.text(.theoryT04NineBody))
            }
        }
    }

    // MARK: - App 五档 = T04 落地

    private var appFiveLevels: some View {
        LearnDocSectionCard(title: language.text(.theoryT04FiveTitle)) {
            LearnDocText.body(language.text(.theoryT04FiveIntro)
                .replacingOccurrences(of: "{app}", with: AppMetadata.displayName))

            AppSpeedSpectrumFigure()
                .frame(height: 220)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                .accessibilityIdentifier("theoryT04.spectrumFigure")

            TheoryMatrixTable(
                columnTitles: [language.text(.theoryT04TipSpeed), language.text(.theoryT04Uses)],
                rows: StrokePhysics.SpeedLevel.allCases.map { level in
                    .init(
                        level.t04Label(in: language),
                        [
                            level.t04Speed + " m/s",
                            usage(for: level),
                        ]
                    )
                }
            )
            let note = language.text(.theoryT04TableNote)
            // A split Chinese label can read as two different speeds. Keep the quoted
            // name, number and unit together, leaving the spoken text unchanged.
            let printed = note.replacing(#/「([^」 ]+)/#) { match in
                "「" + match.1.map(String.init).joined(separator: "\u{2060}")
            }
                .replacingOccurrences(of: " m/s", with: "\u{00A0}m/\u{2060}s")
                .replacingOccurrences(of: " · ", with: "\u{00A0}·\u{00A0}")
            LearnDocText.footnote(printed)
                .accessibilityLabel(Text(verbatim: note))
        }
    }

    private func usage(for level: StrokePhysics.SpeedLevel) -> String {
        switch level {
        case .soft:       return language.text(.theoryT04SoftUse)
        case .mediumSoft: return language.text(.theoryT04MediumSoftUse)
        case .medium:     return language.text(.theoryT04MediumUse)
        case .mediumHard: return language.text(.theoryT04MediumHardUse)
        case .hard:       return language.text(.theoryT04HardUse)
        }
    }

    // MARK: - 排除法

    private var elimination: some View {
        LearnDocSectionCard(title: language.text(.theoryT04Choose)) {
            TheoryNumberedList(steps: [
                .init(
                    language.text(.theoryT04See),
                    detail: language.text(.theoryT04SeeDetail)
                ),
                .init(
                    language.text(.theoryT04Upper),
                    detail: language.text(.theoryT04UpperDetail)
                ),
                .init(
                    language.text(.theoryT04Lower),
                    detail: language.text(.theoryT04LowerDetail)
                ),
                .init(
                    language.text(.theoryT04Margin),
                    detail: language.text(.theoryT04MarginDetail)
                ),
                .init(
                    language.text(.theoryT04Rhythm),
                    detail: language.text(.theoryT04RhythmDetail)
                ),
            ])
            LearnDocText.body(language.text(.theoryT04Balance))
        }
    }

    // MARK: - 库当刹车

    private var cushionsAsBrakes: some View {
        LearnDocSectionCard(title: language.text(.theoryT04RailTitle)) {
            LearnDocText.body(language.text(.theoryT04RailChoice))
            LearnDocText.body(language.text(.theoryT04RailMargin))
            LearnDocFormulaNest(title: language.text(.theoryT04ImpactTitle)) {
                LearnDocText.footnote(language.text(.theoryT04Impact))
            }
        }
    }

    // MARK: - 适用边界

    private var scope: some View {
        LearnDocSectionCard(title: language.text(.theoryT04Scope)) {
            LearnDocText.body(language.text(.theoryT04ScopeDetail))
            LearnDocFormulaNest(title: language.text(.theoryT04Edges)) {
                LearnDocText.footnote(language.text(.theoryT04Slow))
                LearnDocText.footnote(language.text(.theoryT04Spin))
            }
        }
    }

    // MARK: - 常见误区（contracts T04.common_errors）

    private var mistakes: [TheoryMistakeCard.Mistake] {
        [
            .init(
                wrong: language.text(.theoryT04Rush),
                right: language.text(.theoryT04RushFix)
            ),
            .init(
                wrong: language.text(.theoryT04Overshoot),
                right: language.text(.theoryT04OvershootFix)
            ),
            .init(
                wrong: language.text(.theoryT04Excess),
                right: language.text(.theoryT04ExcessFix)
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
                title: language.text(.theoryT04Try),
                destination: language.text(.theoryT04TryDetail)
                    .replacingOccurrences(of: "{page}", with: language.text(.practiceHomeComposer)),
                route: .shotSimulation
            )
            .accessibilityIdentifier("theoryT04.practice")

            LearnDocTextLink(
                title: language.text(.theoryNaturalAngle),
                subtitle: language.text(.theoryT04Rolling),
                route: .theoryPage(.t01)
            )
            LearnDocTextLink(
                title: language.text(.theoryTangent),
                subtitle: language.text(.theoryT04Curve),
                route: .theoryPage(.t03)
            )
            LearnDocTextLink(
                title: language.text(.practiceHomeSeparationChart),
                subtitle: language.text(.theoryT04Height),
                route: .separationAngleAtlas
            )
            .accessibilityIdentifier("theoryT04.separation")

            LearnDocText.footnote(language.text(.theoryT04Close))
        }
    }
}

// MARK: - 抽象图示：App 五档杆速谱

/// Five app reference values for cue tip speed, independent of the nine-point scale.
private extension StrokePhysics.SpeedLevel {
    func t04Label(in language: CueLanguage) -> String {
        switch self {
        case .soft: language.text(.theoryT04LevelSoft)
        case .mediumSoft: language.text(.theoryT04LevelMediumSoft)
        case .medium: language.text(.theoryT04LevelMedium)
        case .mediumHard: language.text(.theoryT04LevelMediumHard)
        case .hard: language.text(.theoryT04LevelHard)
        }
    }

    var t04Speed: String { String(format: "%.1f", velocity) }
}

private struct AppSpeedSpectrumFigure: View {
    @Environment(\.cueLanguage) private var language
    private let levels = StrokePhysics.SpeedLevel.allCases

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let maxV = CGFloat(levels.map(\.velocity).max() ?? 1)
            let barMaxH = h * 0.55
            let baseline = h * 0.79
            let slotW = w / CGFloat(levels.count)

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: BTRadius.md)
                    .fill(Color.btBGTertiary.opacity(0.45))

                Text(language.text(.theoryT04Chart))
                    .font(.btCaption2)
                    .foregroundStyle(.btTextSecondary)
                    .position(x: w * 0.50, y: h * 0.08)

                ForEach(Array(levels.enumerated()), id: \.element.id) { index, level in
                    let frac = CGFloat(level.velocity) / maxV
                    let barH = max(barMaxH * frac, h * 0.08)
                    let x = slotW * (CGFloat(index) + 0.5)
                    // Give wrapped level names their own slots so the bar baseline stays fixed.
                    Text(level.t04Speed)
                        .font(.btCaption2.monospacedDigit())
                        .foregroundStyle(.btTextSecondary)
                        .position(x: x, y: baseline - barH - 11)
                    RoundedRectangle(cornerRadius: BTRadius.sm)
                        .fill(Color.btPrimary.opacity(0.18 + 0.14 * frac))
                        .overlay(
                            RoundedRectangle(cornerRadius: BTRadius.sm)
                                .stroke(Color.btPrimary.opacity(0.55), lineWidth: 1)
                        )
                        .frame(width: slotW * 0.55, height: barH)
                        .position(x: x, y: baseline - barH / 2)
                    let label = level.t04Label(in: language)
                    // When the hyphen cannot fit at the end of the first line, stack the two words.
                    ViewThatFits(in: .horizontal) {
                        Text(label).fixedSize()
                        Text(label.replacingOccurrences(of: "-", with: "-\n")).fixedSize()
                        Text(label.replacingOccurrences(of: "-", with: "\n"))
                    }
                    .font(.btCaption.weight(.semibold))
                    .foregroundStyle(.btText)
                    .multilineTextAlignment(.center)
                    .frame(width: slotW, height: 38, alignment: .top)
                    .position(x: x, y: baseline + 23)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
    }

    private var accessibilitySummary: String {
        let parts = levels.map { level in
            language.text(.theoryT04Reading)
                .replacingOccurrences(of: "{level}", with: level.t04Label(in: language))
                .replacingOccurrences(of: "{speed}", with: level.t04Speed)
        }
        let readings = parts.joined(separator: language == .english ? ". " : "，")
        return language.text(.theoryT04Summary).replacingOccurrences(of: "{readings}", with: readings)
    }
}

#if DEBUG
#Preview("Light") {
    NavigationStack { TheoryT04View() }
}

#Preview("Dark") {
    NavigationStack { TheoryT04View() }
        .preferredColorScheme(.dark)
}
#endif
