import SwiftUI

/// One context per mounted table. Measurements never feed the Foundation/table fitter.
private struct ControlLayoutContext {
    var defaults: [ControlLayoutGroup: CGRect] = [:]
    var placement = ControlLayoutPlacement.Result(frames: [:], status: .original)
    func translation(_ group: ControlLayoutGroup) -> CGSize {
        placement.translation(for: group, from: defaults)
    }
}
private struct ControlLayoutContextKey: EnvironmentKey {
    static let defaultValue: ControlLayoutContext? = nil
}
private extension EnvironmentValues {
    var controlLayoutContext: ControlLayoutContext? {
        get { self[ControlLayoutContextKey.self] }
        set { self[ControlLayoutContextKey.self] = newValue }
    }
    var legacyControlGroup: ControlLayoutGroup? {
        get { self[LegacyControlGroupKey.self] }
        set { self[LegacyControlGroupKey.self] = newValue }
    }
}
private struct LegacyControlGroupKey: EnvironmentKey { static let defaultValue: ControlLayoutGroup? = nil }
private struct FreeControlLegacyMeasurementsKey: PreferenceKey {
    static var defaultValue = FreeControlLegacyMeasurements()
    static func reduce(value: inout FreeControlLegacyMeasurements, nextValue: () -> FreeControlLegacyMeasurements) {
        let next = nextValue()
        value.groups.merge(next.groups) { _, new in new }
        value.controls.merge(next.controls) { _, new in new }
        value.obstacles += next.obstacles
    }
}
private struct ControlLayoutFramesKey: PreferenceKey {
    static var defaultValue: [ControlLayoutGroup: CGRect] = [:]
    static func reduce(value: inout [ControlLayoutGroup: CGRect], nextValue: () -> [ControlLayoutGroup: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

struct ControlLayoutFixedFramesKey: PreferenceKey {
    static var defaultValue: [CGRect] = []
    static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) { value += nextValue() }
}

private struct ControlLayoutFixedRegionModifier: ViewModifier {
    @Environment(\.controlLayoutContext) private var context
    func body(content: Content) -> some View {
        content.background {
            if context != nil {
                GeometryReader { proxy in
                    Color.clear.preference(key: ControlLayoutFixedFramesKey.self,
                        value: [proxy.frame(in: .named("controlLayout"))])
                        .preference(key: FreeControlLegacyMeasurementsKey.self,
                            value: .init(obstacles: [proxy.frame(in: .named("controlLayout"))]))
                }
            }
        }
    }
}

/// Camera anchors can already inherit a movement from the native power-column overlay.
enum ControlLayoutAnchorMotion { case none, instrument, instrumentVertical }
private struct ControlLayoutGroupModifier: ViewModifier {
    let group: ControlLayoutGroup
    let enabled: Bool
    let anchorMotion: ControlLayoutAnchorMotion
    @Environment(\.controlLayoutContext) private var context
    func body(content: Content) -> some View {
        let translation = enabled ? (context?.translation(group) ?? .zero) : .zero
        let instrument = context?.translation(.instrument) ?? .zero
        let inherited = anchorMotion == .instrument ? instrument
            : (anchorMotion == .instrumentVertical ? CGSize(width: 0, height: instrument.height) : .zero)
        content
            .environment(\.legacyControlGroup, enabled ? group : nil)
            .background {
                if enabled && context != nil {
                    GeometryReader { proxy in
                        let frame = proxy.frame(in: .named("controlLayout"))
                        Color.clear.preference(key: ControlLayoutFramesKey.self,
                            value: [group: frame.offsetBy(dx: -translation.width, dy: -translation.height)])
                            .preference(key: FreeControlLegacyMeasurementsKey.self,
                                value: .init(groups: [group: frame.offsetBy(dx: -translation.width, dy: -translation.height)]))
                            .preference(key: BTCloseupProtectedFramesKey.self, value: [proxy.frame(in: .global)])
                    }
                }
            }
            .offset(x: translation.width - inherited.width, y: translation.height - inherited.height)
    }
}

extension View {
    func controlLayoutFixedRegion() -> some View { modifier(ControlLayoutFixedRegionModifier()) }
    func controlLayoutGroup(_ group: ControlLayoutGroup, enabled: Bool = true, anchorMotion: ControlLayoutAnchorMotion = .none) -> some View {
        modifier(ControlLayoutGroupModifier(group: group, enabled: enabled, anchorMotion: anchorMotion))
    }
    @ViewBuilder func controlLayoutHost(page: TablePreferencePage, mode: ControlLayoutLayer, size: CGSize,
                           leading: CGRect, trailing: CGRect, defaultFits: Bool, obstacles: [CGRect] = [], busy: Bool,
                           handlesInsufficientSpace: Bool = true, editing: Binding<Bool> = .constant(false),
                           groupRegions: [ControlLayoutGroup: ControlLayoutPlacement.LaneRegions] = [:],
                           rulerHeight: CGFloat = 144, primaryTitle: String = "击球", sequenceReadOnly: Bool = false,
                           editorToolbarTop: CGFloat? = nil) -> some View {
        if page.usesFreeControlLayout {
            modifier(FreeControlHost(page: page, mode: mode == .threeD ? .threeD : .twoD, editing: editing,
                busy: busy, editorToolbarTop: editorToolbarTop, legacyInput: .init(page: CGRect(origin: .zero, size: size),
                    leading: CGRect(x: leading.minX, y: 44, width: leading.width, height: max(1, size.height - 44)),
                    trailing: CGRect(x: trailing.minX, y: 44, width: trailing.width, height: max(1, size.height - 44)),
                    defaults: [:], obstacles: obstacles, defaultFits: defaultFits, groupRegions: groupRegions)))
        } else {
            self
        }
    }
}

private struct FreeControlMeasurement: Equatable {
    var name: String
    var frame: CGRect
}
private struct FreeControlFramesKey: PreferenceKey {
    static var defaultValue: [String: FreeControlMeasurement] = [:]
    static func reduce(value: inout [String: FreeControlMeasurement], nextValue: () -> [String: FreeControlMeasurement]) {
        value.merge(nextValue()) { _, new in new }
    }
}
private struct FreeControlContext {
    var values: FreeControlValues
    var defaults: [String: FreeControlMeasurement]
    var windowSize: CGSize
    var hostOrigin: CGPoint
}
private struct FreeControlContextKey: EnvironmentKey {
    static var defaultValue: FreeControlContext? = nil
}
private extension EnvironmentValues {
    var freeControlContext: FreeControlContext? {
        get { self[FreeControlContextKey.self] }
        set { self[FreeControlContextKey.self] = newValue }
    }
}

/// The measuring background is outside the visual transform, so moving one control
/// never changes its baseline or any sibling's layout proposal.
private struct FreeControlItem: ViewModifier {
    let id: String
    let name: String
    var key: CueLanguage.Key?
    @Environment(\.cueLanguage) private var language
    @Environment(\.freeControlContext) private var context
    @Environment(\.legacyControlGroup) private var legacyGroup
    func body(content: Content) -> some View {
        let value = context?.values[id]
        let baseline = context?.defaults[id]?.frame
        let window = context?.windowSize ?? .zero
        let delta = value.flatMap { v in baseline.map {
            CGSize(width: v.x * window.width - $0.midX, height: v.y * window.height - $0.midY)
        }} ?? .zero
        content.scaleEffect(value?.scale ?? 1)
            .offset(x: delta.width, y: delta.height)
            .background {
                if context != nil {
                    GeometryReader { proxy in
                        // SwiftUI .global can belong to a presentation root. Persist
                        // window points using the native host's measured window origin.
                        let local = proxy.frame(in: .named("controlLayout"))
                        let origin = context?.hostOrigin ?? .zero
                        let base = local.offsetBy(dx: origin.x, dy: origin.y)
                        let actual = value.map { p in
                            CGRect(x: p.x * window.width - base.width * p.scale / 2,
                                   y: p.y * window.height - base.height * p.scale / 2,
                                   width: base.width * p.scale, height: base.height * p.scale)
                        } ?? base
                        Color.clear.preference(key: FreeControlFramesKey.self,
                            value: [id: .init(name: key.map { language.text($0) } ?? name, frame: base)])
                            .preference(key: FreeControlLegacyMeasurementsKey.self,
                                value: .init(controls: [id: .init(frame: base, group: legacyGroup)]))
                            .preference(key: BTCloseupProtectedFramesKey.self, value: [actual])
                    }
                }
            }
    }
}
extension View {
    func freeControlItem(_ id: String, key: CueLanguage.Key) -> some View {
        modifier(FreeControlItem(id: id, name: "", key: key))
    }

    func freeControlItem(_ id: String, name: String) -> some View { modifier(FreeControlItem(id: id, name: name)) }
}

/// A scroll viewport would clip both rendering and native touches after a button
/// leaves its original column. Free-layout controls retain their default slots
/// in an unclipped stack; non-layout consumers retain their original scroll behavior.
struct FreeControlColumn<Content: View>: View {
    @Environment(\.freeControlContext) private var context
    @ViewBuilder var content: () -> Content
    var body: some View {
        if context != nil { content() }
        else { ScrollView(.vertical) { content() }.scrollIndicators(.hidden) }
    }
}

private struct FreeLayoutToolButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.padding(.horizontal, 4)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle()).opacity(configuration.isPressed ? 0.65 : 1)
    }
}

