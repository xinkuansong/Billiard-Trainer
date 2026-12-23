import SwiftUI

/// UIKit's corner-aware safe area tracks iPadOS window controls during resizing.
/// Measure only the header band; an inset for the entire page would shrink the table.
struct DailyWindowControlInsets: UIViewRepresentable {
    var onChange: (UIEdgeInsets, UIEdgeInsets, Bool) -> Void

    func makeUIView(context: Context) -> MeasuringView { MeasuringView() }
    func updateUIView(_ view: MeasuringView, context: Context) {
        view.onChange = onChange
        view.setNeedsLayout()
    }

    final class MeasuringView: UIView {
        var onChange: ((UIEdgeInsets, UIEdgeInsets, Bool) -> Void)?
        private var last = UIEdgeInsets.zero
        private var lastWindowSafeArea = UIEdgeInsets.zero
        private var lastStatusVisible: Bool?
        override func didMoveToWindow() { super.didMoveToWindow(); setNeedsLayout() }
        override func safeAreaInsetsDidChange() {
            super.safeAreaInsetsDidChange()
            setNeedsLayout()
        }
        override func layoutSubviews() {
            super.layoutSubviews()
            measureInsets()
        }
        private func measureInsets() {
            var inset = UIEdgeInsets.zero
            if #available(iOS 26.0, *), traitCollection.userInterfaceIdiom == .pad {
                let adapted = edgeInsets(for: .safeArea(cornerAdaptation: .horizontal))
                inset.left = max(0, adapted.left - safeAreaInsets.left)
                inset.right = max(0, adapted.right - safeAreaInsets.right)
            }
            var windowSafeArea = window?.safeAreaInsets ?? .zero
            var statusOcclusion = CGRect.zero
            if traitCollection.userInterfaceIdiom == .pad, let window,
               let scene = window.windowScene, let manager = scene.statusBarManager,
               !manager.isStatusBarHidden {
                // iPadOS can keep a maximized window's floating 10pt inset while
                // drawing the status bar over it. Measure the display's visible
                // status band in this window, so a floating window below it adds nothing.
                let screen = scene.screen.coordinateSpace
                let band = CGRect(x: screen.bounds.minX, y: screen.bounds.minY,
                                  width: screen.bounds.width, height: manager.statusBarFrame.height)
                let intersection = window.convert(band, from: screen).intersection(window.bounds)
                if !intersection.isNull, intersection.minY <= window.bounds.minY {
                    statusOcclusion = intersection
                    windowSafeArea.top = max(windowSafeArea.top, intersection.maxY - window.bounds.minY)
                }
            }
            if DailyLayoutProbe.enabled, let window, let scene = window.windowScene {
                let manager = scene.statusBarManager
                let statusFrame = manager.map { window.convert($0.statusBarFrame, from: scene.coordinateSpace) } ?? .zero
                DailyLayoutProbe.record("window.chrome", [
                    "window": DailyLayoutProbe.rect(window.bounds),
                    "header": DailyLayoutProbe.rect(convert(bounds, to: window)),
                    "windowInsets": DailyLayoutProbe.insets(windowSafeArea),
                    "rootInsets": DailyLayoutProbe.insets(window.rootViewController?.view.safeAreaInsets ?? .zero),
                    "statusFrame": DailyLayoutProbe.rect(statusFrame),
                    "statusOcclusion": DailyLayoutProbe.rect(statusOcclusion),
                    "screenWindow": DailyLayoutProbe.rect(window.convert(window.bounds, to: scene.screen.coordinateSpace)),
                    "statusHidden": manager?.isStatusBarHidden ?? true])
            }
            let statusVisible = window?.windowScene?.statusBarManager?.isStatusBarHidden == false
            guard inset != last || windowSafeArea != lastWindowSafeArea || statusVisible != lastStatusVisible else { return }
            lastStatusVisible = statusVisible
            last = inset
            lastWindowSafeArea = windowSafeArea
            DailyLayoutProbe.record("window.safeArea", [
                "top": windowSafeArea.top, "bottom": windowSafeArea.bottom,
                "left": inset.left, "right": inset.right])
            DispatchQueue.main.async { [weak self] in self?.onChange?(inset, windowSafeArea, statusVisible) }
        }
    }
}

/// One presentation owner prevents menus, settings and decisions from stacking.
enum DailyHUDPresentation: Equatable {
    case more, aim, trajectory, ghostBall, games, transparency, rerack, breakRerack
    case gameChange(DailyClearanceGame)

    var menuTitle: String? { menuTitle(in: .simplified) }
    func menuTitle(in language: CueLanguage) -> String? {
        switch self {
        case .aim: language.text(.hudAimMode)
        case .trajectory: language.text(.tablePaths)
        case .ghostBall: language.text(.tableGhost)
        case .games: language.text(.tableBreakGame)
        default: nil
        }
    }

    var isDecision: Bool {
        switch self { case .rerack, .gameChange, .breakRerack: return true; default: return false }
    }
}

/// Shared order for table-side settings. A page only renders groups that have rows.
enum TableMenuGroup: String, CaseIterable {
    case table, shot, diagram, tryout, aim, controls, solve, solutions, practice, formation, help, gameplay

    var title: String { title(in: .simplified) }
    func title(in language: CueLanguage) -> String {
        switch self {
        case .table: language.text(.hudTableGroup)
        case .shot: language.text(.hudShotGroup)
        case .diagram: language.text(.hudDiagramGroup)
        case .tryout: language.text(.hudTryoutGroup)
        case .aim: language.text(.hudAimGroup)
        case .controls: language.text(.layoutGroup)
        case .solve: language.text(.tableSolveRange)
        case .solutions: language.text(.hudSolutionsGroup)
        case .practice: language.text(.hudPracticeGroup)
        case .help: language.text(.hudHelpGroup)
        case .formation: language.text(.hudFormationGroup)
        case .gameplay: language.text(.hudGameplayGroup)
        }
    }
}

struct DailyHUDMenuItem: Identifiable {
    // Only choices constructed by these factories have a semantic label.
    // Other titles, details and segment names are supplied by their owners.
    enum Copy {
        case ghost(GhostBallStyle.Choice), recommendation(Bool), contact

