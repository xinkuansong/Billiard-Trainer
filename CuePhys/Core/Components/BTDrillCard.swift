import SwiftUI

// MARK: - BTDrillCard (Horizontal Row — used in PlanList, FavoriteDrills, etc.)

struct BTDrillCard: View {
    @Environment(\.cueLanguage) private var language
    let drill: DrillContent
    let isFavorited: Bool
    var isUnlocked: Bool = false
    var onFavoriteTap: (() -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme

    private var level: DrillLevel {
        DrillLevel(rawValue: drill.level) ?? .L0
    }

    private var ballTypeLabel: String {
        drill.ballType.map { type in
            switch type {
            case "chinese8": return language.text(.libraryShortEight)
            case "nineBall": return language.text(.libraryNine)
            default: return language.text(.libraryAny)
            }
        }.joined(separator: "/")
    }

    var body: some View {
        HStack(spacing: Spacing.md) {
            BTDrillThumbnail(drill: drill)
                .frame(width: 64, height: 64)

            VStack(alignment: .leading, spacing: Spacing.xs) {
                let titleLayout = language == .english
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xs))
                    : AnyLayout(HStackLayout(spacing: Spacing.sm))
                titleLayout {
                    Text(CueDrillText.resolve(drill: drill, language: language).name)
                        .font(.btHeadline)
                        .foregroundStyle(drill.isPremium ? .btTextTertiary : .btText)
                        .fixedSize(horizontal: false, vertical: true)

                    if language != .english { Spacer(minLength: 0) }

                    BTLevelBadge(level: level, displayNameOverride: language.libraryLevel(level))
                }

                HStack(spacing: Spacing.xs) {
                    Text(ballTypeLabel)
                        .font(.btFootnote)
                        .foregroundStyle(.btTextSecondary)

                    Text("·")
                        .foregroundStyle(.btTextTertiary)

                    let rounds = TrainingDoseResolver.resolve(content: drill).totalRounds
                    Text(language.countText(rounds == 1 ? .libraryRoundOne : .libraryRoundMany, rounds))
                        .font(.btFootnote)
                        .foregroundStyle(.btTextSecondary)
                }
            }

            VStack {
                if drill.isPremium {
                    // F-ST-04: list row uses same PRO badge as grid cards.
                    BTProBadge(isUnlocked: isUnlocked)
                } else if let onFavoriteTap {
                    Button(action: onFavoriteTap) {
                        Image(systemName: isFavorited ? BTIcon.heartFilled : BTIcon.heart)
                            .font(.btCallout)
                            .foregroundStyle(isFavorited ? .btFavorite : .btTextTertiary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(language.text(isFavorited ? .libraryUnfavorite : .libraryFavorite))
                }

                Spacer()

                Image(systemName: BTIcon.chevronRight)
                    .font(.btCaption)
                    .foregroundStyle(.btTextTertiary)
            }
            .frame(maxHeight: .infinity)
        }
        .padding(Spacing.lg)
        .background(.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        // F-CL-02 / SPEC §6.5：行卡 Dark 描边对齐网格卡；只描边、禁阴影。
        .overlay(
            RoundedRectangle(cornerRadius: BTRadius.md)
                .stroke(Color.btSeparator, lineWidth: colorScheme == .dark ? 0.5 : 0)
        )
    }
}

// MARK: - BTDrillGridCard (2-Column Grid — DrillListView)

struct BTDrillGridCard: View {
    @Environment(\.cueLanguage) private var language
    let drill: DrillContent
    let isFavorited: Bool
    var isUnlocked: Bool = false
    /// Number of distinct saved entries for this drill and owner.
    var practiceCount: Int = 0
    var onFavoriteTap: (() -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme

    private var level: DrillLevel {
        DrillLevel(rawValue: drill.level) ?? .L0
    }

    private var tutorialKind: DrillTutorialKind? {
        DrillTutorialKindResolver.resolve(for: drill)
    }

    var body: some View {
        BTContentGridCard(
            title: CueDrillText.resolve(drill: drill, language: language).name,
            coverAspectRatio: 2.0,
            titleLineLimit: language == .english ? 4 : 2,
            titleMinHeight: 40,
            titleColor: .btText
        ) {
            tableArea
        } meta: {
            metaRow
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var tableArea: some View {
        BTBakedDrillTable(drillId: drill.id)
        .btThumbnailFrame(
            cornerRadius: BTRadius.md,
            topCornersOnly: true,
            showsStroke: false,
            colorScheme: colorScheme
        )
        .overlay(alignment: .topLeading) {
            if language == .english {
                Text(level.rawValue)
                    .font(.btCaption2)
                    .foregroundStyle(.white)
                    .padding(.horizontal, Spacing.sm)
                    .padding(.vertical, Spacing.xs)
                    .background(.black.opacity(0.45), in: Capsule())
                    .padding(Spacing.sm)
                    .accessibilityLabel(level.rawValue + " " + language.libraryLevel(level))
            } else {
                BTLevelBadge(level: level, onDarkSurface: true, displayNameOverride: language.libraryLevel(level))
                    .padding(Spacing.sm)
            }
        }
        .overlay(alignment: .topTrailing) {
            cardBadge
                .padding(Spacing.sm)
        }
    }

    private var metaRow: some View {
        let layout = language == .english && practiceCount > 0
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xs))
            : AnyLayout(HStackLayout(spacing: Spacing.xs))
        return layout {
            if !metaParts.isEmpty {
                Text(metaParts.joined(separator: " · "))
                    .font(.btCaption2)
                    .foregroundStyle(.btTextSecondary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .accessibilityLabel(metaParts.joined(separator: "，"))
            }
            if practiceCount > 0 {
                if language != .english { Spacer(minLength: 0) }
                BTPracticedBadge(count: practiceCount)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var metaParts: [String] {
        var parts: [String] = []
        if let tutorialKind {
            switch tutorialKind {
            case .singleShot: parts.append(language.text(.librarySingleBadge))
            case .multiShot: parts.append(language.text(.libraryMultiBadge))
            case .ruleset: parts.append(language.text(.libraryRuleBadge))
            }
        }
        return parts
    }

    @ViewBuilder
    private var cardBadge: some View {
        if drill.isPremium {
            BTProBadge(isUnlocked: isUnlocked)
        } else if let onFavoriteTap {
            Button(action: onFavoriteTap) {
                Image(systemName: isFavorited ? BTIcon.heartFilled : BTIcon.heart)
                    .font(.btFootnote14.weight(.medium))
                    .foregroundStyle(isFavorited ? .btFavorite : .white.opacity(0.9))
                    .frame(width: 30, height: 30)
                    .background(.black.opacity(0.35))
                    .clipShape(Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(BTPressableStyle.row)
            .accessibilityLabel(language.text(isFavorited ? .libraryUnfavorite : .libraryFavorite))
            .accessibilityValue(language.text(isFavorited ? .librarySaved : .libraryUnsaved))
            .accessibilityIdentifier("drill.favorite.\(drill.id)")
        }
    }

}

/// Brand-colored practice count beside the tutorial kind, without a badge surface.
struct BTPracticedBadge: View {
    @Environment(\.cueLanguage) private var language
    let count: Int

    var body: some View {
        HStack(spacing: 2) {
            Image(systemName: BTIcon.checkmark)
                .font(.btMicro.weight(.medium))
                .accessibilityHidden(true)
            Text(language.practiceCountLabel(count))
                .font(.btCaption2.weight(.medium))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
        .foregroundStyle(.btPrimary)
        .padding(.horizontal, Spacing.xs)
        .padding(.vertical, Spacing.xs)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(language.practiceCountLabel(count))
        .accessibilityIdentifier("drillCardPracticedBadge")
    }
}

// MARK: - BTDrillThumbnail (shared mini table or fallback icon)

struct BTDrillThumbnail: View {
    let drill: DrillContent
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        BTBakedDrillTable(drillId: drill.id)
            .btThumbnailFrame(
                cornerRadius: BTRadius.sm,
                topCornersOnly: false,
                showsStroke: true,
                colorScheme: colorScheme
            )
    }
}

// MARK: - Previews

private let previewSample = DrillContent(
    id: "drill_c001", nameZh: "半台直线球", nameEn: "Half-Table Straight",
    category: "accuracy", subcategory: "straight", ballType: ["chinese8"],
    level: "L0", difficulty: 1, isPremium: false,
    description: "测试", coachingPoints: ["1"], standardCriteria: "15球进10球",
    sets: .init(defaultSets: 3, defaultBallsPerSet: 15),
    animation: DrillAnimation(
        cueBall: BallAnimation(start: CanvasPoint(x: 0.5, y: 0.25), path: [PathPoint(x: 0.5, y: 0.45)]),
        targetBall: BallAnimation(start: CanvasPoint(x: 0.5, y: 0.43), path: [PathPoint(x: 0.5, y: 0.5268)]),
        pocket: "bottomCenter", cueDirection: CanvasPoint(x: 0.5, y: 0.0)
    ),
    tutorial: DrillTutorial(sections: [
        TutorialSection(
            title: "技术原理",
            content: "",
            items: [TutorialItem(label: "要点", text: "直线")]
        )
    ])
)

private let previewPremium = DrillContent(
    id: "drill_c099", nameZh: "高级蛇彩清台路线", nameEn: "Advanced Runout",
    category: "combined", subcategory: "runout", ballType: ["chinese8"],
    level: "L3", difficulty: 4, isPremium: true,
    description: "测试", coachingPoints: ["1"], standardCriteria: "清台",
    sets: .init(defaultSets: 2, defaultBallsPerSet: 15),
    animation: DrillAnimation(
        cueBall: BallAnimation(start: CanvasPoint(x: 0.3, y: 0.15), path: [PathPoint(x: 0.7, y: 0.35)]),
        targetBall: BallAnimation(start: CanvasPoint(x: 0.7, y: 0.33), path: [PathPoint(x: 0.95, y: 0.5)]),
        pocket: "topRight", cueDirection: CanvasPoint(x: 0.7, y: 0.0)
    ),
    tutorial: DrillTutorial(sections: [
        TutorialSection(title: "动作要领", content: "legacy pure text"),
        TutorialSection(title: "常见错误", content: "legacy"),
        TutorialSection(title: "进阶变化", content: "legacy"),
        TutorialSection(title: "练习建议", content: "legacy")
    ])
)

#Preview("Row Card") {
    VStack(spacing: Spacing.sm) {
        BTDrillCard(drill: previewSample, isFavorited: false, onFavoriteTap: {})
        BTDrillCard(drill: previewPremium, isFavorited: false)
    }
    .padding()
    .background(.btBG)
}

#Preview("Grid Card Light") {
    let columns = [GridItem(.flexible(), spacing: Spacing.md), GridItem(.flexible())]
    LazyVGrid(columns: columns, spacing: Spacing.md) {
        BTDrillGridCard(drill: previewSample, isFavorited: false, onFavoriteTap: {})
        BTDrillGridCard(drill: previewPremium, isFavorited: false, practiceCount: 10)
        BTDrillGridCard(drill: previewSample, isFavorited: true, practiceCount: 10, onFavoriteTap: {})
    }
    .padding()
    .background(.btBG)
}

#Preview("Grid Card Dark") {
    let columns = [GridItem(.flexible(), spacing: Spacing.md), GridItem(.flexible())]
    LazyVGrid(columns: columns, spacing: Spacing.md) {
        BTDrillGridCard(drill: previewSample, isFavorited: false, onFavoriteTap: {})
        BTDrillGridCard(drill: previewPremium, isFavorited: false, practiceCount: 10)
    }
    .padding()
    .background(.btBG)
    .preferredColorScheme(.dark)
}


/// Template metadata wraps as a group instead of shrinking card titles or badge text.
struct BTTemplateStatusRow: View {
    @Environment(\.cueLanguage) private var language
    let isScheduled: Bool
    let practiceCount: Int

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.sm) {
                if isScheduled { scheduledBadge }
                if practiceCount > 0 { countLabel }
            }
            .fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                if isScheduled { scheduledBadge }
                if practiceCount > 0 { countLabel }
            }
        }
    }

    private var scheduledBadge: some View {
        badge(language.text(.homeTemplateScheduled), icon: BTIcon.checkmarkCircle)
    }

    private var countLabel: some View {
        badge(language.practiceCountLabel(practiceCount), icon: "chart.bar.fill")
            .monospacedDigit()
    }

    private func badge(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.btCaption2)
            .foregroundStyle(.btPrimary)
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, Spacing.xs / 2)
            .background(Color.btPrimaryMuted)
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.xs))
            .fixedSize()
    }

}


