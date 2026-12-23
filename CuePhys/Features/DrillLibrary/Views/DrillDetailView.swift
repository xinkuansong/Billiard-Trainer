import SwiftUI
import SwiftData
import UIKit

extension CueDrillText {
    /// Use the smallest phone's title budget on both screens so rotating
    /// while reading never inserts or removes a heading above the scroll position.
    func needsFullHeading(in language: CueLanguage) -> Bool {
        guard isLocalized, language == .english else { return false }
        // Match btHeadline and leave 96 pt on each side for the native items.
        let font = UIFont.systemFont(ofSize: 17, weight: .semibold)
        return (name as NSString).size(withAttributes: [.font: font]).width > 375 - 2 * 96
    }
}

struct DrillDetailView: View {
    @Environment(\.cueLanguage) private var language
    @Environment(\.dynamicTypeSize) private var typeSize
    let drillId: String
    let ownerKey: String

    @State private var trainingWriteAction = TrainingForegroundAction()
    @State private var pendingFavoriteIDs: Set<String> = []
    @State private var drill: DrillContent?
    @State private var didFinishLoading = false
    @State private var showSubscription = false
    @State private var showTutorial = false
    /// 「上手试打」push（试打模式方案 §1.6：入口直进试打页，不做预览页）。
    @State private var tryoutDestination: TryoutDestination?
    /// 试打球形集合（D4，与视频示范同源；空 = 无序列，回退 shotIntent 球局）。
    @State private var tryoutFormations: [DrillTryoutFormation] = []
    /// 多球形选择 sheet（>1 个球形时弹出，单球形直进）。
    /// 用 item 承载列表快照：iOS 26 上 `.sheet(isPresented:)` 内容闭包会以陈旧
    /// state 求值（tryoutFormations 渲染为空，B4 发现，c042/c053 均复现）。
    @State private var formationPicker: FormationPickerPayload?
    /// E15：加入训练（自定义计划 / 今日训练）选择 sheet。
    @State private var showAddToTraining = false
    @State private var toast: BTToastMessage?

    private struct TryoutDestination: Hashable {
        let id = UUID()
        let drill: DrillContent
        let formation: DrillTryoutFormation?
        static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
        func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }

    /// sheet(item:) 载荷：球形列表快照。
    private struct FormationPickerPayload: Identifiable {
        let id = UUID()
        let formations: [DrillTryoutFormation]
    }
    @Query private var favorites: [DrillFavorite]
    @Query(sort: \CustomPlan.createdAt, order: .reverse) private var customPlans: [CustomPlan]
    @Query private var activePlans: [UserActivePlan]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @EnvironmentObject private var subscriptionManager: SubscriptionManager