        func title(in language: CueLanguage) -> String {
            switch self {
            case .ghost(.none): language.text(.tableGhostNone)
            case .ghost(.ring): language.text(.tableGhostRing)
            case .ghost(.sphere): language.text(.tableGhostSphere)
            case .recommendation: language.text(.hudAutoSelect)
            case .contact: language.text(.hudContact)
            }
        }
    }

    func displayed(in language: CueLanguage) -> Self {
        guard let copy else { return self }
        var localized = self
        localized.title = copy.title(in: language)
        if case let .recommendation(enabled) = copy {
            localized.detail = language.text(enabled ? .hudYes : .hudNo)
            localized.segments = [language.text(.hudYes), language.text(.hudNo)]
        }
        return localized
    }

    static func ghostBallChoices(style: GhostBallStyle, disabled: Bool = false,
                                 action: @escaping (GhostBallStyle) -> Void) -> [Self] {
        GhostBallStyle.Choice.allCases.map { choice in
            .init(id: "menu.ghostBall." + choice.rawValue, title: choice.title,
                  selected: style.isSelected(choice), disabled: disabled, copy: .ghost(choice),
                  action: { action(style.selecting(choice)) })
        }
    }

    static func automaticRecommendation(enabled: Bool, disabled: Bool, action: @escaping () -> Void) -> Self {
        .init(id: "table.automaticRecommendation", group: .aim, title: Copy.recommendation(enabled).title(in: .simplified),
              detail: CueLanguage.simplified.text(enabled ? .hudYes : .hudNo),
              segments: [CueLanguage.simplified.text(.hudYes), CueLanguage.simplified.text(.hudNo)],
              disabled: disabled, copy: .recommendation(enabled), action: action)
    }

    let id: String
    var group: TableMenuGroup? = nil
    var title: String
    var detail: String? = nil
    var segments: [String] = []
    /// nil is an action/navigation row; false is an explicitly unselected choice.
    var selected: Bool? = nil
    var disclosure = false
    var disabled = false
    var copy: Copy? = nil
    var action: (() -> Void)? = nil
}

extension Array where Element == DailyHUDMenuItem {
    @MainActor
    mutating func insertTargetContactPoint(for page: TablePreferencePage, scene: AngleTrainingScene,
                                           preferences: TablePreferencesStore) {
        guard let enabled = preferences.snapshot(for: page).showsTargetContactPoint else { return }
        let anchor = firstIndex { $0.id == "menu.aimCloseup" } ?? firstIndex { $0.id == "menu.tableGrid" }
        guard let anchor else { return }
        insert(.init(id: "menu.targetContactPoint", group: .shot, title: DailyHUDMenuItem.Copy.contact.title(in: .simplified),
                     selected: enabled, copy: .contact, action: {
            preferences.setTargetContactPoint(!enabled, for: page)
            // Other settings may be deferred during playback or a camera gesture.
            // This visibility-only change can apply to the current frame immediately.
            scene.tablePreferences?.showsTargetContactPoint = !enabled
        }), at: anchor + 1)
    }
}

struct DailyHUDMenuPanel: View {
    @Environment(\.cueLanguage) private var layoutLanguage
    let title: String?
    let items: [DailyHUDMenuItem]
    let availableSize: CGSize
    let onBack: () -> Void
    let onClose: () -> Void
    var followsAppearance = false
    var fitsShortOptions = false
    var explanation: String? = nil
    enum Grouping { case flat, dailyRoot, tableRoot }
    var grouping: Grouping = .flat
    private var showsCards: Bool { grouping != .flat }
    @Environment(\.colorScheme) private var colorScheme
    @State private var measuredHeight: CGFloat = 1
    @State private var measuredHeaderHeight: CGFloat = 44
    @State private var measuredIntrinsicWidth: CGFloat = 252
    @Environment(\.dynamicTypeSize) private var typeSize
    @AccessibilityFocusState private var headingFocused: Bool

    private var width: CGFloat {
        let preferred = fitsShortOptions ? max(112, measuredIntrinsicWidth) : (typeSize.isAccessibilitySize ? 360 : 252)
        return min(preferred, max(44, availableSize.width))
    }
    private var headerHeight: CGFloat { title == nil ? 0 : measuredHeaderHeight + 0.5 }
    private var availableHeight: CGFloat { max(44, availableSize.height - headerHeight - 16) }