/// Read the actual hosting window, including multiwindow bounds, without using UIScreen.
private struct FreeControlWindowProbe: UIViewRepresentable {
    typealias Viewport = ControlLayoutPlacement.Viewport
    var report: (Viewport) -> Void
    final class Probe: UIView {
        var report: ((Viewport) -> Void)?
        var reported: Viewport?
        override func didMoveToWindow() { super.didMoveToWindow(); reported = nil; publish() }
        override func layoutSubviews() { super.layoutSubviews(); publish() }
        override func safeAreaInsetsDidChange() { super.safeAreaInsetsDidChange(); publish() }
        func publish() {
            guard let window else { return }
            let safe = window.safeAreaInsets
            let next = Viewport(bounds: window.bounds, host: convert(bounds, to: window),
                                top: safe.top, bottom: safe.bottom)
            guard next != reported else { return }
            reported = next
            DispatchQueue.main.async { [weak self, weak window] in
                guard let self, let window, self.window === window, self.reported == next else { return }
                self.report?(next)
            }
        }
    }
    func makeUIView(context: Context) -> Probe { let view = Probe(); view.isUserInteractionEnabled = false; view.report = report; return view }
    func updateUIView(_ view: Probe, context: Context) { view.report = report; view.publish() }
}

private struct FreeControlMigrationPass: Equatable {
    let measurements: FreeControlLegacyMeasurements
    let viewport: ControlLayoutPlacement.Viewport?
    let page: CGRect
    let mode: FreeControlLayoutMode
    let busy: Bool
    let editing: Bool
    let legacyRevision: UInt64?
}

private extension ControlLayoutGroup {
    var measurementName: CueLanguage.Key {
        switch self {
        case .direction: .layoutDirectionGroup
        case .instrument: .layoutInstrumentGroup
        case .primary: .layoutPrimaryGroup
        case .replay: .layoutReplayGroup
        case .planning: .layoutPlanningGroup
        case .camera: .layoutCameraGroup
        case .information: .layoutInfoGroup
        case .keyboard: .layoutKeyboardGroup
        }
    }
}

private enum FreeLayoutIssue {
    case message(CueLanguage.Key)
    case pending(FreeControlLegacyConverter.PendingReason)

    static func failure(_ error: Error) -> Self {
        guard let reason = error as? ControlLayoutError else { return .message(.layoutReadOrSaveFailed) }
        switch reason {
        case .invalidConfiguration: return .message(.layoutInvalidConfiguration)
        case .unsupportedVersion: return .message(.layoutUnsupportedVersion)
        case .missingTemplate: return .message(.layoutMissingTemplate)
        case .unsupportedPage: return .message(.layoutUnsupportedPage)
        case .conflict: return .message(.layoutConflict)
        case .recoveryRequired: return .message(.layoutRecoveryRequired)
        case .duplicateTemplate: return .message(.layoutDuplicateTemplate)
        case .modeMismatch: return .message(.layoutModeMismatch)
        case .noCommonControls: return .message(.layoutNoCommonControls)
        }
    }

    func text(_ language: CueLanguage) -> String {
        switch self {
        case .message(let key): return language.text(key)
        case .pending(let reason):
            switch reason {
            case .window: return language.text(.layoutWaitingForWindow)
            case .rotation: return language.text(.layoutWaitingForRotation)
            case .otherWindow: return language.text(.layoutRequiresOtherWindow)
            case .controls: return language.text(.layoutWaitingForControls)
            case .measurement: return language.text(.layoutMeasurementFailed)
            case .notReady: return language.text(.layoutNotReady)
            case .groups(let groups):
                let names = groups.map { language.text($0.measurementName) }.sorted()
                return language.text(.layoutWaitingForGroups).replacingOccurrences(
                    of: "{groups}", with: names.joined(separator: language == .english ? ", " : "、"))
            }
        }
    }
}

// On iOS 17 SwiftUI's alert inherits the dark table's text color even when
// the alert is light. Keep the field and its enabled action in the same alert.
private struct LegacyLayoutNameAlert: UIViewControllerRepresentable {
    let title: String
    let hint: String
    let language: CueLanguage
    @Binding var name: String
    @Binding var isPresented: Bool
    let save: () -> Void