/// Keep the DR-113 title band compact. Extend each target into reserved top
/// padding only, never into the first drill row or a sibling action.
private enum TemplateHeaderMetrics {
    static let band: CGFloat = 24
    static let extra: CGFloat = 44 - band
}

struct BTTemplateMenuIcon: View {
    var body: some View {
        Image(systemName: BTIcon.menuCircle)
            .font(.btCallout)
            .foregroundStyle(.btTextTertiary)
            .frame(width: 44, height: TemplateHeaderMetrics.band)
            .padding(.top, TemplateHeaderMetrics.extra)
            .contentShape(Rectangle())
    }
}

/// Shared template shelf card. The menu only reserves space beside the title.
struct BTTemplateCard<Management: View>: View {
    @Environment(\.cueLanguage) private var language
    let planID: UUID
    let issueNumber: Int
    let title: String
    let actionNames: [String]
    let isScheduled: Bool
    let practiceCount: Int
    let editIdentifier: String
    let onEdit: () -> Void
    @ViewBuilder var management: () -> Management

    var body: some View {
        BTTemplateHeaderLayout {
            Button(action: onEdit) {
                CustomPlanThumbnail(planId: planID, issueNumber: issueNumber, side: nil)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(editLabel)
            .accessibilityIdentifier("\(editIdentifier).cover")

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 0) {
                    Button(action: onEdit) {
                        Text(title)
                            .font(.btTitleMedium)
                            .foregroundStyle(.btText)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: TemplateHeaderMetrics.band, alignment: .leading)
                            .padding(.top, TemplateHeaderMetrics.extra)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("\(editIdentifier).title")
                    // Menu is a sibling, never overlaid on another button's hit area.
                    management()
                }
                .padding(.top, -TemplateHeaderMetrics.extra)
                Button(action: onEdit) {
                    VStack(alignment: .leading, spacing: Spacing.sm) {
                        actionColumns
                        BTTemplateStatusRow(isScheduled: isScheduled, practiceCount: practiceCount)
                            .accessibilityIdentifier("\(editIdentifier).status")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(detailLabel)
                .accessibilityIdentifier(editIdentifier)
            }
        }
        .padding([.horizontal, .bottom], Spacing.md)
        .padding(.top, TemplateHeaderMetrics.extra)
        .background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
    }

    private var editLabel: String {
        language.text(.homeEditTemplate).replacingOccurrences(of: "{title}", with: title)
    }

    private var detailLabel: String {
        let separator = language == .english ? ", " : "，"
        let actions = actionNames.isEmpty ? language.text(.homeTemplateEmpty)
            : actionNames.joined(separator: language == .english ? ", " : "、")
        var parts = [editLabel, actions]
        if practiceCount > 0 { parts.append(language.practiceCountLabel(practiceCount)) }
        return parts.joined(separator: separator)
    }

    private var actionColumns: some View {
        ViewThatFits(in: .horizontal) {
            Grid(alignment: .topLeading, horizontalSpacing: Spacing.md, verticalSpacing: Spacing.sm) {
                ForEach(0..<max(3, (actionNames.count + 1) / 2), id: \.self) { row in
                    GridRow {
                        actionCell(row * 2, reserveColumn: true)
                        actionCell(row * 2 + 1, reserveColumn: true)
                    }
                }
            }
            .fixedSize(horizontal: true, vertical: true)
            VStack(alignment: .leading, spacing: Spacing.sm) {
                ForEach(0..<max(3, actionNames.count), id: \.self) { index in
                    actionCell(index)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .font(.btFootnote)
        .foregroundStyle(.btTextSecondary)
    }

    private func actionCell(_ index: Int, reserveColumn: Bool = false) -> some View {
        let hasAction = actionNames.indices.contains(index)
        let empty = actionNames.isEmpty && index == 0
        return HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            Circle().fill(Color.btPrimary).frame(width: 5, height: 5)
                .opacity(hasAction ? 1 : 0)
                .accessibilityHidden(true)
            ZStack(alignment: .leading) {
                if reserveColumn {
                    // Use the original seven-glyph minimum. Longer names
                    // determine their own ideal width before the one-column fallback.
                    Text("近台小角度进球").hidden().accessibilityHidden(true)
                }
                if hasAction {
                    Text(actionNames[index])
                        .accessibilityIdentifier("\(editIdentifier).action.\(index)")
                } else if empty {
                    Text(language.text(.homeTemplateEmpty))
                } else {
                    Text(" ").hidden()
                }
            }
        }
        .accessibilityHidden(!hasAction && !empty)
    }

}

/// Reserve the text's measured width first, then enlarge the square cover up to 112pt.
/// A narrow host can grow vertically; it never shrinks the action typography.
private struct BTTemplateHeaderLayout: Layout {
    private func dimensions(_ proposal: ProposedViewSize, _ subviews: Subviews) -> (CGFloat, CGFloat, CGFloat) {
        let textWidth = subviews[1].sizeThatFits(.unspecified).width
        let width = proposal.width ?? (112 + Spacing.sm + textWidth)
        let cover = min(112, max(44, width - Spacing.sm - textWidth))
        let text = subviews[1].sizeThatFits(ProposedViewSize(width: width - cover - Spacing.sm, height: nil))
        return (width, cover, max(cover, text.height))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let (width, _, height) = dimensions(proposal, subviews)
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (_, cover, _) = dimensions(ProposedViewSize(width: bounds.width, height: nil), subviews)
        subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.minY), anchor: .topLeading,
                          proposal: ProposedViewSize(width: cover, height: cover))
        subviews[1].place(at: CGPoint(x: bounds.minX + cover + Spacing.sm, y: bounds.minY),
                          anchor: .topLeading,
                          proposal: ProposedViewSize(width: bounds.width - cover - Spacing.sm, height: nil))
    }
}