    var body: some View {
        VStack(spacing: 0) {
            if let title {
                VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    Button(action: onBack) {
                        Image(systemName: "chevron.left")
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                        .accessibilityLabel(layoutLanguage.text(.hudMenuBack)).accessibilityIdentifier("dailyClearance.menuBack")
                    Text(title).font(.subheadline.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader).accessibilityFocused($headingFocused)
                    Spacer(minLength: 0)
                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                        .accessibilityLabel(layoutLanguage.text(.tableCloseMenu)).accessibilityIdentifier("dailyClearance.menuClose")
                }
                if let explanation {
                    Text(explanation).font(.footnote).foregroundStyle(.secondary)
                        .padding(.horizontal, 16).padding(.bottom, 8)
                }
                }
                .background(GeometryReader { geometry in
                    Color.clear.preference(key: DailyMenuHeaderHeightKey.self, value: geometry.size.height)
                })
                separator(strong: true)
            }
            ScrollView(.vertical) { content }
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: min(measuredHeight, availableHeight))
                .accessibilityIdentifier("dailyClearance.menuScroll")
                .background {
                    content.fixedSize(horizontal: false, vertical: true)
                        .background(GeometryReader { geometry in
                            Color.clear.preference(key: DailyMenuHeightKey.self, value: geometry.size.height)
                        })
                        .hidden().allowsHitTesting(false).accessibilityHidden(true)
                }
        }
        .padding(.vertical, 8)
        .frame(width: width)
        .background {
            if fitsShortOptions {
                VStack(spacing: 0) {
                    if let title {
                        HStack(spacing: 0) {
                            Color.clear.frame(width: 44, height: 44)
                            Text(title).font(.subheadline.weight(.semibold))
                            Color.clear.frame(width: 52, height: 44)
                        }
                    }
                    content
                }
                .fixedSize(horizontal: true, vertical: true)
                .background(GeometryReader { geometry in
                    Color.clear.preference(key: DailyMenuIntrinsicWidthKey.self, value: geometry.size.width)
                })
                .hidden().allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        .foregroundStyle(followsAppearance ? Color.btText : .white)
        .background {
            if followsAppearance {
                RoundedRectangle(cornerRadius: BTRadius.md).fill(Color.btBGSecondary)
                    .overlay(RoundedRectangle(cornerRadius: BTRadius.md).stroke(Color.btSeparator, lineWidth: 0.75))
            } else {
                Color.clear.modifier(DailyPanelSurface())
                if showsCards {
                    RoundedRectangle(cornerRadius: BTRadius.md)
                        .inset(by: 0.5)
                        .fill(HUDStyle.panelBackground.opacity(0.74))
                }
            }
        }
        .environment(\.colorScheme, followsAppearance ? colorScheme : .dark)
        .buttonStyle(.plain)
        .contentShape(Rectangle()).onTapGesture {}
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("dailyClearance.menuPanel")
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, onClose)
        .onPreferenceChange(DailyMenuHeightKey.self) { value in
            if value.isFinite, value > 0 { measuredHeight = value }
        }
        .onPreferenceChange(DailyMenuHeaderHeightKey.self) { value in
            if value.isFinite, value > 0 { measuredHeaderHeight = value }
        }
        .onPreferenceChange(DailyMenuIntrinsicWidthKey.self) { value in
            if value.isFinite, value > 0 { measuredIntrinsicWidth = value }
        }
        .onAppear { headingFocused = true }
    }

    private struct MenuSection: Identifiable {
        let header: DailyHUDMenuItem
        var rows: [DailyHUDMenuItem] = []
        var id: String { header.id }
    }

    private var sections: [MenuSection] {
        if grouping == .tableRoot {
            // Unlabelled static items are legacy section headings. Labelled static rows
            // (e.g. the current question coverage) are content and stay with their group.
            let rows = items.filter { $0.action != nil || $0.group != nil }
            let grouped = Dictionary(grouping: rows) { $0.group ?? .practice }
            return TableMenuGroup.allCases.compactMap { group in
                guard let rows = grouped[group] else { return nil }
                return MenuSection(header: .init(id: "tableMenu.group." + group.rawValue,
                                                 title: group.title(in: layoutLanguage)), rows: rows)
            }
        }
        var result: [MenuSection] = []
        for item in items {
            if item.action == nil {
                result.append(MenuSection(header: item))
            } else if !result.isEmpty {
                result[result.count - 1].rows.append(item)
            }
        }
        return result
    }

    @ViewBuilder private var content: some View {
        if showsCards {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(sections) { section in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(section.header.title)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.84))
                            .padding(.leading, 5)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier(section.header.id)
                        VStack(spacing: 0) {
                            ForEach(section.rows) { item in
                                if item.id != section.rows.first?.id { separator(strong: false) }
                                if let action = item.action {
                                    menuRow(item, action: action)
                                } else {
                                    Text(item.title).font(.caption).foregroundStyle(.white.opacity(0.72))
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.horizontal, 11).padding(.vertical, 8)
                                        .accessibilityIdentifier(item.id)
                                }
                            }
                        }
                        .background(.white.opacity(0.085), in: RoundedRectangle(cornerRadius: BTRadius.sm))
                    }
                }
            }
            .padding(.horizontal, 10)
        } else {
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    if index > 0 { separator(strong: item.action == nil) }
                    if let action = item.action {
                        menuRow(item, action: action)
                    } else {
                        Text(item.title).font(.caption).foregroundStyle(followsAppearance ? Color.btTextSecondary : .white.opacity(0.6))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 16).padding(.vertical, 4)
                            .accessibilityAddTraits(.isHeader)
                    }
                }
            }
        }
    }

    private func menuRow(_ source: DailyHUDMenuItem, action: @escaping () -> Void) -> some View {
        let item = source.displayed(in: layoutLanguage)
        let spokenDetail = grouping == .dailyRoot && item.disclosure ? item.detail : nil
        let title = spokenDetail.map { "\(item.title) · \($0)" } ?? item.title
        let value = item.selected.map { layoutLanguage.text($0 ? .selected : .notSelected) }
            ?? (spokenDetail == nil ? (item.detail ?? "") : "")
        let stackSegment = typeSize.isAccessibilitySize && !item.segments.isEmpty
        // In the English tryout row the spacer can compress before either mode name wraps.
        let keepModeWords = layoutLanguage == .english && item.id == "tryout.mode" && !stackSegment
        let rowLayout = stackSegment ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: keepModeWords ? Spacing.xs : 8))
        return Button(action: action) {
            rowLayout {
                Text(item.title).fixedSize(horizontal: false, vertical: true)
                if !stackSegment { Spacer(minLength: 0) }
                if !item.segments.isEmpty {
                    HStack(spacing: 0) {
                        ForEach(item.segments, id: \.self) { segment in
                            Text(segment).font(.btFootnote.weight(.semibold))
                                .foregroundStyle(segment == item.detail ? Color.white : .btTextSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, keepModeWords ? Spacing.xs : 0)
                                .frame(minWidth: 44, minHeight: 34)
                                .background(segment == item.detail ? HUDStyle.selectedBackground : .clear, in: Capsule())
                        }
                    }
                    .fixedSize(horizontal: keepModeWords, vertical: false)
                    .padding(3)
                    .background { BTHUDControlBackground(shape: Capsule()) }
                    .overlay(Capsule().stroke(HUDStyle.hairline, lineWidth: HUDStyle.hairlineWidth))
                } else if let detail = item.detail {
                    Text(detail).foregroundStyle(followsAppearance ? Color.btTextSecondary : .white.opacity(0.7))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityHidden(spokenDetail != nil)
                }
                if let selected = item.selected {
                    BTSelectionIndicator(isSelected: selected,
                        selectedColor: followsAppearance ? .btPrimary : HUDStyle.accent,
                        unselectedColor: followsAppearance ? .btTextSecondary : .white.opacity(0.6))
                }
                if item.disclosure {
                    Image(systemName: "chevron.right")
                        .foregroundStyle(followsAppearance ? Color.btTextSecondary : .white.opacity(0.6))
                        .frame(width: 20).accessibilityHidden(true)
                }
            }
            .font(.subheadline)
            .padding(.horizontal, showsCards ? 11 : 16).padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .disabled(item.disabled)
        .opacity(item.disabled ? 0.4 : 1)
        .accessibilityIdentifier(item.id)
        .accessibilityLabel(title)
        .accessibilityValue(value)
        .accessibilityAddTraits(item.selected == true ? .isSelected : [])
    }

    private func separator(strong: Bool) -> some View {
        Rectangle().fill(followsAppearance ? Color.btSeparator : Color.white.opacity(strong ? 0.16 : 0.08))
            .frame(height: 0.5).padding(.horizontal, 16).accessibilityHidden(true)
    }
}

private struct DailyMenuIntrinsicWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

struct DailyConfirmationCard: View {
    let title: String
    var availableHeight: CGFloat
    var availableWidth: CGFloat
    let firstTitle: String
    var secondTitle: String? = nil
    let firstID: String
    var secondID: String = ""
    let first: () -> Void
    var second: (() -> Void)? = nil
    var firstIsPrimary = false
    var scoreDetail: String? = nil
    @Environment(\.dynamicTypeSize) private var typeSize
    @AccessibilityFocusState private var titleFocused: Bool
    @State private var titleHeight: CGFloat = 21
    @State private var actionsHeight: CGFloat = 44
    private var contentSpacing: CGFloat { typeSize.isAccessibilitySize ? 8 : 19 }

    @ViewBuilder private var heading: some View {
        if let scoreDetail {
            BTScoreDetailsButton(detail: scoreDetail, identifier: "multiBall.failure.scoreDetails") {
                HStack(spacing: Spacing.xs) {
                    headingText
                    Image(systemName: "info.circle").font(.btSubheadline).accessibilityHidden(true)
                }
            }
        } else { headingText }
    }
    private var headingText: some View {
        Text(title).font(.subheadline).multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: 21)
            .padding(.vertical, typeSize.isAccessibilitySize ? 4 : 0)
            .accessibilityAddTraits(.isHeader).accessibilityFocused($titleFocused)
            .accessibilityIdentifier("dailyClearance.confirmationTitle")
    }
    private var titleCapacity: CGFloat { max(44, availableHeight - actionsHeight - 24 - contentSpacing) }

    var body: some View {
        VStack(spacing: contentSpacing) {
            if !title.isEmpty {
                ScrollView(.vertical) {
                    heading.background(GeometryReader { geometry in
                        Color.clear.preference(key: DailyConfirmationTitleHeightKey.self, value: geometry.size.height)
                    })
                }
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollDisabled(titleHeight <= titleCapacity)
                    .frame(height: min(titleHeight, titleCapacity))
                    .accessibilityIdentifier("dailyClearance.confirmationTitleScroll")
            }
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
            layout {
                action(firstTitle, id: firstID, primary: firstIsPrimary, perform: first)
                if let secondTitle, let second {
                    action(secondTitle, id: secondID, primary: !firstIsPrimary, perform: second)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .background(GeometryReader { geometry in
                Color.clear.preference(key: DailyConfirmationActionsHeightKey.self, value: geometry.size.height)
            })
        }
        .padding(12).frame(width: min(typeSize.isAccessibilitySize ? 360 : (second == nil ? 148 : 252), availableWidth))
        .foregroundStyle(Color.btText)
        .background(Color.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.md))
        .overlay(RoundedRectangle(cornerRadius: BTRadius.md).stroke(Color.btSeparator, lineWidth: 0.75))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityIdentifier("dailyClearance.confirmation")
        .onPreferenceChange(DailyConfirmationTitleHeightKey.self) { if $0 > 0 { titleHeight = $0 } }
        .onPreferenceChange(DailyConfirmationActionsHeightKey.self) { if $0 > 0 { actionsHeight = $0 } }
        .onAppear { titleFocused = !title.isEmpty }
    }

    private func action(_ text: String, id: String, primary: Bool, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Text(text).font(.subheadline).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(primary ? Color.btPrimaryMuted : Color.btBGTertiary, in: RoundedRectangle(cornerRadius: 10))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier(id)
    }
}

private struct DailyMenuHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 1
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

private struct DailyMenuHeaderHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 44
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

private struct DailyConfirmationTitleHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 21
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}
private struct DailyConfirmationActionsHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 44
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}


/// C55: informational chrome is independent of table/palette sizing and shot state.
struct DailyDeviceStatus: View {
    @Environment(\.cueLanguage) private var language
    @Environment(\.scenePhase) private var scenePhase
    @State private var level: Float = -1
    @State private var batteryState: UIDevice.BatteryState = .unknown
    @State private var wasMonitoring = false
    @State private var clockEpoch = UUID()

    static func fraction(level: Float, state: UIDevice.BatteryState) -> CGFloat? {
        guard state != .unknown, level.isFinite, (0...1).contains(level) else { return nil }
        return CGFloat(level)
    }

    static func fits(_ rect: CGRect, in bounds: CGRect, obstacles: [CGRect], clearance: CGFloat = 4) -> Bool {
        bounds.contains(rect) && !obstacles.contains { $0.insetBy(dx: -clearance, dy: -clearance).intersects(rect) }
    }