    final class Presenter: UIViewController {
        var entry: LegacyLayoutNameAlert?
        private weak var alert: UIAlertController?

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let entry, entry.isPresented, alert == nil else { return }
            let dialog = UIAlertController(title: entry.title, message: entry.hint, preferredStyle: .alert)
            alert = dialog
            let confirm = UIAlertAction(title: entry.language.text(.layoutSave), style: .default) { [weak self] _ in
                guard let entry = self?.entry, entry.isPresented else { return }
                entry.isPresented = false
                entry.save()
            }
            confirm.isEnabled = !entry.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            dialog.addTextField { [weak self] field in
                field.placeholder = entry.language.text(.layoutName)
                field.accessibilityIdentifier = "freeLayout.name"
                field.text = entry.name
                field.textColor = .label
                field.addAction(UIAction { [weak self, weak field] _ in
                    let text = field?.text ?? ""
                    self?.entry?.name = text
                    confirm.isEnabled = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                }, for: .editingChanged)
            }
            dialog.addAction(UIAlertAction(title: entry.language.text(.layoutCancel), style: .cancel) { [weak self] _ in
                self?.entry?.isPresented = false
            })
            dialog.addAction(confirm)
            present(dialog, animated: true)
        }

        func close() {
            entry = nil
            if let alert, !alert.isBeingDismissed { alert.dismiss(animated: false) }
        }
    }

    func makeUIViewController(context: Context) -> Presenter { Presenter() }
    func updateUIViewController(_ controller: Presenter, context: Context) { controller.entry = self }
    static func dismantleUIViewController(_ controller: Presenter, coordinator: ()) { controller.close() }
}

private struct FreeControlHost: ViewModifier {
    @Environment(\.cueLanguage) private var language

    private func modeText(_ key: CueLanguage.Key) -> String {
        language.text(key).replacingOccurrences(of: "{mode}", with: mode.title)
    }

    let page: TablePreferencePage
    let mode: FreeControlLayoutMode
    @Binding var editing: Bool
    let busy: Bool
    let editorToolbarTop: CGFloat?
    let legacyInput: ControlLayoutPlacement.Input
    @ObservedObject private var store = FreeControlLayoutStore.shared
    @State private var frames: [String: FreeControlMeasurement] = [:]
    @State private var viewport: ControlLayoutPlacement.Viewport?
    private var windowSize: CGSize { viewport?.bounds.size ?? .zero }
    private var hostFrame: CGRect { viewport?.host ?? .zero }
    @State private var draft: FreeControlValues?
    @State private var selected: String?
    @State private var collapsed = false
    @State private var undo: [FreeControlValues] = []
    @State private var redo: [FreeControlValues] = []
    @State private var gestureStart: FreeControlValues?
    @State private var gestureOrigin: FreeControlPlacement?
    @State private var revision: UInt64 = 0
    @State private var templateID = UUID()
    @State private var name = ""
    @State private var showName = false
    @State private var error: FreeLayoutIssue?
    @State private var sourceTemplate: FreeControlTemplate?
    @State private var legacyMeasurements = FreeControlLegacyMeasurements()
    @State private var conflict = false
    @State private var saveOnly = false
    @State private var draftCreatedAt = Date()
    @State private var showScaleValue = false
    @State private var scaleText = ""

    // Enable only verified rollout pages; remaining pages retain their entry flow.
    @State private var toolbarOrigin: CGPoint?
    @State private var toolbarDragOrigin: CGPoint?
    @State private var showTemplates = false
    @State private var showLegacyTemplates = false
    @State private var templatePanelSize = CGSize.zero
    @State private var showReset = false
    @State private var deletingTemplate: FreeControlTemplate?
    @State private var menuAnchors: [String: CGRect] = [:]
    private enum TemplateActionTarget: Equatable {
        case pageDefault
        case personal(UUID)