    init(drillId: String, ownerKey: String = DeviceGuestIdentity.ownerKey()) {
        self.drillId = drillId
        self.ownerKey = ownerKey
        _favorites = Query(filter: #Predicate { $0.ownerKey == ownerKey })
        _customPlans = Query(
            filter: #Predicate { $0.ownerKey == ownerKey },
            sort: \CustomPlan.createdAt,
            order: .reverse
        )
        _activePlans = Query(filter: #Predicate { $0.ownerKey == ownerKey })
    }

    private var isFavorited: Bool {
        favorites.contains { $0.drillId == drillId }
    }

    private var isLocked: Bool {
        guard let drill else { return false }
        return drill.isPremium && !subscriptionManager.isPremium
    }

    var body: some View {
        let display = drill.map { CueDrillText.resolve(drill: $0, language: language) }
        let details = display?.details(for: .landscape)
        let title = display?.name ?? language.text(.libraryTitle)
        let showHeading = display?.needsFullHeading(in: language) == true
        ZStack(alignment: .bottom) {
            ScrollView {
                if let drill {
                    VStack(alignment: .leading, spacing: Spacing.xxl) {
                        tableSection(drill)

                        VStack(alignment: .leading, spacing: Spacing.sm) {
                            if showHeading {
                                Text(title)
                                    .font(.btTitle2)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityAddTraits(.isHeader)
                                    .accessibilityIdentifier("drillDetail.fullTitle")
                            }
                            tagsRow(drill)

                            // F-DD-01：露出 Bundle 已有 description（转化页信息权重）。
                            if display?.isFallback == true {
                                Text(language.text(.libraryFallback))
                                    .font(.btCaption)
                                    .foregroundStyle(.btTextSecondary)
                            }
                            Text(details?.description ?? DrillCopyDisplay.text(drill.description, drillID: drill.id,
                                field: "description", orientation: .landscape))
                                .font(.btSubheadline)
                                .foregroundStyle(.btTextSecondary)
                                .accessibilityIdentifier("drillDetail.description")
                                .lineSpacing(3)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, Spacing.xs)

                            Divider()
                                .padding(.top, Spacing.xs)
                        }
                        .padding(.horizontal, Spacing.lg)

                        if isLocked {
                            // F-DD-04/09：锁态紧凑预览、不露假「查看精讲」；不改 isPremium 门槛。
                            BTPremiumLock(mode: .progressive(visibleItems: 1), onSubscribeTap: {
                                showSubscription = true
                            }) {
                                coachingSection(drill, details: details, includeTutorialCTA: false, maxPoints: 2)
                            }
                        } else {
                            coachingSection(drill, details: details, includeTutorialCTA: true)
                            trainingRequirementsSection(drill, details: details)
                        }

                        loadRadarSection(drill)
                    }
                    .padding(.bottom, Spacing.lg)
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else if didFinishLoading {
                    BTEmptyState(
                        icon: "exclamationmark.triangle",
                        title: language.text(.libraryUnavailable),
                        subtitle: language.text(.libraryUnavailableHint)
                    )
                    .accessibilityIdentifier("drillDetail.unavailable")
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 400)
                }
            }
            .background(.btBG)

            .safeAreaInset(edge: .bottom, spacing: 0) {
                if drill != nil {
                    bottomBar
                        .frame(maxWidth: .infinity)
                        .btTrainingPillObstacle()
                }
            }

            if let toast {
                BTToastBanner(message: toast)
            }
        }
        .background { DailyTableOrientation(landscape: false, allowsTabletRotation: true) }
        #if DEBUG
        .background {
            CueLocalizedBackItem(label: language.text(.back))
                .frame(width: 0, height: 0)
        }
        #endif
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        // 绿色标题需要实色底，避免滚动时与下方台呢混在一起（UR-20260529 U-06）。
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarBackground(Color.btBG, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(showHeading ? language.text(.libraryTitle) : title)
                    .accessibilityLabel(Text(title))
                    .font(.btHeadline)
                    .foregroundStyle(.btPrimary)
                    .lineLimit(1)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    toggleFavorite()
                } label: {
                    Image(systemName: isFavorited ? "heart.fill" : "heart")
                        .foregroundStyle(isFavorited ? .btFavorite : .btTextSecondary)
                        .contentTransition(.symbolEffect(.replace))
                        .symbolEffect(.bounce, value: isFavorited)
                }
                .accessibilityLabel(language.text(isFavorited ? .libraryUnfavorite : .libraryFavorite))
                .accessibilityIdentifier("drillDetail.favorite")
            }
        }
        .task {
            await loadDrill()
        }
        .navigationDestination(isPresented: $showTutorial) {
            if let drill {
                DrillTutorialView(drill: drill)
            }
        }
        .navigationDestination(item: $tryoutDestination) { destination in
            ProAccessGate(requiresPremium: destination.drill.isPremium) {
                PositionPlayComposerView(sourceDrill: destination.drill, tryoutFormation: destination.formation)
            }
        }
        .sheet(item: $formationPicker) { payload in
            formationPickerSheet(payload.formations)
        }
        .sheet(isPresented: $showAddToTraining) {
            if let drill {
                AddDrillToTrainingSheet(
                    drill: drill,
                    customPlans: customPlans,
                    onAddToToday: { addDrillToToday(drill) },
                    onAddToPlan: { plan in
                        addDrill(drill, to: plan)
                    },
                    onCreatePlan: { name in
                        createPlan(name: name, drill: drill, activateAsToday: false)
                    }
                )
            }
        }
        .sheet(isPresented: $showSubscription) {
            SubscriptionView()
                .environmentObject(subscriptionManager)
        }
    }

    // MARK: - Table Canvas

    private func tableSection(_ drill: DrillContent) -> some View {
        // 留一点点横向内边距（8pt），露出的是页面浅灰背景而非球台绿边——
        // 绿边已由 DrillSceneView 的相框比例(1.81)+取景(0.77)消除，与此 padding 无关。
        // 「上手试打」仅底栏（DR-057）；锁态底栏为「解锁 Pro」。
        DrillSceneView(drill: drill, preferencePage: .drillDetailPreview)
            .padding(.horizontal, Spacing.sm)
    }

    // MARK: - Tryout entry（D4：球形与视频示范同源）

    /// 解锁态入口：>1 个球形弹选择，单球形/无序列直进。
    private func startTryout() {
        guard let drill, subscriptionManager.accessDecision(requiresPremium: drill.isPremium) == .allowed else {
            showSubscription = true
            return
        }
        tryoutFormations = DrillTryoutBoardStore.formations(for: drillId)
        if tryoutFormations.count > 1 {
            formationPicker = FormationPickerPayload(formations: tryoutFormations)
        } else {
            tryoutDestination = .init(drill: drill, formation: tryoutFormations.first)
        }
    }

    /// 多球形选择 sheet：球形名 + 杆数，选中即进试打页（暗材质，与试打页衔接）。
    private func formationPickerSheet(_ formations: [DrillTryoutFormation]) -> some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(formations.enumerated()), id: \.element.id) { index, formation in
                        Button {
                            guard let drill else { return }
                            formationPicker = nil
                            tryoutDestination = .init(drill: drill, formation: formation)
                        } label: {
                            HStack(spacing: Spacing.md) {
                                Text("\(index + 1)")
                                    .font(.btCTALabelRounded.weight(.bold))
                                    .foregroundStyle(.btPrimary)
                                    .frame(width: 28, height: 28)
                                    .background(Circle().fill(Color.btPrimary.opacity(0.14)))
                                VStack(alignment: .leading, spacing: 2) {
                                    // 序号制展示名，与录入/示意图切换器同一口径。
                                    Text(language.countText(.planDetailLayout, index + 1))
                                        .font(.btBody)
                                        .foregroundStyle(.btText)
                                    let shots = language.countText(formation.stepCount == 1 ? .libraryShotOne : .libraryShotMany, formation.stepCount)
                                    let balls = language.countText(formation.objectBallCount == 1 ? .libraryBallOne : .libraryBallMany, formation.objectBallCount)
                                    Text(shots + " · " + balls)
                                        .font(.btCaption2)
                                        .foregroundStyle(.btTextSecondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.btCaption2)
                                    .foregroundStyle(.btTextTertiary)
                            }
                            .padding(.horizontal, Spacing.lg)
                            .padding(.vertical, Spacing.md)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("tryoutFormation_\(index)")

                        if index < formations.count - 1 {
                            Divider().padding(.leading, Spacing.lg + 28 + Spacing.md)
                        }
                    }
                }
                .padding(.vertical, Spacing.sm)
            }
            .navigationTitle(language.text(.libraryLayout))
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
    }

    // MARK: - Tags Row

    private func gameName(_ game: String) -> String {
        switch game {
        case "chinese8", "8ball": language.text(.libraryEight)
        case "snooker": language.text(.historySnooker)
        case "nineBall", "pool9", "9ball": language.text(.libraryNine)
        case "universal": language.text(.libraryAny)
        default: game
        }
    }

    private func categoryName(_ key: String) -> String {
        DrillCategory(rawValue: key).map(language.libraryCategory) ?? key
    }

    private func tagsRow(_ drill: DrillContent) -> some View {
        let level = DrillLevel(rawValue: drill.level) ?? .L0
        return MetadataLayout(spacing: Spacing.sm) {
            BTLevelBadge(level: level, displayNameOverride: language.libraryLevel(level))

            ForEach(drill.ballType, id: \.self) { ball in
                Text(gameName(ball))
                    .font(.btCaption2)
                    .foregroundStyle(.btTextAnnotation)
                    .padding(.horizontal, Spacing.md)
                    .padding(.vertical, Spacing.xs)
                    .background(.btBGTertiary)
                    .clipShape(Capsule())
            }

            Text(categoryName(drill.category))
                .font(.btCaption2)
                .foregroundStyle(.btTextAnnotation)
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.xs)
                .background(.btBGTertiary)
                .clipShape(Capsule())

            // 副分类只影响浏览和筛选。用空心边框区分主次，保留小字对比度。
            ForEach(drill.secondaryCategories ?? [], id: \.self) { secondary in
                Text(categoryName(secondary))
                    .font(.btCaption2)
                    .foregroundStyle(.btTextAnnotation)
                    .padding(.horizontal, Spacing.md)
                    .padding(.vertical, Spacing.xs)
                    .overlay(Capsule().stroke(Color.btSeparator, lineWidth: 1))
                    .accessibilityLabel(language.libraryTitle(.librarySecondary, categoryName(secondary)))
            }
        }
    }

    /// Keep the leading level badge on the left and right-align each wrapped row of tags.
    private struct MetadataLayout: Layout {
        let spacing: CGFloat

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            arrangement(width: proposal.width, subviews: subviews).size
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            let layout = arrangement(width: bounds.width, subviews: subviews)
            for (subview, frame) in zip(subviews, layout.frames) {
                subview.place(
                    at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(frame.size)
                )
            }
        }

        private func arrangement(width proposedWidth: CGFloat?, subviews: Subviews) -> (size: CGSize, frames: [CGRect]) {
            let idealSizes = subviews.map { $0.sizeThatFits(.unspecified) }
            let idealWidth = idealSizes.reduce(0) { $0 + $1.width }
                + spacing * CGFloat(max(0, subviews.count - 1))
            let width = max(0, proposedWidth.flatMap { $0.isFinite ? $0 : nil } ?? idealWidth)
            var frames: [CGRect] = []
            var x: CGFloat = 0
            var y: CGFloat = 0
            var rowHeight: CGFloat = 0

            for (index, subview) in subviews.enumerated() {
                let size = subview.sizeThatFits(
                    ProposedViewSize(width: min(idealSizes[index].width, width), height: nil)
                )
                if x > 0, x + size.width > width {
                    x = 0
                    y += rowHeight + spacing
                    rowHeight = 0
                }
                frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
                x += size.width + spacing
                rowHeight = max(rowHeight, size.height)
            }

            // Shift tags as a group per row, leaving the first (level) subview in place.
            var rowStart = 1
            while rowStart < frames.count {
                var rowEnd = rowStart + 1
                while rowEnd < frames.count, frames[rowEnd].minY == frames[rowStart].minY {
                    rowEnd += 1
                }
                let offset = max(0, width - frames[rowEnd - 1].maxX)
                for index in rowStart..<rowEnd {
                    frames[index].origin.x += offset
                }
                rowStart = rowEnd
            }

            return (CGSize(width: width, height: y + rowHeight), frames)
        }
    }

    // MARK: - Coaching Points

    /// - Parameters:
    ///   - includeTutorialCTA: 解锁态才露「查看精讲」（F-DD-04：锁态不露假按钮）。
    ///   - maxPoints: 锁态 progressive 预览收束点数（F-DD-09）；`nil` = 全部。
    private func coachingSection(
        _ drill: DrillContent,
        details: CueDrillText.Details?,
        includeTutorialCTA: Bool,
        maxPoints: Int? = nil
    ) -> some View {
        let points: [(offset: Int, element: String)] = {
            let enumerated = Array(drill.coachingPoints.enumerated())
            if let maxPoints { return Array(enumerated.prefix(maxPoints)) }
            return enumerated
        }()

        return VStack(alignment: .leading, spacing: Spacing.md) {
            // DR-057：精讲为标题行 trailing 文字链，避免卡内再造主色全宽钮与底栏 CTA 抢权。
            HStack(alignment: .center, spacing: Spacing.sm) {
                Text(language.text(.libraryPoints))
                    .font(.btHeadline)
                    .foregroundStyle(.btText)

                Spacer(minLength: Spacing.sm)

                if includeTutorialCTA, drill.tutorial != nil {
                    Button {
                        showTutorial = true
                    } label: {
                        HStack(spacing: 2) {
                            Text(language.text(.libraryGuide))
                                .font(.btCallout)
                            Image(systemName: BTIcon.chevronRight)
                                .font(.btCaption.weight(.semibold))
                        }
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                        .foregroundStyle(.btPrimary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(language.text(.libraryGuide))
                    .accessibilityIdentifier("drillDetail.guide")
                }
            }

            VStack(alignment: .leading, spacing: Spacing.sm) {
                ForEach(points, id: \.offset) { index, point in
                    HStack(alignment: .top, spacing: Spacing.sm) {
                        Text("\(index + 1)")
                            .font(.btCaption2)
                            .foregroundStyle(.white)
                            .frame(width: 20, height: 20)
                            .background(.btPrimary)
                            .clipShape(Circle())

                        Text(details?.coachingPoints[index] ?? DrillCopyDisplay.text(point, drillID: drill.id,
                            field: "coachingPoints[\(index)]", orientation: .landscape))
                            .font(.btCallout)
                            .foregroundStyle(.btText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(includeTutorialCTA ? Spacing.lg : Spacing.md)
        .background(.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        .overlay {
            RoundedRectangle(cornerRadius: BTRadius.md)
                .stroke(Color.btSeparator, lineWidth: colorScheme == .dark ? 0.5 : 0)
        }
        .padding(.horizontal, Spacing.lg)
    }

    // MARK: - Training Requirements

    /// 达标目标与建议训练量同属「怎么练」。六轴负荷不在此卡（见页底雷达，DR-071）。
    /// 长目标使用全宽纵向排版，不再与短数值强行二等分。
    private func trainingRequirementsSection(_ drill: DrillContent, details: CueDrillText.Details?) -> some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            Text(language.text(.libraryRequirements))
                .font(.btHeadline)
                .foregroundStyle(.btText)

            VStack(alignment: .leading, spacing: Spacing.xs) {
                Label(language.text(.libraryGoal), systemImage: BTIcon.target)
                    .font(.btCaption)
                    .foregroundStyle(.btTextSecondary)

                standardCriteriaView(details?.standardCriteria ?? DrillCopyDisplay.text(drill.standardCriteria, drillID: drill.id,
                    field: "standardCriteria", orientation: .landscape))
                    .accessibilityIdentifier("drillDetail.criteria")
            }

            Divider()

            suggestedDoseSection(drill)
        }
        .padding(Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        .overlay {
            RoundedRectangle(cornerRadius: BTRadius.md)
                .stroke(Color.btSeparator, lineWidth: colorScheme == .dark ? 0.5 : 0)
        }
        .padding(.horizontal, Spacing.lg)
        .accessibilityIdentifier("trainingRequirementsSection")
    }

    @ViewBuilder
    private func standardCriteriaView(_ criteria: String) -> some View {
        let items = criteria.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        if items.count > 1 {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                ForEach(items.indices, id: \.self) { index in
                    HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                        Text("\(index + 1).")
                            .monospacedDigit()
                            .fixedSize()
                        Text(items[index])
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .font(.btCallout)
            .foregroundStyle(.btText)
            .lineSpacing(3)
        } else {
            Text(criteria)
                .font(.btCallout)
                .foregroundStyle(.btText)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// 建议训练量：逐球形一行（v34 R10 紧凑口径：球形名 + 模式标签 + m × n），
    /// 末行合计以杆计（各行不再含总量，此处是总量唯一出处）。
    @ViewBuilder
    private func suggestedDoseSection(_ drill: DrillContent) -> some View {
        let options = TrainingDoseResolver.formationOptions(forDrillId: drill.id)
        let resolved = TrainingDoseResolver.resolve(content: drill, formationOptions: options)
        let lines = resolved.suggestedDoseLines()
        let totalText = lines.isEmpty ? nil : language.countText(
            resolved.totalBalls == 1 ? .libraryTotalOne : .libraryTotalMany, resolved.totalBalls
        )

        VStack(alignment: .leading, spacing: Spacing.sm) {
            Label(language.text(.libraryDose), systemImage: "square.stack.3d.up")
                .font(.btCaption)
                .foregroundStyle(.btTextSecondary)

            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                let mode = resolved.groups[index].mode
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                        doseLabels(index: index, mode: mode, factors: line.text)
                    }
                    .fixedSize(horizontal: true, vertical: true)
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        doseLabels(index: index, mode: mode, factors: line.text)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let totalText {
                Text(totalText)
                    .font(.btCallout)
                    .foregroundStyle(.btTextSecondary)
                    .monospacedDigit()
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("suggestedDoseSection")
    }

    @ViewBuilder
    private func doseLabels(index: Int, mode: DrillContent.DoseMode?, factors: String) -> some View {
        Text(language.countText(.planDetailLayout, index + 1))
            .font(.btFootnote)
            .foregroundStyle(.btTextSecondary)
            .frame(minWidth: 44, alignment: .leading)
        if let mode {
            Text(language.text(mode == .sequence ? .planDetailSequence : .planDetailRepeat))
                .font(.btFootnote)
                .foregroundStyle(.btTextTertiary)
        }
        Text(factors)
            .font(.btBodyMedium)
            .foregroundStyle(.btText)
            .monospacedDigit()
    }

    /// 页底六轴雷达。数据 = drill 代表分；展示分 = 存储分 + 1（1–5）。无 load 时仍画网格、不崩。
    private func loadRadarSection(_ drill: DrillContent) -> some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.libraryRadar))
                .font(.btHeadline)
                .foregroundStyle(.btText)

            BTLoadRadarChart(load: drill.load)
        }
        .padding(Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        .overlay {
            RoundedRectangle(cornerRadius: BTRadius.md)
                .stroke(Color.btSeparator, lineWidth: colorScheme == .dark ? 0.5 : 0)
        }
        .padding(.horizontal, Spacing.lg)
        .accessibilityIdentifier("loadRadarSection")
    }

    // MARK: - Bottom Bar（E15：恢复「加入训练」且接线落库）

    private var bottomBar: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Spacing.sm))
            : AnyLayout(HStackLayout(spacing: Spacing.md))
        return layout {
            if isLocked {
                Button { showSubscription = true } label: {
                    BTProUnlockLabel()
                }
                .buttonStyle(BTButtonStyle.goldFilled)
                .accessibilityIdentifier("unlockProButton")
            } else {
                Button {
                    showAddToTraining = true
                } label: {
                    HStack(spacing: Spacing.xs) {
                        Image(systemName: "plus.circle")
                            .font(.btFootnote14)
                        Text(language.text(.libraryAdd))
                    }
                }
                .buttonStyle(BTButtonStyle.wrappingPrimary)
                .accessibilityIdentifier("addToTrainingButton")

                Button { startTryout() } label: {
                    HStack(spacing: Spacing.xs) {
                        Image(systemName: BTIcon.playCircleFilled)
                            .font(.btFootnote14)
                        Text(language.text(.libraryTry))
                    }
                }
                .buttonStyle(BTButtonStyle.wrappingPrimary)
                .accessibilityIdentifier("bottomTryoutButton")
            }
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
        .background(Color.btBG.opacity(0.8))
        .background(.ultraThinMaterial)
    }

    // MARK: - Add to training (E15)

    private func addDrill(_ drill: DrillContent, to plan: CustomPlan) {
        guard TrainingWriteAdmission.ownsAdmission(in: modelContext.container) else {
            trainingWriteAction.submit(context: modelContext, ownerKey: ownerKey) { addDrill(drill, to: plan) }
            return
        }
        do {
            let result = try DrillTrainingPlanService.addDrill(drill, to: plan, context: modelContext)
            showAddToTraining = false
            flashAddResult(result)
        } catch let error as ProContentAccess.Failure {
            BTToast.present(language.text(error.messageKey), tone: .warning) { toast = $0 }
        } catch {
            BTToast.present(language.text(.planDetailAddFailed), tone: .error) { toast = $0 }
        }
    }

    private func addDrillToToday(_ drill: DrillContent) {
        guard TrainingWriteAdmission.ownsAdmission(in: modelContext.container) else {
            trainingWriteAction.submit(context: modelContext, ownerKey: ownerKey) { addDrillToToday(drill) }
            return
        }
        do {
            let result = try TodayTrainingScheduleService(context: modelContext).addLibraryDrill(
                id: drill.id, title: drill.nameZh, ownerKey: ownerKey
            )
            showAddToTraining = false
            switch result {
            case .added: BTToast.present(language.text(.homeAddedLesson)) { toast = $0 }
            case .alreadyPresent: BTToast.present(language.text(.homeAlreadyScheduled), tone: .info) { toast = $0 }
            }
        } catch let error as ProContentAccess.Failure {
            BTToast.present(language.text(error.messageKey), tone: .warning) { toast = $0 }
        } catch {
            BTToast.present(language.text(.planDetailAddFailed), tone: .error) { toast = $0 }
        }
    }

    private func createPlan(name: String, drill: DrillContent, activateAsToday: Bool) {
        guard TrainingWriteAdmission.ownsAdmission(in: modelContext.container) else {
            trainingWriteAction.submit(context: modelContext, ownerKey: ownerKey) { createPlan(name: name, drill: drill, activateAsToday: activateAsToday) }
            return
        }
        do {
            let (_, result) = try DrillTrainingPlanService.createPlan(
                name: name,
                drill: drill,
                activateAsToday: activateAsToday,
                context: modelContext
            )
            showAddToTraining = false
            flashAddResult(result)
        } catch let error as ProContentAccess.Failure {
            BTToast.present(language.text(error.messageKey), tone: .warning) { toast = $0 }
        } catch DrillTrainingPlanService.ServiceError.emptyName {
            BTToast.present(language.text(.libraryNewName), tone: .warning) { toast = $0 }
        } catch {
            BTToast.present(language.text(.libraryCreationFailed), tone: .error) { toast = $0 }
        }
    }

    private func flashAddResult(_ result: DrillTrainingPlanService.AddResult) {
        let text: String
        switch result {
        case .added(let planName, let appearsInToday):
            text = appearsInToday
                ? language.libraryTitle(.libraryAddedToday, planName)
                : language.libraryTitle(.libraryAdded, planName)
        case .alreadyPresent(let planName, let appearsInToday):
            text = appearsInToday
                ? language.libraryTitle(.libraryInToday, planName)
                : language.libraryTitle(.libraryInPlan, planName)
        }
        BTToast.present(text, tone: .success) { toast = $0 }
    }

    // MARK: - Helpers

    private func loadDrill() async {
        defer { didFinishLoading = true }
        let service = DrillContentService.shared
        drill = await service.loadDrillFromBundle(id: drillId)
    }

    private func toggleFavorite() {
        guard !pendingFavoriteIDs.contains(drillId) else { return }
        let enabled = !isFavorited, requestedOwner = ownerKey
        pendingFavoriteIDs.insert(drillId)
        Task { @MainActor in
            defer { pendingFavoriteIDs.remove(drillId) }
            do {
                try await TrainingWriteAdmission.perform(in: modelContext.container) {
                    guard CurrentOwnerContext.shared.ownerKey == requestedOwner else { throw CancellationError() }
                    try withAnimation(BTMotion.easeFast) {
                        try LocalDrillFavoriteRepository.setFavorite(enabled, drillID: drillId,
                            ownerKey: requestedOwner, context: modelContext)
                    }
                }
            } catch is CancellationError { }
            catch { BTToast.present(language.text(.libraryFavoriteError), tone: .error) { toast = $0 } }
        }
    }
}

// MARK: - Add to training sheet

private struct AddDrillToTrainingSheet: View {
    @Environment(\.cueLanguage) private var language
    let drill: DrillContent
    let customPlans: [CustomPlan]
    let onAddToToday: () -> Void
    let onAddToPlan: (CustomPlan) -> Void
    let onCreatePlan: (_ name: String) -> Void

    @Environment(\.dismiss) private var dismiss
    // Only the generated suggestion follows the language. Never rewrite an edited name.
    @State private var editedName: String?
    private var drillName: String { CueDrillText.resolve(drill: drill, language: language).name }
    private var suggestedName: String { language.libraryTitle(.librarySuggestion, drillName) }
    private var newPlanName: Binding<String> {
        Binding(get: { editedName ?? suggestedName }, set: { editedName = $0 })
    }

    private func subtitle(_ plan: CustomPlan) -> String {
        let count = plan.drills.count
        let items = language.countText(count == 1 ? .libraryItemOne : .libraryItemMany, count)
        return DrillTrainingPlanService.planContainsDrill(plan, drillId: drill.id)
            ? language.libraryTitle(.libraryIncludes, items) : items
    }

    var body: some View {
        NavigationStack {
            List {
                todaySection

                if !customPlans.isEmpty {
                    Section(language.text(.historyTemplates)) {
                        ForEach(customPlans, id: \.id) { plan in
                            Button {
                                onAddToPlan(plan)
                            } label: {
                                planRow(
                                    title: plan.name,
                                    subtitle: subtitle(plan),
                                    systemImage: "list.bullet.clipboard",
                                    emphasized: false
                                )
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("addToPlan_\(plan.id.uuidString)")
                        }
                    }
                }

                Section(language.text(.homeNewTemplate)) {
                    PlanNameInput(text: newPlanName)
                    Button {
                        requestCreatePlan()
                    } label: {
                        Label(language.libraryTitle(.libraryCreate, drillName), systemImage: "plus.circle.fill")
                    }
                    .accessibilityIdentifier("createPlanAndAddButton")
                }
            }
            .navigationTitle(language.text(.libraryAdd))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language.text(.accountCancel)) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    @ViewBuilder
    private var todaySection: some View {
        Section(language.text(.homeTodaySchedule)) {
            Button(action: onAddToToday) {
                planRow(
                    title: language.text(.homeAddLesson),
                    subtitle: language.text(.libraryIndependent),
                    systemImage: "sun.max.fill",
                    emphasized: true
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("addToTodayTrainingRow")
        }
    }

    private func requestCreatePlan() {
        let name = newPlanName.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallback = suggestedName
        let resolved = name.isEmpty ? fallback : name
        onCreatePlan(resolved)
    }

    private func planRow(
        title: String,
        subtitle: String,
        systemImage: String,
        emphasized: Bool
    ) -> some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: systemImage)
                .foregroundStyle(emphasized ? Color.btPrimary : Color.btTextSecondary)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.btBodyMedium)
                    .foregroundStyle(.btText)
                Text(subtitle)
                    .font(.btCaption)
                    .foregroundStyle(.btTextSecondary)
            }
            Spacer()
            Image(systemName: "plus")
                .font(.btCaption)
                .foregroundStyle(.btPrimary)
        }
        .contentShape(Rectangle())
    }
}

/// Owns the initial tap so UIKit's caret-placement gesture cannot undo the selection.
/// Once editing starts, all touches and marked-text handling belong to UITextField.
private struct PlanNameInput: UIViewRepresentable {
    @Environment(\.cueLanguage) private var language
    @Binding var text: String

    func makeUIView(context: Context) -> PlanNameInputView {
        PlanNameInputView()
    }

    func updateUIView(_ view: PlanNameInputView, context: Context) {
        view.onChange = { text = $0 }
        view.field.placeholder = language.text(.libraryTemplateName)
        view.field.accessibilityLabel = language.text(.libraryTemplateName)
        view.field.accessibilityHint = language.text(.libraryTemplateHint)
        if view.field.markedTextRange == nil, view.field.text != text {
            view.field.text = text
        }
        view.field.textColor = UIColor(Color.btText)
        view.field.tintColor = UIColor(Color.btPrimary)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: PlanNameInputView, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? uiView.field.intrinsicContentSize.width,
               height: uiView.field.intrinsicContentSize.height)
    }
}

private final class PlanNameInputView: UIView, UITextFieldDelegate {
    let field = PlanNameTextField()
    private let activationButton = UIButton(type: .custom)
    var onChange: ((String) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        field.font = .preferredFont(forTextStyle: .body)
        field.adjustsFontForContentSizeCategory = true
        field.returnKeyType = .done
        field.accessibilityIdentifier = "newPlanNameField"
        field.delegate = self
        field.activate = { [weak self] in self?.activateEditing() ?? false }
        field.addTarget(self, action: #selector(textChanged), for: .editingChanged)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        addSubview(field)
        // This button only intercepts the first tap; it is never an extra AX element.
        activationButton.isAccessibilityElement = false
        activationButton.addTarget(self, action: #selector(beginEditingFromTap), for: .touchUpInside)
        addSubview(activationButton)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        field.frame = bounds
        activationButton.frame = bounds
    }

    @objc private func beginEditingFromTap() { _ = activateEditing() }

    private func activateEditing() -> Bool {
        guard window != nil else { return false }
        guard !field.isFirstResponder else { return true }
        guard field.becomeFirstResponder() else { return false }
        activationButton.isHidden = true
        field.selectedTextRange = field.textRange(from: field.beginningOfDocument, to: field.endOfDocument)
        return true
    }

    func textFieldDidBeginEditing(_ textField: UITextField) {
        activationButton.isHidden = true
        // Also covers keyboard/VoiceOver focus without depending on notification AX IDs.
        textField.selectedTextRange = textField.textRange(from: textField.beginningOfDocument, to: textField.endOfDocument)
    }

    func textFieldDidEndEditing(_ textField: UITextField) {
        activationButton.isHidden = false
        // A focus change alone must not turn a localized suggestion into a user edit.
        if didEdit { onChange?(textField.text ?? "") }
        didEdit = false
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    private var didEdit = false

    @objc private func textChanged() {
        didEdit = true
        // Publish the visible draft even during composition; updateUIView never
        // writes back into marked text, so creation cannot read the old name.
        onChange?(field.text ?? "")
    }
}

private final class PlanNameTextField: UITextField {
    var activate: (() -> Bool)?

    override func accessibilityActivate() -> Bool {
        activate?() ?? super.accessibilityActivate()
    }
}

#Preview("Light") {
    NavigationStack {
        DrillDetailView(drillId: "drill_c001")
    }
    .modelContainer(ModelContainerFactory.makeInMemoryContainer())
    .environmentObject(SubscriptionManager.shared)
}

#Preview("Dark") {
    NavigationStack {
        DrillDetailView(drillId: "drill_c001")
    }
    .modelContainer(ModelContainerFactory.makeInMemoryContainer())
    .environmentObject(SubscriptionManager.shared)
    .preferredColorScheme(.dark)
}