    static func clockText(_ date: Date, timeZone: TimeZone = .autoupdatingCurrent) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    private var fraction: CGFloat? { Self.fraction(level: level, state: batteryState) }
    private var charging: Bool { batteryState == .charging || batteryState == .full }
    static func statusLabel(time: String, fraction: CGFloat?, charging: Bool, language: CueLanguage) -> String {
        let battery = fraction.map { level in
            language.text(charging ? .hudBatteryPlugged : .hudBattery)
                .replacingOccurrences(of: "{percent}", with: String(Int((level * 100).rounded())))
        } ?? language.text(.hudBatteryUnavailable)
        return language.text(.hudDeviceStatus)
            .replacingOccurrences(of: "{time}", with: time)
            .replacingOccurrences(of: "{battery}", with: battery)
    }
    private func refresh() {
        level = UIDevice.current.batteryLevel
        batteryState = UIDevice.current.batteryState
    }

    var body: some View {
        TimelineView(.everyMinute) { context in
            let time = Self.clockText(context.date)
            VStack(spacing: 3) {
                Text(time).font(.system(size: 11, weight: .medium).monospacedDigit())
                    .fixedSize(horizontal: true, vertical: true)
                    .foregroundStyle(.white.opacity(0.84)).frame(width: 32, height: 14)
                ZStack {
                    Canvas { context, _ in
                        let shell = Path(roundedRect: CGRect(x: 0.5, y: 0.5, width: 20, height: 9), cornerRadius: 2)
                        context.stroke(shell, with: .color(.white.opacity(0.52)), lineWidth: 1)
                        context.fill(Path(roundedRect: CGRect(x: 21.5, y: 3, width: 1.5, height: 4), cornerRadius: 0.6), with: .color(.white.opacity(0.52)))
                        if let fraction {
                            let color: Color = fraction <= 0.2 && !charging ? .red : .white.opacity(0.70)
                            context.fill(Path(roundedRect: CGRect(x: 2, y: 2, width: 17 * fraction, height: 6), cornerRadius: 1), with: .color(color))
                        } else {
                            context.fill(Path(CGRect(x: 7, y: 4.5, width: 7, height: 1)), with: .color(.white.opacity(0.70)))
                        }
                    }
                    if charging {
                        Image(systemName: "bolt.fill").font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.white).shadow(color: .black, radius: 1)
                    }
                }.frame(width: 23, height: 10)
            }
            .frame(width: 32, height: 27)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Self.statusLabel(time: time, fraction: fraction, charging: charging, language: language))
            .accessibilityIdentifier("dailyClearance.deviceStatus")
        }
        .id(clockEpoch)
        .allowsHitTesting(false)
        .onAppear {
            wasMonitoring = UIDevice.current.isBatteryMonitoringEnabled
            UIDevice.current.isBatteryMonitoringEnabled = true
            refresh()
        }
        .onDisappear { UIDevice.current.isBatteryMonitoringEnabled = wasMonitoring }
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.batteryLevelDidChangeNotification)) { _ in refresh() }
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.batteryStateDidChangeNotification)) { _ in refresh() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in clockEpoch = UUID() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refresh(); clockEpoch = UUID() }
        }
    }
}


/// C56 A: time, battery, then the renderer's measured FPS (or idle state).
struct DailyStatusCluster: View {
    @Environment(\.cueLanguage) private var language
    @ObservedObject var fps: TableFPSReadoutState
    let showsDeviceStatus: Bool

    var body: some View {
        VStack(spacing: 3) {
            if showsDeviceStatus { DailyDeviceStatus() }
            Text(language.sceneFrameText(fps.text, compact: true))
                .font(.system(size: 9, weight: .medium).monospacedDigit())
                .foregroundStyle(.white.opacity(0.60))
                .lineLimit(1).minimumScaleFactor(0.85)
                .frame(width: 32, height: 11)
                .accessibilityLabel(language.text(.hudFrameRate))
                .accessibilityValue(language.sceneFrameText(fps.text))
                .accessibilityIdentifier("dailyClearance.renderFPS")
        }
        .frame(width: 32, height: 41)
        .allowsHitTesting(false)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("dailyClearance.statusCluster")
    }
}

extension TablePreferencePage {
    func hudGhostReference(in language: CueLanguage) -> String {
        switch self {
        case .dailyClearance, .composer, .snakePractice, .multiBallPractice,
             .multiBallPractice3D, .customFormationPractice, .drillTryout,
             .silu, .planThree, .bankShot, .diamondSystem, .masseJump:
            language.text(.hudCollision)
        default: language.text(.hudGeometric)
        }
    }
}

extension GhostBallStyle {
    func hudSummary(in language: CueLanguage) -> String {
        !ring && !sphere ? language.text(.tableGhostOff) : summary
    }
}

extension RackGame {
    func hudTitle(in language: CueLanguage) -> String {
        switch self {
        case .chineseEightBall: language.text(.historyChineseEight)
        case .nineBall: language.text(.homeRunoutNine)
        case .zhuifen: language.countText(.homeRunoutDrill, ballCount)
        }
    }
}

extension DailyHUDMenuItem {
    @MainActor
    func hudBreakOption(in language: CueLanguage) -> Self {
        guard let option = BreakFlowRunner.gameOptions.first(where: {
            id == "break.game." + String($0.game.ballCount)
        }) else { return self }
        var result = self
        result.title = option.game.hudTitle(in: language)
        return result
    }
}

// MARK: - Read-only display of rack, visit, break and scoring messages

extension CueLanguage {
    /// Only pass engine/controller messages here, never user text. Unknown sentences stay intact.
    func dailyMessage(_ source: String) -> String {
        guard self != .simplified, !source.isEmpty else { return source }
        return DailyRuleCopy(language: self).render(source) ?? source
    }
}

extension DailyScoreSummary {
    func dailyText(in language: CueLanguage) -> String {
        guard language != .simplified else { return text }
        guard count > 0 else { return language.text(.dailyRuleNoScore) }
        return language.text(count == 1 ? .dailyRuleMeanOne : .dailyRuleMeanMany)
            .replacingOccurrences(of: "{score}", with: String(format: "%.1f", total / Double(count)))
            .replacingOccurrences(of: "{count}", with: String(count))
    }
}