        var anchorID: String {
            switch self {
            case .pageDefault: return "default"
            case .personal(let id): return id.uuidString
            }
        }
    }
    @State private var actionTarget: TemplateActionTarget?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func orderedCameraColumn(_ values: FreeControlValues) -> FreeControlValues {
        guard mode == .threeD else { return values }
        return FreeCameraColumnLayout.ordered(values, frames: frames.mapValues(\.frame), window: windowSize)
    }
    private var values: FreeControlValues {
        if editing, let draft { return draft }
        return orderedCameraColumn(store.values(page: page, mode: mode))
    }
    /// Only the new separation pages opt in: resizing may temporarily use native slots,
    /// while saved placements and the editor retain the user's original intent.
    private var renderedValues: FreeControlValues {
        guard !editing, page == .separationPractice2D || page == .separationPractice3D || page == .twoBallPractice2D || page == .twoBallPractice3D || page == .threeBallPractice2D || page == .threeBallPractice3D else { return values }
        let sourceID = store.archive.pageSources?[FreeControlArchive.key(page: page, mode: mode)]
        let source = store.archive.templates.first(where: { $0.id == sourceID })?.sourceWindow
        return FreeControlResizeSafety.needsNativeSlots(values: values,
            frames: frames.mapValues(\.frame), window: windowSize, source: source) ? [:] : values
    }
    private var canMeasure: Bool { windowSize.width > 0 && windowSize.height > 0 }
    private func placement(_ id: String) -> FreeControlPlacement {
        if let value = values[id] { return value }
        let rect = frames[id]?.frame ?? .zero
        return .init(x: rect.midX / max(1, windowSize.width), y: rect.midY / max(1, windowSize.height))
    }
    private func displayedFrame(_ id: String) -> CGRect {
        let p = placement(id), size = frames[id]?.frame.size ?? .zero
        return CGRect(x: p.x * windowSize.width - size.width * p.scale / 2 - hostFrame.minX,
                      y: p.y * windowSize.height - size.height * p.scale / 2 - hostFrame.minY,
                      width: size.width * p.scale, height: size.height * p.scale)
    }
    func body(content: Content) -> some View {
        content
            .allowsHitTesting(!editing)
            .accessibilityHidden(editing)
            .environment(\.freeControlContext, .init(values: renderedValues, defaults: frames,
                windowSize: windowSize, hostOrigin: hostFrame.origin))
            // Identity context measures the legacy groups without applying their constraints to v2.
            .environment(\.controlLayoutContext, ControlLayoutContext())
            .coordinateSpace(name: "controlLayout")
            .background(FreeControlWindowProbe { if viewport != $0 { viewport = $0 } }
            // iOS 17 can hit the SwiftUI PlatformViewHost even though the
            // measuring UIView itself has user interaction disabled.
            .allowsHitTesting(false)
            .accessibilityHidden(true))
            .onPreferenceChange(FreeControlFramesKey.self) { if frames != $0 { frames = $0 } }
            .onPreferenceChange(FreeControlLegacyMeasurementsKey.self) { legacyMeasurements = $0 }
            .task(id: FreeControlMigrationPass(measurements: legacyMeasurements, viewport: viewport,
                page: legacyInput.page, mode: mode, busy: busy, editing: editing,
                legacyRevision: store.legacyArchive?.revision)) {
                // Navigation and rotation publish intermediate native frames; only use a settled pass.
                do { try await Task.sleep(nanoseconds: 300_000_000) } catch { return }
                migrateLegacy()
            }
            .overlay(alignment: .topLeading) {
                if editing { editor }
            }
            .overlay {
                if editing, store.loadError != nil {
                    BTDecisionPanel {
                        Text(language.text(.layoutReadFailed)).accessibilityIdentifier("freeLayout.readIssue")
                        Button(language.text(.layoutRetryRead)) { store.reload() }
                            .buttonStyle(BTDecisionActionStyle(isPrimary: true))
                            .accessibilityIdentifier("freeLayout.retryRead")
                        Button(language.text(.layoutBack)) { editing = false }
                            .buttonStyle(BTDecisionActionStyle())
                            .accessibilityIdentifier("freeLayout.exitRead")
                    }
                }
            }
            .ignoresSafeArea(.keyboard)
            .onChange(of: editing) { _, active in
                if active {
                    store.reload(); revision = store.pageRevision(page: page, mode: mode)
                    draft = nil; selected = nil; collapsed = false; undo = []; redo = []
                    sourceTemplate = nil
                    conflict = false; saveOnly = false
                    templateID = UUID(); error = nil
                    toolbarOrigin = nil; toolbarDragOrigin = nil; showTemplates = false; showLegacyTemplates = false; showReset = false
                    begin(values: store.values(page: page, mode: mode))
                } else { draft = nil; gestureStart = nil; gestureOrigin = nil }
            }
            .background {
                if #unavailable(iOS 18.0) {
                    if showName {
                        LegacyLayoutNameAlert(title: nameTitle, hint: nameHint, language: language,
                                              name: $name, isPresented: $showName, save: save)
                            .frame(width: 0, height: 0)
                    }
                }
            }
            .alert(nameTitle, isPresented: swiftUINamePresentation) {
                TextField(language.text(.layoutName), text: $name).accessibilityIdentifier("freeLayout.name")
                Button(language.text(.layoutCancel), role: .cancel) {}
                Button(language.text(.layoutSave)) { save() }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            } message: { Text(nameHint) }
            .alert(language.text(.layoutFailed), isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                if conflict && draft != nil {
                    Button(language.text(.layoutKeepDraft), role: .cancel) { error = nil }
                    Button(language.text(.layoutSaveCopy)) { error = nil; templateID = UUID(); saveOnly = true; showName = true }
                    Button(language.text(.layoutReload)) {
                        checkpoint(); store.reload()
                        if store.loadError != nil { error = .message(.layoutReadFailed) }
                        else {
                            revision = store.pageRevision(page: page, mode: mode)
                            draft = store.values(page: page, mode: mode); selected = nil
                            templateID = UUID(); saveOnly = false; conflict = false; error = nil
                        }
                    }
                } else {
                    Button(language.text(.layoutBack), role: .cancel) { error = nil }
                }
            } message: { Text(error?.text(language) ?? "") }
            .alert(language.text(.layoutScaleTitle), isPresented: $showScaleValue) {
                TextField(language.text(.layoutScaleSample), text: $scaleText).keyboardType(.decimalPad)
                    .accessibilityIdentifier("freeLayout.scaleValue")
                Button(language.text(.layoutCancel), role: .cancel) {}
                Button(language.text(.layoutConfirm)) { setScaleValue() }
            }
            .alert(language.text(.layoutDeleteQuestion), isPresented: Binding(get: { deletingTemplate != nil }, set: { if !$0 { deletingTemplate = nil } })) {
                Button(language.text(.layoutCancel), role: .cancel) { deletingTemplate = nil }
                Button(language.text(.layoutDelete), role: .destructive) {
                    guard let template = deletingTemplate else { return }
                    do {
                        try store.deleteLocal(template, page: page, mode: mode)
                        if sourceTemplate?.id == template.id { sourceTemplate = nil; templateID = UUID(); name = "" }
                    } catch { self.error = .failure(error) }
                    deletingTemplate = nil
                }.accessibilityIdentifier("freeLayout.confirmDelete")
            } message: { Text(language.text(.layoutDeleteHint)) }

    }

    private var editor: some View {
        ZStack(alignment: .topLeading) {
            Color.clear.contentShape(Rectangle())
            if draft != nil && canMeasure {
                ForEach(frames.keys.sorted(), id: \.self) { id in
                    let rect = displayedFrame(id)
                    RoundedRectangle(cornerRadius: BTRadius.md)
                        .fill(Color.btAccent.opacity(collapsed ? 0 : (selected == id ? 0.16 : 0.03)))
                        .overlay(RoundedRectangle(cornerRadius: BTRadius.md).stroke(selected == id ? Color.btAccent : HUDStyle.hairline, lineWidth: collapsed ? 0 : (selected == id ? 2 : 1)))
                        .frame(width: max(1, rect.width), height: max(1, rect.height))
                        .contentShape(Rectangle())
                        .position(x: rect.midX, y: rect.midY)
                        .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .global)
                            .onChanged { value in
                                selected = id
                                if gestureStart == nil {
                                    gestureStart = draft ?? [:]
                                    gestureOrigin = placement(id)
                                }
                                let start = gestureOrigin ?? placement(id)
                                draft?[id] = .init(x: start.x + value.translation.width / windowSize.width,
                                                  y: start.y + value.translation.height / windowSize.height, scale: start.scale)
                            }.onEnded { _ in finishGesture() })
                        .simultaneousGesture(TapGesture().onEnded { selected = id })
                        .zIndex(selected == id ? 1 : 0)
                        .accessibilityElement().accessibilityLabel(frames[id]?.name ?? id)
                        .accessibilityAddTraits(.isButton)
                        .accessibilityIdentifier("freeLayout.select.\(id)")
                        .accessibilityAction { selected = id }
                }
            }
            floatingTools.zIndex(2)
        }
        .frame(width: hostFrame.width, height: hostFrame.height)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("freeLayout.editor")
        // Layout tools use one dark appearance regardless of the surrounding page.
        .environment(\.colorScheme, .dark)
    }

    // Toolbar points are host-local, independent of the window-normalized control placements.
    // Only the toolbar is kept reachable. User controls remain free to cross the safe area.
    private var toolbarSize: CGSize {
        CGSize(width: collapsed ? 196 : min(480, max(280, hostFrame.width - 16)), height: collapsed ? 52 : 104)
    }
    private func reachableToolbar(_ point: CGPoint) -> CGPoint {
        CGPoint(x: min(max(8, point.x), max(8, hostFrame.width - toolbarSize.width - 8)),
                y: min(max(8, point.y), max(8, hostFrame.height - toolbarSize.height - 8)))
    }
    private var toolbarPoint: CGPoint {
        // The page supplies the visible palette edge in host-local points, not its larger hit boxes.
        return reachableToolbar(toolbarOrigin ?? CGPoint(x: (hostFrame.width - toolbarSize.width) / 2,
                                                         y: editorToolbarTop ?? 64))
    }
    private var hasDropdown: Bool { showTemplates || showReset }
    private func closeDropdown() { showTemplates = false; showLegacyTemplates = false; showReset = false; actionTarget = nil }
    private var dropdownAnchor: CGRect {
        menuAnchors[showReset ? "reset" : "templates"] ?? CGRect(origin: toolbarPoint, size: toolbarSize)
    }
    private var dropdownBelow: Bool {
        hostFrame.height - dropdownAnchor.maxY >= dropdownAnchor.minY
    }
    private var dropdownCapacity: CGFloat {
        max(60, (dropdownBelow ? hostFrame.height - dropdownAnchor.maxY : dropdownAnchor.minY) - 14)
    }
    private var dropdownFrame: CGRect {
        let width = min(288, hostFrame.width - 16)
        return CGRect(x: min(max(8, dropdownAnchor.minX), max(8, hostFrame.width - width - 8)),
                      y: dropdownBelow ? dropdownAnchor.maxY + 6 : dropdownAnchor.minY - 6 - templatePanelSize.height,
                      width: width, height: templatePanelSize.height)
    }
    private func actionMenuFrame(_ anchor: CGRect, rowCount: Int) -> CGRect {
        let width: CGFloat = 176, height = CGFloat(rowCount) * 44 + 8
        let right = dropdownFrame.maxX + 6
        let x = right + width <= hostFrame.width - 8 ? right : dropdownFrame.minX - 6 - width
        return CGRect(x: max(8, x), y: min(max(8, anchor.minY - 4), max(8, hostFrame.height - height - 8)),
                      width: width, height: height)
    }
    private var floatingTools: some View {
        ZStack(alignment: .topLeading) {
            if hasDropdown {
                Color.clear.contentShape(Rectangle()).onTapGesture { closeDropdown() }
                .accessibilityLabel(language.text(.layoutCloseMenu)).accessibilityIdentifier("freeLayout.dismissMenu")
            }
            VStack(spacing: 0) {
                if collapsed {
                    HStack(spacing: 0) {
                        toolbarHandle
                        Button { toggleToolbar() } label: { Label(language.text(.layoutTools), systemImage: "chevron.down").lineLimit(2) }
                            .accessibilityLabel(language.text(.layoutExpand)).accessibilityIdentifier("freeLayout.collapse")
                        Button { editing = false } label: { Image(systemName: "xmark") }
                            .accessibilityLabel(language.text(.layoutCancelEdit)).accessibilityIdentifier("freeLayout.cancel")
                    }
                } else {
                    floatingHeader
                    floatingSelection
                        // A one-pixel spacer can round the second row below 44 pt at 3x.
                        .overlay(alignment: .top) { Divider().allowsHitTesting(false) }
                }
            }
            .font(.btFootnote).foregroundStyle(Color.btText)
            .buttonStyle(FreeLayoutToolButtonStyle()).tint(.btPrimary)
            .padding(4).frame(width: toolbarSize.width, height: toolbarSize.height)
            .modifier(DailyLayoutEditorSurface())
            .contentShape(Rectangle()).onTapGesture { closeDropdown() }
            .position(x: toolbarPoint.x + toolbarSize.width / 2, y: toolbarPoint.y + toolbarSize.height / 2)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("freeLayout.floatingToolbar")
            if hasDropdown && !collapsed {
                DailyLayoutDropdown(title: dropdownTitle, capacity: dropdownCapacity,
                    back: nil,
                    close: closeDropdown) { dropdownItems }
                    .frame(width: min(288, hostFrame.width - 16))
                    .onGeometryChange(for: CGSize.self) { $0.size } action: { templatePanelSize = $0 }
                    .position(x: dropdownFrame.midX, y: dropdownFrame.midY)
                    .overlayPreferenceValue(DailyLayoutActionAnchorsKey.self) { anchors in
                        GeometryReader { geometry in
                            if let target = actionTarget, let anchor = anchors[target.anchorID] {
                                templateActionMenu(target, anchor: geometry[anchor])
                            }
                        }
                    }
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .coordinateSpace(name: "dailyLayoutTools")
        .onPreferenceChange(DailyLayoutMenuAnchorsKey.self) { menuAnchors = $0 }
    }
    private func templateActionMenu(_ target: TemplateActionTarget, anchor: CGRect) -> some View {
        let rect = actionMenuFrame(anchor, rowCount: target == .pageDefault ? 1 : 4)
        return VStack(spacing: 0) {
            switch target {
            case .pageDefault:
                Button { useDefault() } label: { Label(language.text(.layoutApply), systemImage: "checkmark") }
                    .accessibilityIdentifier("freeLayout.useDefault")
            case .personal(let id):
                if let template = personalTemplates.first(where: { $0.id == id }) {
                    templateActions(template)
                }
            }
        }
        .buttonStyle(DailyLayoutMenuButtonStyle())
        .font(.btSubheadline).foregroundStyle(Color.btText).tint(.btPrimary)
        .padding(.vertical, 4).frame(width: rect.width, height: rect.height)
        .modifier(DailyLayoutEditorSurface())
        .position(x: rect.midX, y: rect.midY)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("freeLayout.templateSubmenu")
    }
    private func toggleToolbar() {
        toolbarOrigin = toolbarPoint
        closeDropdown()
        withAnimation(reduceMotion ? nil : BTMotion.easeFast) { collapsed.toggle() }
    }
    private var dropdownTitle: String { showReset ? language.text(.layoutResetTitle) : (showLegacyTemplates ? language.text(.layoutRecover) : modeText(.layoutTemplates)) }
    @ViewBuilder private var dropdownItems: some View {
        if showReset {
            Button(language.text(.layoutRestoreOne)) {
                if let id = selected { checkpoint(); draft?.removeValue(forKey: id) }; closeDropdown()
            }.disabled(selected == nil).accessibilityIdentifier("freeLayout.resetSelected")
            Divider().padding(.horizontal, 12)
            Button(language.text(.layoutRestoreAll)) { checkpoint(); draft = [:]; closeDropdown() }.accessibilityIdentifier("freeLayout.resetAll")
            Divider().padding(.horizontal, 12)
            Button(language.text(.layoutRedo)) {
                if let last = redo.popLast() { undo.append(draft ?? [:]); draft = last }; closeDropdown()
            }.disabled(redo.isEmpty).accessibilityIdentifier("freeLayout.redo")
        } else if showLegacyTemplates {
            Button(language.text(.layoutBackToPage)) { showLegacyTemplates = false }
            Text(language.text(.layoutRecoverHint))
                .font(.btCaption).foregroundStyle(Color.btTextSecondary).padding(12)
            if store.legacyError != nil { Text(language.text(.layoutReadLegacy)).font(.btCaption).padding(12) }
            ForEach((store.legacyArchive?.templates.values.map { $0 } ?? []).sorted { $0.name < $1.name }) { template in
                Button(template.name) { recoverLegacy(template.id, name: template.name) }
                    .accessibilityIdentifier("freeLayout.recoverLegacy." + template.id.uuidString)
            }
            ForEach(unassignedTemplates) { template in
                Button(template.displayName) {
                    do {
                        begin(values: try store.recoverUnassignedDraft(template, page: page, mode: mode))
                        name = FreeControlTemplate.userName(template.baseName)
                    } catch { self.error = .failure(error) }
                }.disabled(template.mode != mode)
            }
        } else {
            HStack(spacing: 8) {
                Button { begin(values: [:]) } label: {
                    Label(modeText(.layoutPageDefault), systemImage: "house")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier("freeLayout.default")
                Button {
                    actionTarget = actionTarget == .pageDefault ? nil : .pageDefault
                } label: {
                    Image(systemName: "ellipsis")
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .anchorPreference(key: DailyLayoutActionAnchorsKey.self, value: .bounds) { ["default": $0] }
                .buttonStyle(.plain)
                .accessibilityLabel(language.text(.layoutDefaultSettings))
                .accessibilityIdentifier("freeLayout.defaultActions")
            }.padding(.trailing, 4)
                .background(actionTarget == .pageDefault ? Color.btPrimaryMuted : .clear)
            ForEach(personalTemplates) { template in
                Divider().padding(.horizontal, 12)
                HStack(spacing: 8) {
                    Text(template.displayName).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                    if template.pinnedAt != nil {
                        Image(systemName: "pin.fill").font(.btCaption).foregroundStyle(Color.btTextSecondary)
                    }
                    Button {
                        actionTarget = actionTarget == .personal(template.id) ? nil : .personal(template.id)
                    } label: {
                        Image(systemName: "ellipsis").frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .anchorPreference(key: DailyLayoutActionAnchorsKey.self, value: .bounds) { [template.id.uuidString: $0] }
                    .buttonStyle(.plain)
                    .accessibilityLabel(language.text(.layoutTemplateSettings).replacingOccurrences(of: "{name}", with: template.displayName))
                    .accessibilityIdentifier("freeLayout.templateActions." + template.id.uuidString)
                }
                .padding(.leading, 12).padding(.trailing, 4).frame(minHeight: 44)
                .background(actionTarget == .personal(template.id) ? Color.btPrimaryMuted : .clear)
                .accessibilityElement(children: .contain).accessibilityIdentifier("freeLayout.template." + template.id.uuidString)
            }
            if store.legacyArchive?.templates.isEmpty == false || store.legacyError != nil || !unassignedTemplates.isEmpty {
                Divider().padding(.horizontal, 12)
                Button { showLegacyTemplates = true; actionTarget = nil } label: {
                    HStack { Text(language.text(.layoutRecover)); Spacer(); Image(systemName: "chevron.right") }
                }.accessibilityIdentifier("freeLayout.legacyRecovery")
            }
        }
    }

    private var unassignedTemplates: [FreeControlTemplate] {
        store.archive.templates.filter { TablePreferencePage(rawValue: $0.sourcePage)?.supportsControlLayoutEditing != true }
    }

    private func measuredLegacyInput() -> (ControlLayoutPlacement.Input, ControlLayoutDomain) {
        var input = legacyInput
        input.defaults = mode == .twoD ? legacyMeasurements.groups.filter { $0.key != .camera } : legacyMeasurements.groups
        input.obstacles += legacyMeasurements.obstacles
        let domain: ControlLayoutDomain = UIDevice.current.userInterfaceIdiom == .pad
            ? (windowSize.height > windowSize.width ? .padPortrait : .padLandscape) : .phoneLandscape
        if UIDevice.current.userInterfaceIdiom == .phone, page == .dailyClearance {
            input.phoneViewport = viewport
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains(where: { $0.hasPrefix("-dailyLayout.viewport=") }) {
                input.phoneViewport = nil
            }
            #endif
        }
        return (input, domain)
    }

    private func recoverLegacy(_ id: UUID, name: String) {
        let (input, domain) = measuredLegacyInput()
        do {
            let result = try store.recoverLegacyDraft(id, page: page, mode: mode, domain: domain,
                input: input, controls: legacyMeasurements.controls,
                window: .init(width: windowSize.width, height: windowSize.height))
            if let pending = result.reason { error = .pending(pending); return }
            begin(values: result.values); self.name = FreeControlTemplate.userName(name)
        } catch { self.error = .failure(error) }
    }

    @ViewBuilder private func templateActions(_ template: FreeControlTemplate) -> some View {
        Button { use(template) } label: { Label(language.text(.layoutApply), systemImage: "checkmark") }
            .accessibilityIdentifier("freeLayout.useTemplate")
        Button {
            do {
                try store.validateLocal(template, page: page, mode: mode)
                begin(values: template.values)
                sourceTemplate = template; name = FreeControlTemplate.userName(template.baseName)
            } catch { self.error = .failure(error) }
        } label: { Label(language.text(.layoutEdit), systemImage: "pencil") }
            .accessibilityIdentifier("freeLayout.editTemplate")
        Button {
            do {
                try store.setPinnedLocal(template, pinned: template.pinnedAt == nil, page: page, mode: mode)
                if sourceTemplate?.id == template.id { sourceTemplate = store.archive.templates.first { $0.id == template.id } }
                actionTarget = nil
            } catch { self.error = .failure(error) }
        } label: { Label(language.text(template.pinnedAt == nil ? .layoutPin : .layoutUnpin), systemImage: "pin") }
            .accessibilityIdentifier("freeLayout.pinTemplate")
        Button(role: .destructive) { actionTarget = nil; deletingTemplate = template } label: {
            Label(language.text(.layoutDelete), systemImage: "trash").foregroundStyle(Color.red)
        }.accessibilityIdentifier("freeLayout.deleteTemplate")
    }

    private var toolbarHandle: some View {
        Image(systemName: "line.3.horizontal")
            .foregroundStyle(Color.btTextSecondary)
            .frame(width: 44, height: 44).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { value in
                    if toolbarDragOrigin == nil { toolbarDragOrigin = toolbarPoint }
                    let start = toolbarDragOrigin ?? toolbarPoint
                    toolbarOrigin = reachableToolbar(CGPoint(x: start.x + value.translation.width, y: start.y + value.translation.height))
                    closeDropdown()
                }.onEnded { _ in toolbarDragOrigin = nil })
            .accessibilityElement().accessibilityLabel(language.text(.layoutDragToolbar))
            .accessibilityIdentifier("freeLayout.toolbarHandle")
            .accessibilityAction(named: language.text(.layoutMoveTop)) { toolbarOrigin = nil }
            .accessibilityAction(named: language.text(.layoutMoveBottom)) {
                toolbarOrigin = reachableToolbar(CGPoint(x: toolbarPoint.x, y: hostFrame.height))
            }
    }
    private func toolLabel(_ key: CueLanguage.Key, symbol: String) -> some View {
        ViewThatFits(in: .horizontal) {
            Text(language.text(key)).lineLimit(1).fixedSize(horizontal: true, vertical: false)
            Image(systemName: symbol)
        }
        .accessibilityLabel(language.text(key))
    }

    private var currentLayoutName: String {
        sourceTemplate?.displayName ?? modeText(
            store.values(page: page, mode: mode).isEmpty ? .layoutPageDefault : .layoutCurrent)
    }

    private var floatingHeader: some View {
        HStack(spacing: 0) {
            toolbarHandle
            Button { let next = !showTemplates; closeDropdown(); showTemplates = next } label: {
                HStack(spacing: 4) {
                    ViewThatFits(in: .horizontal) {
                        Text(currentLayoutName).lineLimit(1).fixedSize(horizontal: true, vertical: false)
                        Text(mode.title).lineLimit(1).fixedSize(horizontal: true, vertical: false)
                        Image(systemName: "square.stack")
                    }
                    Image(systemName: showTemplates ? "chevron.up" : "chevron.down").font(.btCaption2)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.accessibilityLabel(currentLayoutName).accessibilityIdentifier("freeLayout.templates")
                .modifier(DailyLayoutMenuAnchor(id: "templates"))
                .background(showTemplates ? Color.btPrimaryMuted : .clear, in: RoundedRectangle(cornerRadius: BTRadius.sm))
            Button {
                guard let last = undo.popLast() else { return }; redo.append(draft ?? [:]); draft = last
            } label: { toolLabel(.layoutUndo, symbol: "arrow.uturn.backward") }
                .disabled(undo.isEmpty).accessibilityIdentifier("freeLayout.undo")
            Button { let next = !showReset; closeDropdown(); showReset = next } label: {
                toolLabel(.layoutReset, symbol: "arrow.counterclockwise")
            }
                .accessibilityIdentifier("freeLayout.resetMenu")
                .modifier(DailyLayoutMenuAnchor(id: "reset"))
                .background(showReset ? Color.btPrimaryMuted : .clear, in: RoundedRectangle(cornerRadius: BTRadius.sm))
            Button { editing = false } label: { toolLabel(.layoutCancel, symbol: "xmark") }
                .accessibilityIdentifier("freeLayout.cancel")
            Button { showName = true } label: {
                toolLabel(.layoutSaveTemplate, symbol: "square.and.arrow.down").foregroundStyle(.white).padding(.horizontal, 4)
                    .frame(height: 36).background(Color.btPrimary, in: RoundedRectangle(cornerRadius: BTRadius.sm))
            }.accessibilityIdentifier("freeLayout.save")
        }
    }
    private var floatingSelection: some View {
        HStack(spacing: 0) {
            Text(selected.flatMap { frames[$0]?.name } ?? language.text(.layoutNoSelection))
                .lineLimit(2)
                .frame(width: language == .english && toolbarSize.width >= 400 ? 120 : 88)
                .accessibilityIdentifier("freeLayout.selectedName")
            if let id = selected {
                Button { resizeSelected(id, by: -0.05) } label: { Image(systemName: "minus") }
                    .accessibilityLabel(language.text(.layoutShrink)).accessibilityIdentifier("freeLayout.smaller")
                Slider(value: Binding(get: { min(2.5, max(0.25, placement(id).scale)) }, set: { value in
                    var p = placement(id); p.scale = value; draft?[id] = p
                }), in: 0.25...2.5, onEditingChanged: { active in
                    if active { gestureStart = draft ?? [:] } else { finishGesture() }
                }).id(id).accessibilityLabel(language.text(.layoutSize)).accessibilityIdentifier("freeLayout.scale")
                Button { resizeSelected(id, by: 0.05) } label: { Image(systemName: "plus") }
                    .accessibilityLabel(language.text(.layoutEnlarge)).accessibilityIdentifier("freeLayout.larger")
                Button(String(format: "%.0f%%", placement(id).scale * 100)) {
                    scaleText = String(format: "%.2f", placement(id).scale * 100); showScaleValue = true
                }.frame(minWidth: 50).monospacedDigit().accessibilityIdentifier("freeLayout.exactScale")
            } else {
                Text(language.text(.layoutSelectHint)).font(.btCaption).foregroundStyle(Color.btTextSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button { toggleToolbar() } label: { Image(systemName: "chevron.up") }
                .accessibilityLabel(language.text(.layoutCollapse))
                .accessibilityIdentifier("freeLayout.collapse")
        }
    }
    private func resizeSelected(_ id: String, by amount: Double) {
        checkpoint(); var p = placement(id); p.scale = max(0.01, p.scale + amount); draft?[id] = p
    }

    private var personalTemplates: [FreeControlTemplate] { store.localTemplates(page: page, mode: mode) }
    private func useDefault() {
        do {
            try store.restore(page: page, mode: mode, expectedPageRevision: revision)
            editing = false
        } catch { self.error = .failure(error) }
    }

    private func use(_ template: FreeControlTemplate) {
        do {
            try store.applyLocal(template.id, page: page, mode: mode, expectedPageRevision: revision)
            editing = false
        } catch { self.error = .failure(error) }
    }

    private func begin(values: FreeControlValues) {
        draft = orderedCameraColumn(values); selected = nil; undo = []; redo = []; templateID = UUID(); name = ""; sourceTemplate = nil
        saveOnly = false; conflict = false; draftCreatedAt = Date(); closeDropdown()
    }
    private func setScaleValue() {
        guard let id = selected,
              let percentage = Double(scaleText.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")),
              percentage.isFinite, percentage > 0, percentage / 100 > 0 else {
            error = .message(.layoutInvalidScale); return
        }
        checkpoint(); var value = placement(id); value.scale = percentage / 100; draft?[id] = value
    }
    private func migrateLegacy() {
        guard !editing, !busy, canMeasure, !legacyMeasurements.groups.isEmpty,
              !legacyMeasurements.controls.isEmpty else { return }
        guard UIDevice.current.userInterfaceIdiom == .pad || windowSize.width > windowSize.height else { return }
        let (input, domain) = measuredLegacyInput()
        let window = FreeControlWindow(width: windowSize.width, height: windowSize.height)
        guard input.matchesWindow(window, for: page, domain: domain) else { return }
        do {
            try store.migrateMeasuredPage(page: page, pageTitle: page.layoutTitle, mode: mode, domain: domain,
                input: input, controls: legacyMeasurements.controls, window: window)
        } catch { self.error = .failure(error) }
    }
    private func checkpoint() { undo.append(draft ?? [:]); redo = [] }
    private func finishGesture() {
        if let start = gestureStart, start != draft { undo.append(start); redo = [] }
        gestureStart = nil
        gestureOrigin = nil
    }
    private var nameTitle: String {
        modeText(sourceTemplate != nil && !saveOnly ? .layoutSaveChanges : .layoutSaveNew)
    }
    private var nameHint: String { modeText(saveOnly ? .layoutSaveOnlyHint : .layoutNameHint) }
    private var swiftUINamePresentation: Binding<Bool> {
        if #available(iOS 18.0, *) { return $showName }
        return .constant(false)
    }

    private func save() {
        guard canMeasure else { return }
        var result = draft ?? [:]
        // Capture each currently registered control, not the geometry of a group.
        for id in frames.keys where result[id] == nil { result[id] = placement(id) }
        do {
            if saveOnly {
                try store.saveCopyOnly(.init(id: templateID, baseName: name, mode: mode, sourcePage: page.rawValue,
                    createdAt: draftCreatedAt, values: result,
                    sourceWindow: .init(width: windowSize.width, height: windowSize.height), sourceTemplateID: sourceTemplate?.id))
            } else if let sourceTemplate {
                try store.validateLocal(sourceTemplate, page: page, mode: mode)
                try store.updateLocal(sourceTemplate, name: name, values: result, expectedPageRevision: revision,
                                      sourceWindow: .init(width: windowSize.width, height: windowSize.height))
            } else {
                try store.saveNew(id: templateID, name: name, page: page, mode: mode,
                                  values: result, expectedPageRevision: revision,
                                  sourceWindow: .init(width: windowSize.width, height: windowSize.height),
                                  sourceTemplateID: sourceTemplate?.id)
            }
            editing = false
        } catch { conflict = error as? ControlLayoutError == .conflict; self.error = .failure(error) }
    }
}


extension DailyLayoutMetrics.Palette {
    /// Same page-local hit bounds used by Palette.fits and DailyTemplateHeader, including the black-ball wing.
    func controlLayoutProtectionFrames(table: CGRect) -> [CGRect] {
        guard fits else { return [] }
        let hitHeight = twoRows ? height : max(44, height)
        let rect = CGRect(x: table.midX - targetWidth / 2,
                          y: centerY - hitHeight / 2,
                          width: targetWidth, height: hitHeight)
        var result = [rect]
        if wingWidth > 0 {
            result.append(CGRect(x: rect.maxX + 4, y: centerY - rowHeight / 2,
                                 width: wingWidth, height: rowHeight))
        }
        return result
    }
}

/// Uses the layout editor's fixed dark environment for material and semantic colors.
private struct DailyLayoutEditorSurface: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: BTRadius.md)
        content.background {
            if reduceTransparency { shape.fill(Color.btBGSecondary) }
            else { shape.fill(.regularMaterial) }
        }.overlay(shape.strokeBorder(Color.btSeparator, lineWidth: 0.5))
    }
}

private struct DailyLayoutMenuButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .padding(.horizontal, 12)
            .contentShape(Rectangle())
            .background(configuration.isPressed ? Color.btPrimaryMuted : .clear)
            .opacity(enabled ? 1 : 0.4)
    }
}

private struct DailyLayoutMenuAnchorsKey: PreferenceKey {
    static var defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

/// Resolve row anchors at placement time, including the dropdown transform and scroll offset.
private struct DailyLayoutActionAnchorsKey: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

/// Measure the actual trigger in the same coordinate space as both menu levels.
private struct DailyLayoutMenuAnchor: ViewModifier {
    let id: String
    func body(content: Content) -> some View {
        content.background {
            GeometryReader { proxy in
                Color.clear.preference(key: DailyLayoutMenuAnchorsKey.self,
                    value: [id: proxy.frame(in: .named("dailyLayoutTools"))])
            }
        }
    }
}

private struct DailyLayoutDropdown<Content: View>: View {
    @Environment(\.cueLanguage) private var language
    // A floating anchor can land between pixels. Keep a point of rounding headroom.
    private let headerButtonSize: CGFloat = 45
    private let bottomInset: CGFloat = 8
    let title: String
    let capacity: CGFloat
    let back: (() -> Void)?
    let close: () -> Void
    @ViewBuilder var content: () -> Content
    @State private var contentHeight: CGFloat = 1
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                if let back {
                    Button(action: back) {
                        Image(systemName: "chevron.left")
                            .frame(width: headerButtonSize, height: headerButtonSize)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(language.text(.layoutBackToList)).accessibilityIdentifier("freeLayout.backToLibrary")
                }
                Text(title).font(.btSubheadlineSemibold).lineLimit(1).padding(.leading, back == nil ? 12 : 0)
                Spacer(minLength: 0)
                Button(action: close) {
                    Image(systemName: "xmark")
                        .frame(width: headerButtonSize, height: headerButtonSize)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(language.text(.layoutCloseMenu)).accessibilityIdentifier("freeLayout.closeTemplates")
            }.buttonStyle(.plain)
            .overlay(alignment: .bottom) { Divider().padding(.horizontal, 12).allowsHitTesting(false) }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) { content() }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: min(contentHeight, max(44, capacity - headerButtonSize - bottomInset)))
            .buttonStyle(DailyLayoutMenuButtonStyle())
        }
        .padding(.bottom, bottomInset)
        .font(.btSubheadline).foregroundStyle(Color.btText).tint(.btPrimary)
        .modifier(DailyLayoutEditorSurface())
        .contentShape(Rectangle()).onTapGesture {}
        .accessibilityElement(children: .contain).accessibilityIdentifier("freeLayout.dropdown")
        .accessibilityAddTraits(.isModal).accessibilityAction(.escape, close)
    }
}