extension MultiBallPositionScore.Result {
    func dailyText(in language: CueLanguage) -> String {
        guard language != .simplified else { return text }
        guard let reason else { return multiText(in: language) }
        guard let label = DailyRuleCopy(language: language).scoreReason(reason) else { return text }
        return language.text(.dailyRulePositionReason)
            .replacingOccurrences(of: "{score}", with: String(format: "%.1f", value))
            .replacingOccurrences(of: "{reason}", with: label)
    }

    func dailyDetails(in language: CueLanguage) -> String {
        guard language != .simplified else { return details }
        guard let reason else { return multiDetails(in: language) }
        guard let label = DailyRuleCopy(language: language).scoreReason(reason) else { return details }
        return language.positionScoreDetails(comfort, total: value, reason: label, direction: direction)
    }
}

private struct DailyRuleCopy {
    let language: CueLanguage
    private typealias Key = CueLanguage.Key

    // Only complete messages produced by these sources are accepted. The dictionaries contain
    // presentation keys, never localized strings, so changing languages does not cache old labels.
    private static let reasons: [String: Key] = {
        let fields: [Key] = [
            .dailyRuleCrossFailed, .dailyRuleCrossFirst, .dailyRuleOpenEight, .dailyRuleGroupLeft,
            .dailyRuleNoBall, .dailyRuleIllegalFirst, .dailyRuleNoRail, .multiScratch,
            .dailyRuleCueOff, .dailyRuleTargetOff,
            .dailyRuleIllegalEight, .dailyRuleFirstSolid, .dailyRuleFirstStripe, .dailyRuleFirstInvalid,
            .dailyRuleEightOff, .dailyRuleBreakRepeat, .dailyRuleBreakRail, .dailyRuleBallOff,
            .dailyRuleBreakStart, .dailyRuleOpenFirst, .dailyRuleOwnCleared, .dailyRuleOwnLeft,
            .dailyRuleBareFoul, .spatialMiss
        ]
        var result = Dictionary(uniqueKeysWithValues: fields.map { (CueLanguage.simplified.text($0), $0) })
        result["白球落袋"] = .multiScratch
        return result
    }()

    private static let scores: [String: Key] = {
        let fields: [Key] = [
            .dailyRuleFirstMissed, .positionFirstMiss, .dailyRuleTurnChanged,
            .multiNextGone, .multiNoScore, .multiBlocked, .multiNoDirect
        ]
        return Dictionary(uniqueKeysWithValues: fields.map { (CueLanguage.simplified.text($0), $0) })
    }()

    private static let fixed: [String: Key] = {
        let fields: [Key] = [
            .dailyRulePlayerAStarts,
            .homeRunoutEight, .homeRunoutNine, .historyChineseEight, .hudSameBreaker, .hudSwitchBreaker,
            .dailyRuleSolid, .dailyRuleStripe, .dailyRuleEight, .dailyRuleOpen, .dailyRuleOpenHint,
            .dailyRuleSolidsEight, .dailyRuleStripesEight, .dailyRuleHand, .dailyRuleHeadHand,
            .dailyRuleTakeHand, .dailyRuleTakeHere, .dailyRuleTakeHead, .dailyRuleEightOut,
            .dailyRuleRun, .dailyRuleAutoRun, .dailyRuleLater, .dailyRuleCombo, .dailyRuleNineBreak,
            .dailyRuleAutoNine, .dailyRuleCompleted, .dailyRuleEnded, .dailyRuleDecideBreak,
            .dailyRuleEightLegal, .dailyRuleContinue, .dailyRuleNineLegal,
            .dailyRuleTurnSolid, .dailyRuleTurnStripe, .dailyRuleTurnOpen, .dailyRuleVisitOver,
            .dailyRuleClearSolid, .dailyRuleClearStripe, .dailyRuleClearOwn, .dailyRuleEightOffEnd,
            .dailyRuleEightEarlyEnd, .dailyRuleMissOpen, .dailyRuleCrossGroup, .dailyRuleBreakRepeatEnd,
            .dailyRuleBreakChoice, .dailyRuleBreakDry, .dailyRuleRespotContinue, .dailyRuleOpenContinue,
            .dailyRuleAutoContinue, .dailyRuleBreakContinue, .dailyRuleAlreadyIn, .dailyRulePlayEight,
            .dailyRuleChooseOpen, .dailyRuleNoTarget, .dailyRulePlayerA, .dailyRulePlayerB,
            .dailyRulePrepare, .dailyRuleHandleBreak, .dailyRuleDoneToday, .dailyRuleBreakFoul,
            .dailyRuleBreakMoving, .dailyRuleBreakIncomplete, .dailyRuleBreakTerminal,
            .dailyRuleBreakCue, .dailyRuleBreakReady, .dailyRuleRacked,
            .multiChooseFirst, .multiChooseFirstPocket, .multiChooseSecond, .multiChooseSecondPocket,
            .multiChooseThird, .dailyRuleNoScore, .dailyRuleNoRest, .dailyRuleNoPocket,
            .dailyRuleBreakAim, .dailyRuleBreakAim2D, .dailyRuleBreakPaused, .dailyRuleBreakCalculating,
            .dailyRuleBreakFailed, .dailyRuleStroking, .dailyRuleBreaking, .dailyRuleSettled,
            .dailyRuleVoid, .dailyRuleBreakScratch, .sceneBlocked, .multiEarlyEight
        ]
        return Dictionary(uniqueKeysWithValues: fields.map { (CueLanguage.simplified.text($0), $0) })
    }()

    private func form(_ key: Key, _ values: (String, String)...) -> String {
        values.reduce(language.text(key)) { $0.replacingOccurrences(of: "{\($1.0)}", with: $1.1) }
    }

    private func group(_ raw: String) -> String? {
        switch raw {
        case "全色": language.text(.dailyRuleSolid)
        case "花色": language.text(.dailyRuleStripe)
        default: nil
        }
    }

    private func reason(_ raw: String) -> String? {
        if let key = Self.reasons[raw] { return language.text(key) }
        if let m = raw.wholeMatch(of: #/应先碰([1-9])号球/#) {
            return form(.dailyRuleShouldHit, ("ball", String(m.1)))
        }
        if let m = raw.wholeMatch(of: #/首触非最小号（应打 ([1-9]|1[0-5]) 号）/#) {
            return form(.dailyRuleLowest, ("ball", String(m.1)))
        }
        if let m = raw.wholeMatch(of: #/首触非本方球（(全色|花色|8 号)）/#) {
            return form(.dailyRuleWrongGroup, ("group", group(String(m.1)) ?? language.text(.dailyRuleEight)))
        }
        return nil
    }

    func scoreReason(_ raw: String) -> String? {
        if let key = Self.scores[raw] { return language.text(key) }
        // The daily scorer also keeps the terminal ruling if a failed shot had no foulReason.
        if raw == "黑八提前落袋，本局结束" || raw == "黑八离台，本局结束" {
            return Self.fixed[raw].map { language.text($0) }
        }
        if raw.hasPrefix("8 号提前落袋（") { return ruling(raw) }
        return reason(raw)
    }

    private func player(_ raw: String) -> String? {
        guard let m = raw.wholeMatch(of: #/玩家 ([AB])(?:·(全色|花色))?/#) else { return nil }
        let name = language.text(m.1 == "A" ? .dailyRulePlayerA : .dailyRulePlayerB)
        guard let side = m.2, let label = group(String(side)) else { return name }
        return form(.dailyRulePlayerGroup, ("player", name), ("group", label))
    }

    private func scoreboard(_ value: String) -> String? {
        if let name = player(value) { return name }
        if let m = value.wholeMatch(of: #/(玩家 [AB]·(?:全色|花色)) vs (玩家 [AB]·(?:全色|花色))/#),
           let a = player(String(m.1)), let b = player(String(m.2)) {
            return form(.dailyRuleVs, ("first", a), ("second", b))
        }
        if let m = value.wholeMatch(of: #/(玩家 [AB](?:·(?:全色|花色))?) 胜/#), let name = player(String(m.1)) {
            return form(.dailyRuleWinner, ("player", name))
        }
        if let m = value.wholeMatch(of: #/(玩家 [AB](?:·(?:全色|花色))?) 进球，继续击球/#), let name = player(String(m.1)) {
            return form(.dailyRulePlayerContinue, ("player", name))
        }
        if let m = value.wholeMatch(of: #/(玩家 [AB]) ([0-9]+) 分(?:，\+([0-9]+) 分，继续击球)?/#), let name = player(String(m.1)) {
            let label = form(.dailyRulePointLabel, ("player", name), ("points", String(m.2)))
            if let added = m.3 { return form(.dailyRulePointsAdded, ("player", label), ("points", String(added))) }
            return label
        }
        if let m = value.wholeMatch(of: #/(玩家 [AB]) 胜（([0-9]+):([0-9]+)）/#), let name = player(String(m.1)) {
            return form(.dailyRulePointsWin, ("player", name), ("a", String(m.2)), ("b", String(m.3)))
        }
        if let m = value.wholeMatch(of: #/和局（([0-9]+):([0-9]+)）/#) {
            return form(.dailyRulePointsDraw, ("a", String(m.1)), ("b", String(m.2)))
        }
        if let m = value.wholeMatch(of: #/追分 ([0-9]+):([0-9]+)/#) {
            return form(.dailyRulePointsBoard, ("a", String(m.1)), ("b", String(m.2)))
        }
        return nil
    }

    private func turn(_ raw: String) -> String? {
        if let m = raw.wholeMatch(of: #/第([0-9]+)次上手(?: · 先碰([1-9])号)?/#) {
            if let first = m.2 { return form(.dailyRuleVisitFirst, ("count", String(m.1)), ("ball", String(first))) }
            return form(.dailyRuleVisit, ("count", String(m.1)))
        }
        switch raw {
        case "全色", "花色", "全色 · 黑八", "花色 · 黑八", "开放局，进球后定组":
            return Self.fixed[raw].map { language.text($0) }
        default: return nil
        }
    }

    private func visitStatus(_ value: String) -> String? {
        let legacy = "旧规则 · "
        var raw = value.hasPrefix(legacy) ? String(value.dropFirst(legacy.count)) : value
        let free = " · 自由球"
        let head = " · 线后自由球"
        let placement: Key?
        if raw.hasSuffix(free) { raw.removeLast(free.count); placement = .dailyRuleWithHand }
        else if raw.hasSuffix(head) { raw.removeLast(head.count); placement = .dailyRuleWithHead }
        else { placement = nil }
        guard var result = turn(raw) else { return nil }
        if let placement { result = form(placement, ("turn", result)) }
        return value.hasPrefix(legacy) ? form(.dailyRuleLegacy, ("turn", result)) : result
    }

    private func foul(_ value: String) -> String? {
        if let m = value.wholeMatch(of: #/犯规（([^：；。]+|空杆：未触任何球)）：(玩家 [AB]) 自由球(；自由球：可任意拖放母球)?/#),
           let why = reason(String(m.1)), let name = player(String(m.2)) {
            return form(m.3 == nil ? .dailyRulePlayerHand : .dailyRulePlayerHandMove, ("reason", why), ("player", name))
        }
        if let m = value.wholeMatch(of: #/犯规：(.+)，自由球继续/#), let why = reason(String(m.1)) {
            return form(.dailyRuleContinueHand, ("reason", why))
        }
        if let m = value.wholeMatch(of: #/犯规进 9 号（(.+)），本局结束/#), let why = reason(String(m.1)) {
            return form(.dailyRuleFoulNine, ("reason", why))
        }
        guard let m = value.wholeMatch(of: #/犯规：([^，。]+)(?:，([1-9](?:、[1-9])*)号已重置)?。(轮到全色|轮到花色|换手，球局仍开放|本次上手结束)，(自由球|线后自由球)/#),
              let why = reason(String(m.1)), let next = Self.fixed[String(m.3)], let place = Self.fixed[String(m.4)] else { return nil }
        let reset = m.2.map { String($0).replacingOccurrences(of: "、", with: language == .english ? ", " : "、") }
        return form(reset == nil ? .dailyRuleFoul : .dailyRuleFoulRespot, ("reason", why), ("balls", reset ?? ""),
                    ("turn", language.text(next)), ("placement", language.text(place)))
    }

    private func ruling(_ value: String) -> String? {
        if value.hasPrefix("犯规") { return foul(value) }
        if let m = value.wholeMatch(of: #/8 号落袋（(.+)）：(玩家 [AB](?:·(?:全色|花色))?) 胜/#),
           let why = reason(String(m.1)), let name = player(String(m.2)) {
            return form(.dailyRuleEightWinner, ("reason", why), ("player", name))
        }
        if let m = value.wholeMatch(of: #/清台成功：(玩家 [AB](?:·(?:全色|花色))?) 胜/#), let name = player(String(m.1)) {
            return form(.dailyRuleRunWinner, ("player", name))
        }
        if let m = value.wholeMatch(of: #/未进球，轮到 (玩家 [AB](?:·(?:全色|花色))?)/#), let name = player(String(m.1)) {
            return form(.dailyRulePlayerNext, ("player", name))
        }
        if let m = value.wholeMatch(of: #/8 号提前落袋（(.+)），本局结束/#), let why = reason(String(m.1)) {
            return form(.dailyRuleEarlyEightEnd, ("reason", why))
        }
        if let m = value.wholeMatch(of: #/黑八落袋同时犯规：(.+)，本局结束/#), let why = reason(String(m.1)) {
            return form(.dailyRuleEightFoulEnd, ("reason", why))
        }
        if let m = value.wholeMatch(of: #/开球犯规：(.+)，黑八已重置，请选择继续方式/#), let why = reason(String(m.1)) {
            return form(.dailyRuleBreakFoulChoice, ("reason", why))
        }
        if let m = value.wholeMatch(of: #/已定组：(全色|花色)(，继续击球)?/#), let side = group(String(m.1)) {
            return form(m.2 == nil ? .dailyRuleAssign : .dailyRuleGroupContinue, ("group", side))
        }
        if let m = value.wholeMatch(of: #/(全色|花色)已清空，下一杆击打黑八/#), let side = group(String(m.1)) {
            return form(.dailyRuleGroupEmpty, ("group", side))
        }
        if let m = value.wholeMatch(of: #/(未进球|未进本组球)，(轮到全色|轮到花色|换手，球局仍开放|本次上手结束)/#),
           let next = Self.fixed[String(m.2)] {
            return form(m.1 == "未进球" ? .dailyRuleMissTurn : .dailyRuleMissOwn, ("turn", language.text(next)))
        }
        if let m = value.wholeMatch(of: #/(未进球，本次上手结束；|开球未进球，)开始第([0-9]+)次上手/#) {
            return form(m.1 == "开球未进球，" ? .dailyRuleDryVisit : .dailyRuleMissVisit, ("count", String(m.2)))
        }
        return nil
    }

    private func choice(_ value: String) -> String? {
        if let m = value.wholeMatch(of: #/先打完(全色|花色)球，再打黑八/#), let side = group(String(m.1)) {
            return form(.dailyRuleFinishGroup, ("group", side))
        }
        if let m = value.wholeMatch(of: #/请先击打(全色|花色)球/#), let side = group(String(m.1)) {
            return form(.dailyRuleChooseGroup, ("group", side))
        }
        if let m = value.wholeMatch(of: #/先碰([1-9])号球，可组合进9/#) {
            return form(.dailyRuleFirstCombo, ("ball", String(m.1)))
        }
        if let m = value.wholeMatch(of: #/请先碰([1-9])号球/#) {
            return form(.dailyRuleChooseFirst, ("ball", String(m.1)))
        }
        return nil
    }

    private func placement(_ value: String) -> String? {
        guard let m = value.wholeMatch(of: #/(?:(.+)；)?线后目标球已重置：([1-9]|1[0-5])号/#) else { return nil }
        let notice = form(.dailyRuleRespot, ("ball", String(m.2)))
        guard let source = m.1 else { return notice }
        let prefix = String(source)
        let result: String?
        if prefix == "接受球形，线后自由球" { result = language.text(.dailyRuleTakeHead) }
        else if prefix.hasSuffix("，线后自由球") { result = foul(prefix) }
        else { return nil }
        guard let result else { return nil }
        return form(.dailyRuleWithRespot, ("result", result), ("respot", notice))
    }

    func render(_ value: String) -> String? {
        if let key = Self.fixed[value] ?? Self.reasons[value] ?? Self.scores[value] { return language.text(key) }
        if value == "4 球" || value == "5 球" || value == "6 球" {
            return form(.homeRunoutDrill, ("count", String(value.prefix(1))))
        }
        if value.hasPrefix("玩家 ") || value.hasPrefix("追分 ") || value.hasPrefix("和局（") { return scoreboard(value) }
        if value.hasPrefix("第") || value.hasPrefix("旧规则") || value.hasSuffix(" · 自由球") || value.hasSuffix(" · 线后自由球") {
            return visitStatus(value)
        }
        if value.contains("线后目标球已重置：") { return placement(value) }
        if value.hasSuffix(" · 点「完成」进入击打，或「重开」换局") {
            let prefix = String(value.dropLast(" · 点「完成」进入击打，或「重开」换局".count))
            guard let key = Self.fixed[prefix], [Key.dailyRuleVoid, .dailyRuleBreakScratch, .dailyRuleSettled].contains(key) else { return nil }
            return form(.dailyRuleAfterBreak, ("settled", language.text(key)))
        }
        if let m = value.wholeMatch(of: #/([0-9]+)杆/#) {
            return form(m.1 == "1" ? .dailyRuleVisitOne : .dailyRuleVisitMany, ("count", String(m.1)))
        }
        if let m = value.wholeMatch(of: #/击球([0-9]+)次/#) {
            return form(m.1 == "1" ? .dailyRuleShotOne : .dailyRuleShotMany, ("count", String(m.1)))
        }
        if value.hasPrefix("请先") || value.hasPrefix("先") { return choice(value) }
        if value.hasPrefix("应先碰") || value.hasPrefix("首触") { return reason(value) }
        return ruling(value)
    }
}
