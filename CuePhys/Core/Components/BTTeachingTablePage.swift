import SwiftUI

private struct BTScoreDetailsPresenterKey: EnvironmentKey {
    static let defaultValue: (String) -> Void = { _ in }
}

extension EnvironmentValues {
    var presentScoreDetails: (String) -> Void {
        get { self[BTScoreDetailsPresenterKey.self] }
        set { self[BTScoreDetailsPresenterKey.self] = newValue }
    }
}

/// The page owns the frozen explanation so transient result notices can expire safely.
struct BTScoreDetailsButton<Label: View>: View {
    @Environment(\.cueLanguage) private var language
    let detail: String
    let identifier: String
    var minimumHeight: CGFloat = 44
    @ViewBuilder var label: () -> Label
    @Environment(\.presentScoreDetails) private var present

    var body: some View {
        Button { present(detail) } label: {
            label().frame(minWidth: 44, minHeight: minimumHeight).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(language.text(.tableScoreAction))
        .accessibilityIdentifier(identifier)
    }
}

extension CueLanguage {
    /// These headings are app-owned noun phrases. Keep the panel title as written.
    func closePanelLabel(_ heading: String) -> String {
        let noun = self == .english ? heading.prefix(1).lowercased() + heading.dropFirst() : heading
        return text(.tableClosePanel).replacingOccurrences(of: "{heading}", with: noun)
    }
}

/// Page-local points, x right / y down. The anchor is the shared unzoomed
/// playfield rect; 3D keeps the same stable HUD reference as the other controls.
struct BTScoreDetailsOverlay: View {
    @Environment(\.cueLanguage) private var language
    let detail: String
    let tableRect: CGRect
    let size: CGSize
    let dismiss: () -> Void
    var heading: String?
    private var panelHeading: String { heading ?? language.text(.tableScoreTitle) }
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AccessibilityFocusState private var titleFocused: Bool
    @State private var contentHeight: CGFloat = 100

    var body: some View {
        let top = max(8, min(tableRect.minY, size.height - 100))
        let width = min(dynamicTypeSize.isAccessibilitySize ? 300 : 220, max(1, size.width - 32))
        let lines = detail.components(separatedBy: "\n").filter { !$0.isEmpty }
        ZStack(alignment: .topLeading) {
            Button(action: close) {
                Color.black.opacity(0.2).frame(width: size.width, height: size.height)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(language.closePanelLabel(panelHeading))
            .accessibilityIdentifier("scoreDetails.dismissOutside")
            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack(spacing: Spacing.xs) {
                    Image(systemName: "info.circle").font(.btFootnote).accessibilityHidden(true)
                    Text(panelHeading).font(.btSubheadlineSemibold)
                        .accessibilityAddTraits(.isHeader).accessibilityFocused($titleFocused)
                }
                .frame(maxWidth: .infinity, alignment: .center)
                ScrollView {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                            let parts = line.components(separatedBy: "　")
                            if parts.count == 2 {
                                // Score snapshots use a fixed field and an ideographic-space delimiter.
                                let isScore = parts[0] == CueLanguage.simplified.text(.tableScore)
                                if isScore {
                                    Divider().accessibilityHidden(true)
                                }
                                HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                                    Text(isScore ? language.text(.tableScore) : parts[0])
                                    Spacer(minLength: Spacing.sm)
                                    Text(parts[1]).monospacedDigit()
                                }
                                .accessibilityElement(children: .combine)
                            } else {
                                Text(line).font(.btFootnote)
                            }
                        }
                    }.font(.btFootnote14).frame(maxWidth: .infinity, alignment: .leading)
                        .background(GeometryReader { geometry in
                            Color.clear.onChange(of: geometry.size.height, initial: true) { _, height in
                                contentHeight = height
                            }
                        })
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: min(contentHeight, max(32, size.height - top - 8 - 32 - 21 - 8)))
            }
            .padding(Spacing.md)
            .frame(width: width)
            .background {
                RoundedRectangle(cornerRadius: BTRadius.md).fill(.regularMaterial)
                    .contentShape(Rectangle()).onTapGesture { }
            }
            .overlay(RoundedRectangle(cornerRadius: BTRadius.md).strokeBorder(.white.opacity(0.3)).allowsHitTesting(false))
            .foregroundStyle(.primary)
            .environment(\.colorScheme, .light)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
            .accessibilityIdentifier("scoreDetails.panel")
            .accessibilityAction(.escape, close)
            .offset(x: min(max(16, tableRect.midX - width / 2), size.width - width - 16), y: top)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .onAppear { titleFocused = true }
        .onDisappear { titleFocused = false }
    }

    private func close() {
        // Release the focused modal before removing its accessibility subtree.
        titleFocused = false
        dismiss()
    }
}

enum BTTeachingBallRole: String {
    case current, next, completed, upcoming
    var tint: Color {
        switch self {
        case .current: Color(PocketLeatherAppearance.targetTint)
        case .next: Color(PocketLeatherAppearance.continuationTargetTint)
        case .upcoming: BallRoleStyle.upcoming.color
        case .completed: .clear
        }
    }
    var label: String { label(in: .simplified) }
    func label(in language: CueLanguage) -> String {
        switch self {
        case .current: language.text(.tableBallCurrent)
        case .next: language.text(.tableBallNext)
        case .completed: language.text(.tableDone)
        case .upcoming: language.text(.tableBallLater)
        }
    }
}
import SceneKit

struct BTTableMenuSection {
    var id: String
    var title: String
    var disabled = false
    var items: [DailyHUDMenuItem]
}

private extension TeachingPrimaryAction {
    var compactSymbol: String {
        switch self {
        case .breakShot, .shoot: "play.fill"
        case .calculating, .shooting: "hourglass"
        case .retrySave, .retryCalculation, .retry: "arrow.clockwise"
        case .skip: "forward.end.fill"
        case .viewSummary: "list.clipboard"
        case .newRoute: "arrow.triangle.branch"
        case .stop: "stop.fill"
        case .submit: "checkmark"
        case .nextQuestion, .nextShot: "arrow.right"
        case .returnCueBall: "plus.circle"
        case .rails: "number"
        }
    }

    var layoutName: CueLanguage.Key {
        switch self {
        case .breakShot: .layoutBreak
        case .calculating: .layoutCalculating
        case .shoot: .layoutShoot
        case .shooting: .layoutShooting
        case .retrySave: .layoutRetrySave
        case .retryCalculation: .layoutRetryCalculation
        case .skip: .layoutSkip
        case .viewSummary: .layoutViewSummary
        case .newRoute: .layoutNewRoute
        case .stop: .layoutStop
        case .submit: .layoutSubmit
        case .nextQuestion: .layoutNextQuestion
        case .retry: .layoutRetry
        case .nextShot: .layoutNextShot
        case .returnCueBall: .layoutReturnCueBall
        case .rails: .layoutRails
        }
    }
}

/// Business actions supplied by solver/planning pages; the table layout and camera remain shared.
struct BTTablePlanningControls {
    var spinX: Binding<Double>
    var spinY: Binding<Double>
    var transparency: Binding<Double>
    var hides3DAssists: Binding<Bool>? = nil
    var velocityRange: ClosedRange<Double> = ShotTuning.velocityRange
    var instrumentsEnabled: Bool
    var showsReadOnlyDemonstration = false
    var showsSpinSlot: Bool = true
    /// Assessment pages expose a fixed contact point and no answer assists.
    var assessmentMode = false
    /// Explicit opt-in for a page supplying only its current aim, never answer layers.
    var allowsAssessmentAimCloseup = false
    /// Trajectory practice hides answer assists while retaining the normal editable tip disc.
    var allowsAssessmentSpinEditing = false
    var allowsVerticalSpinEditing = true
    var allowsSideSpinEditing = true
    /// An automatic aim is unresolved until submission, so its provisional cue pose
    /// cannot define the valid input domain. The host must validate the solved pose.
    var defersStrikeAccessUntilSubmission = false
    var locksSceneInteraction = false
    var isAnimating: Bool
    /// Spatial free practice permits camera observation while its balls move.
    var allowsObservationWhileAnimating = false
    var allowsClothObservation = true
    var paletteEnabled: Bool
    var showsPlacementHint = true
    var allowsPocketSelection: Bool = true
    var primaryKind: TeachingPrimaryAction
    var primaryEnabled: Bool
    var onPrimary: () -> Void
    var primaryControlID: String = "shot.strike"
    var onPaletteTap: (String) -> Void
    var menuItems: [DailyHUDMenuItem]
    var refreshTrajectory: () -> Void
    var applyPreferences: (TablePreferenceSnapshot) -> Void = { _ in }
    var onSetup: () -> Void = {}
    var boardMemoryImported = false
    var onDisappear: () -> Void = {}
    var onLayoutEditingChanged: (Bool) -> Void = { _ in }
    /// Page-owned gestures/confirmation phases outside the scene's drag lifecycle.
    var layoutEditingBlocked = false
    var onAimNudged: ((Float) -> Void)? = nil
    var onAimDragActiveChanged: ((Bool) -> Void)? = nil
    var resolveP01AimPan: (() -> ((Float) -> Void)?)? = nil
    var onObservation: ((String) -> Void)? = nil
    var showsAimCloseupSetting = true
    var showsTrajectorySetting = true
    var showsSeparationSetting = true
    var closeupSnapshot: AimCloseupSnapshot? = nil
    var closeupUnavailableReason: String? = nil
    /// One physical contact point must reach the host as one complete intent.
    var onSpinChange: ((Double, Double) -> Void)? = nil
    var constraintInput: TableConstraintInput?
    var overlay: (TableProjector, CGRect) -> AnyView = { _, _ in AnyView(EmptyView()) }
    var paletteKeys: [String]? = nil
    /// Nil keeps the full-inventory header contract. Fixed questions supply their maximum even while loading.
    var maximumPaletteCount: Int? = nil
    var paletteRoles: [String: BTTeachingBallRole] = [:]
    var showsPaletteRoleNumbers = false
    var paletteRoleDescription: ((String) -> String?)? = nil
    var onPaletteClearRole: ((String) -> Void)? = nil
    var headerTrailing: ((CGFloat) -> AnyView)? = nil
    var breakGameSelection: Binding<Int>? = nil
    var breakGameDisabled = false
    var secondaryMenu: BTTableMenuSection? = nil
}

/// Display-only controls for the two trajectory atlases.
struct BTAtlasCushionControls {
    let selection: AtlasCushionSelection
    let isComputing: Bool
    let onSelect: (Int) -> Void
}

private struct BTAtlasCushionMenu: View {
    @Environment(\.cueLanguage) private var language
    let controls: BTAtlasCushionControls
    let identifier: String
    let dismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(1...4, id: \.self) { count in
                let enabled = !controls.isComputing && count <= controls.selection.maximum
                let selected = count == controls.selection.selected && count <= controls.selection.maximum
                Button { controls.onSelect(count); dismiss() } label: {
                    HStack(spacing: Spacing.sm) {
                        BTSelectionIndicator(isSelected: selected)
                        Text(language.railCountLabel(count)).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .font(.btBody).padding(.horizontal, Spacing.md)
                    .frame(height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain).disabled(!enabled).opacity(enabled ? 1 : 0.3)
                .accessibilityIdentifier(identifier + ".cushions.\(count)")
                .accessibilityValue(selected ? language.text(.selected) : language.text(.notSelected))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.vertical, 4).frame(width: 112)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(.white.opacity(0.3)).allowsHitTesting(false))
        .foregroundStyle(.primary).environment(\.colorScheme, .light)
        .accessibilityElement(children: .contain).accessibilityAddTraits(.isModal)
        .accessibilityIdentifier(identifier + ".cushions.menu")
        .accessibilityAction(.escape, dismiss)
    }
}

/// Optional page-owned editing policy. The shared shell only presents controls and rendering.
struct BTTeachingGridControls {
    let configuration: AngleGridConfiguration
    let isBusy: Bool
    var settingsBusy = false
    let change: (AngleGridConfiguration) -> Void
    let boardReady: () -> Void
    let paletteCandidate: (SCNVector3?) -> Void
}

/// Common daily-template shell for editable teaching tables. Hosts own business behavior.
struct BTTeachingTablePage<Host: TeachingTableHost, Title: View, Left: View, Status: View>: View {
    @Environment(\.cueLanguage) private var layoutLanguage
    @ObservedObject var vm: Host
    @ObservedObject private var memoryOwner = CurrentOwnerContext.shared
    private var memoryHost: (any BoardMemoryHosting)? { vm as? any BoardMemoryHosting }
    let titleLabel: String
    let identifier: String
    let preferencePage: TablePreferencePage
    /// Hosts with fixed question layouts can describe the small-window state without suggesting ball editing.
    var insufficientSpaceMessage: String?
    /// Entry identity can fix the presentation independently of general preferences.
    var fixedView3D: Bool? = nil
    /// Opt-in training host owns durable view state; changing it never rebuilds a question.
    var onTrainingViewChange: ((Bool) -> Bool)? = nil
    var velocity: Binding<Double>? = nil
    /// Optional vertical-only spin control for the side-spin atlas.
    var spinHeight: Binding<Double>? = nil
    var showsDisabledSpinEntry: Bool = false
    var planning: BTTablePlanningControls? = nil
    var atlasCushions: BTAtlasCushionControls? = nil
    var leftControlGroup: ControlLayoutGroup = .planning
    var layoutEditingBlocked = false
    /// Page-owned display options; empty for all existing consumers.
    var displayMenuItems: [DailyHUDMenuItem] = []
    var gridControls: BTTeachingGridControls? = nil
    /// Page-owned mode rows immediately after the view selector.
    var viewModeMenuItems: [DailyHUDMenuItem] = []
    /// Optional fixed-question explanation, positioned by the actual shared table layout.
    var supplementalDetail: Binding<String?>? = nil
    var supplementalDetailTitle: String?
    /// Opt-in migration: notices and persistent teaching readouts retain distinct lifetimes.
    var information: [BTTeachingInformation]? = nil
    var avoidsNoticeBallOverlap = false
    /// Only for a 2D renderer whose local bounds are the teaching stage.
    var projectsNoticeInStage = false
    /// A short readout can move sideways if the next free row is outside the upper strip.
    var permitsHorizontalNoticeClearance = false
    /// Supplied only for a completed perspective shot, never while aiming or replaying.
    var settledPerspectiveNoticeKeys: [String] = []
    var usesStandardTitle = false
    var fitsLongTitle = false
    var showsPalette = true
    var objectObservationOnly = false
    var onPaletteTap: ((String) -> Void)? = nil
    var onPocketOrientationChange: (PocketDisplay.Orientation) -> Void = { _ in }
    /// Paired instrument hosts receive the same dimensions and top anchor as the power column.
    var pairedLeftContent: ((BTTeachingInstrumentLayout) -> AnyView)? = nil
    @Environment(\.scenePhase) private var scenePhase
    @GestureState private var spinTouchActive = false
    @GestureState private var paletteTouchActive = false
    @State private var aimTouchActive = false
    @State private var powerTouchActive = false
    @State private var protectedCloseupFrames: [CGRect] = []
    @State private var showSpinPad = false
    @State private var showAtlasCushions = false
    @ObservedObject private var freeControlLayouts = FreeControlLayoutStore.shared
    private var preservesPersonalControlLayout: Bool {
        preferencePage.usesFreeControlLayout && (editingControlLayout ||
            !freeControlLayouts.values(page: preferencePage, mode: is3D ? .threeD : .twoD).isEmpty)
    }
    @State private var editingControlLayout = false
    @State private var scenePausedBeforeLayout = false
    @State private var layoutAimDragging = false
    @AccessibilityFocusState private var moreFocused: Bool
    private var controlLayoutBusy: Bool {
        gridControls?.isBusy == true || layoutEditingBlocked || planning?.isAnimating == true || planning?.layoutEditingBlocked == true
        || vm.temporaryTopDownActive || vm.cameraTransitionBusy || vm.isDragging
        || aimTouchActive || powerTouchActive || spinTouchActive || layoutAimDragging || draggingKey != nil
    }
    private var effectivePrimaryKind: TeachingPrimaryAction {
        guard let planning else { return atlasCushions == nil ? .shoot : .rails }
        return planning.primaryKind.displayed(whileAiming: layoutAimDragging || aimTouchActive)
    }
    private var effectivePrimaryTitle: String { layoutLanguage.text(effectivePrimaryKind.layoutName) }
    @Environment(\.displayScale) private var displayScale
    @ViewBuilder var title: () -> Title
    @ViewBuilder var leftContent: (CGSize) -> Left
    @ViewBuilder var status: () -> Status
    var onPalettePlace: ((String, SCNVector3) -> Void)? = nil
    private var allowsPaletteDrag: Bool { onPalettePlace != nil }
    private var paletteTokensEnabled: Bool {
        planning?.paletteEnabled != false && gridControls?.isBusy != true
    }
    @State private var showsPlacementHint = false
    private var canPresentPlacementHint: Bool {
        guard showsPalette, allowsPaletteDrag, paletteTokensEnabled,
              !editingControlLayout, !vm.temporaryTopDownActive, !vm.cameraTransitionBusy,
              planning?.showsPlacementHint != false, planning?.isAnimating != true else { return false }
        return !showSpinPad
    }
    @State private var projector = TableProjector()
    @State private var sceneFrame = CGRect.zero
    @State private var paletteFrame = CGRect.zero
    @State private var draggingKey: String?
    @State private var dragLocation = CGPoint.zero
    @State private var dragOverTable = false
    var onFirstDrag: () -> Void = {}
    @State private var pocketPreviewHeld = false
    @State private var cameraStackHeight: CGFloat = 188
    private var is3D: Bool { vm.cameraMode == .perspective3D }
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var preferences = UserPreferences.shared
    @ObservedObject private var tablePreferences = TablePreferencesStore.shared
    private var pagePreferences: TablePreferenceSnapshot { tablePreferences.snapshot(for: preferencePage) }
    private func setPagePreference(_ field: TablePreferenceField, _ value: Double) {
        tablePreferences.apply(field, value: value, to: preferencePage)
        applyPagePreferences()
    }
    private func applyPagePreferences() {
        guard hasAppeared, gridControls?.isBusy != true, !editingControlLayout, planning?.isAnimating != true, !vm.temporaryTopDownActive, !vm.isDragging else { return }
        let next = pagePreferences
        let previous = vm.scene.tablePreferences
        if let previous, let onTrainingViewChange,
           previous.enabled(.view3D) != next.enabled(.view3D), is3D != next.enabled(.view3D) {
            guard !controlLayoutBusy, onTrainingViewChange(next.enabled(.view3D)) else { return }
        }
        vm.scene.tablePreferencePage = preferencePage
        vm.scene.tablePreferences = next
        if let style = next.ghostBallStyle { vm.applyGhostBallStyle(style) }
        if onTrainingViewChange == nil, previous?.enabled(.view3D) != next.enabled(.view3D) {
            vm.setCameraMode((fixedView3D ?? next.enabled(.view3D)) ? .perspective3D : (portrait ? .topDown2DRotated : .topDown2D))
        }
        if let gridControls { vm.scene.setTableGridDensity(gridControls.configuration.density) }
        vm.scene.setTableGridVisible(next.enabled(.grid))
        planning?.applyPreferences(next)
        if previous?.trajectoryDetail != next.trajectoryDetail || previous?.enabled(.separation) != next.enabled(.separation) {
            planning?.refreshTrajectory()
        }
    }
    @State private var hasAppeared = false
    @StateObject private var fps = TableFPSReadoutState()
    @State private var portrait = false
    @State private var windowControls = UIEdgeInsets.zero
    @State private var windowSafeArea = UIEdgeInsets.zero
    @State private var systemStatusVisible = false
    @State private var menu: MenuPage?
    @State private var titleSize = CGSize(width: 60, height: 34)
    private enum MenuPage { case settings, transparency, trajectory, ghostBall, breakGame, secondary }
    private var usesPhone2DEntry: Bool { ScreenAnchoredCarpet.applies && !is3D }
    @State private var entryRendered = false
    @State private var cameraReadableFrame: CGRect?
    @State private var selectedScoreDetail: String?
    private var paletteKeys: [String] { planning?.paletteKeys ?? PositionPlayBall.allKeys.filter { !PositionPlayBall.isCue($0) } }
    private var groupsEightBallPalette: Bool { planning?.paletteKeys == nil }

    var body: some View {
        GeometryReader { geo in
            let extraTop = UIDevice.current.userInterfaceIdiom == .pad ? max(0, windowSafeArea.top - geo.safeAreaInsets.top) : 0
            let extraBottom = UIDevice.current.userInterfaceIdiom == .pad ? max(0, windowSafeArea.bottom - geo.safeAreaInsets.bottom) : 0
            let size = CGSize(width: geo.size.width + geo.safeAreaInsets.leading + geo.safeAreaInsets.trailing,
                              height: max(0, geo.size.height - extraTop - extraBottom))
            ZStack(alignment: .topLeading) {
            template(size: size, safe: max(geo.safeAreaInsets.leading, geo.safeAreaInsets.trailing))
                .frame(width: geo.size.width + geo.safeAreaInsets.trailing, alignment: .leading)
                // iPad window chrome can stop propagating SwiftUI's safe inset
                // after maximize. Keep HUD avoidance semantic so the shared 3D
                // background's ignoresSafeArea still fills the physical window.
                .safeAreaPadding(.top, extraTop).safeAreaPadding(.bottom, extraBottom)
                .offset(x: -geo.safeAreaInsets.leading)
                .ignoresSafeArea(.container, edges: .trailing)
                if let draggingKey {
                    BTBallPaletteDragGhost(key: draggingKey, location: dragLocation, overTable: dragOverTable,
                        placement: projector.palettePreview, projector: projector)
                }
            }.frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
        .modifier(BTBallPaletteHint(onTableKeys: vm.onTableKeys, canPresent: canPresentPlacementHint,
                                    isVisible: $showsPlacementHint))
        .coordinateSpace(name: identifier)
        .onPreferenceChange(BTShotPageFramePreference.self) { frames in
            if let frame = frames["scene"] { sceneFrame = frame }
            if let frame = frames["palette"] { paletteFrame = frame }
        }
        .modifier(TableEntryRenderObserver(rendered: $entryRendered, enabled: usesPhone2DEntry))
        .background(Color.black.ignoresSafeArea())
        .background { DailyTableOrientation(landscape: true, allowsTabletRotation: true, tableFrameReady: usesPhone2DEntry ? entryRendered : nil) }
        .trainingBackgroundMusic()
        .pocketPreviewShield(pocketPreviewHeld)
        .btDarkToolChrome(titleLabel)
        .toolbar(.hidden, for: .navigationBar)
        .statusBarHidden(UIDevice.current.userInterfaceIdiom != .pad)
        .preference(key: TrainingActivityPausedKey.self, value: editingControlLayout)
        .onChange(of: editingControlLayout) { _, editing in
            planning?.onLayoutEditingChanged(editing)
            if editing {
                scenePausedBeforeLayout = vm.scene.isPaused
                vm.scene.isPaused = true
            } else {
                vm.scene.isPaused = scenePausedBeforeLayout
                moreFocused = true
                if scenePhase == .active { applyPagePreferences() }
            }
        }
        .onAppear {
            if !editingControlLayout { vm.resumeTeachingActivity() }
            guard !hasAppeared else { applyPagePreferences(); return }
            hasAppeared = true
            vm.scene.tablePreferencePage = preferencePage
            vm.scene.tablePreferences = pagePreferences
            vm.setupScene()
            planning?.onSetup()
            memoryHost?.beginBoardMemory(imported: planning?.boardMemoryImported == true)
            gridControls?.boardReady()
            if onTrainingViewChange != nil { vm.setCameraMode(vm.cameraMode) }
            else { vm.setCameraMode((fixedView3D ?? pagePreferences.enabled(.view3D)) ? .perspective3D : (portrait ? .topDown2DRotated : .topDown2D)) }
            applyPagePreferences()
            updateProjection()
        }
        .modifier(OptionalBoardMemoryNotice(memory: memoryHost?.boardMemory,onReset: {
            guard let memoryHost else { return }
            memoryHost.boardMemory.reset { memoryHost.resetRememberedBoard() }
        }))
        .onChange(of: memoryOwner.ownerKey) { _, _ in
            guard hasAppeared, let memoryHost else { return }
            memoryHost.boardMemory.end()
            suspendActivity()
            vm.resumeTeachingActivity()
            memoryHost.resetRememberedBoard()
            memoryHost.beginBoardMemory()
            gridControls?.boardReady()
        }
        .onChange(of: scenePhase) { _, phase in
            // The idle editor owns a paused scene. Do not call planning.onDisappear:
            // that callback cancels solver/playback work and belongs to a real exit.
            if !editingControlLayout {
                if phase == .active { vm.resumeTeachingActivity(); applyPagePreferences() }
                else { suspendActivity() }
            }
        }
        .onChange(of: paletteTouchActive) { _, active in
            if !active, gridControls != nil {
                draggingKey = nil; dragOverTable = false; projector.palettePreview = nil
                gridControls?.paletteCandidate(nil)
            }
        }
        .onChange(of: tablePreferences.revision) { _, _ in applyPagePreferences() }
        // Training callbacks restore the semantic 2D mode without a window orientation.
        // Resolve that mode again after publication, including a 3D -> 2D return.
        .onChange(of: vm.cameraMode) { _, _ in updateProjection() }
        .onChange(of: controlLayoutBusy) { _, busy in if !busy { applyPagePreferences() } }
        .onChange(of: planning?.isAnimating) { _, busy in if busy != true { applyPagePreferences() } }
        .onChange(of: vm.temporaryTopDownActive) { _, active in if !active { applyPagePreferences() } }
        .onChange(of: vm.isDragging) { _, active in if !active { applyPagePreferences() } }
        .onDisappear {
            if editingControlLayout { vm.scene.isPaused = scenePausedBeforeLayout }
            suspendActivity()
        }
        .onPreferenceChange(BTCloseupProtectedFramesKey.self) { protectedCloseupFrames = $0 }
    }

    private func suspendActivity() {
        showAtlasCushions = false
        aimTouchActive = false
        powerTouchActive = false
        layoutAimDragging = false
        draggingKey = nil
        projector.palettePreview = nil
        gridControls?.paletteCandidate(nil)
        if vm.teachingCameraDecision != nil { vm.cancelTemporaryTopDown() }
        else { vm.endTemporaryTopDown() }
        vm.cameraTransitionBusy = false
        planning?.onDisappear()
        vm.suspendTeachingActivity()
        memoryHost?.boardMemory.save()
    }

    /// Project settled balls into the same stage coordinates as the notice.
    /// Moving cameras, aiming gestures and replay keep the original HUD anchor.
    private func noticeBallFrames(_ items: [BTTeachingInformation], stageSize: CGSize, rotated: Bool) -> [CGRect] {
        guard is3D ? !settledPerspectiveNoticeKeys.isEmpty : avoidsNoticeBallOverlap,
              !items.isEmpty, !showSpinPad,
              !vm.temporaryTopDownActive, !vm.cameraTransitionBusy, !vm.isDragging,
              !editingControlLayout, !layoutAimDragging, !aimTouchActive,
              planning?.isAnimating != true, !vm.isTeachingShotRolling else { return [] }
        // The renderer can still have portrait bounds during the landscape layout pass.
        // For a fitted top-down stage derive the same orthographic fit from the NEW size.
        if projectsNoticeInStage && !is3D, let rig = vm.scene.cameraRig,
           let fit = CameraRig.landscapeOrthographicScale(viewSize: stageSize,
               halfLength: rotated ? rig.tableOuterHalfWidth : rig.tableOuterHalfLength,
               halfWidth: rotated ? rig.tableOuterHalfLength : rig.tableOuterHalfWidth) {
            let scale = fit / rig.topDownZoom
            return vm.scene.allBallNodes.values.compactMap { node in
                guard !node.isHidden else { return nil }
                let world = vm.scene.visualCenter(of: node)
                return BTTeachingNoticePlacement.ball(in: stageSize, rotated: rotated,
                    worldXZ: CGPoint(x: CGFloat(world.x), y: CGFloat(world.z)),
                    pan: rig.topDownPanOffset, orthographicScale: scale)
            }
        }
        guard let stage = cameraReadableFrame, !stage.isEmpty,
              let diameter = projector.ballDiameter, let project = projector.projectInWindow else { return [] }
        let origin = stage.origin
        let keys = is3D ? settledPerspectiveNoticeKeys : vm.onTableKeys
        return keys.compactMap { key in
            guard let node = vm.scene.allBallNodes[key], !node.isHidden else { return nil }
            let world = vm.scene.visualCenter(of: node)
            guard let center = project(world), let size = diameter(world), size > 0, size.isFinite,
                  center.x.isFinite, center.y.isFinite else { return nil }
            return CGRect(x: center.x - origin.x - size / 2, y: center.y - origin.y - size / 2,
                          width: size, height: size)
        }
    }

    private func template(size: CGSize, safe: CGFloat) -> some View {
        let side = max(4, safe)
        let titleWidth: CGFloat = usesStandardTitle ? standardTitleWidth : max(60, titleSize.width)
        let reservation = DailyLayoutMetrics.FoundationReservation(width: size.width - 2 * side,
            targetCount: max(paletteKeys.count, planning?.maximumPaletteCount ?? paletteKeys.count), chineseEightBall: groupsEightBallPalette,
            titleWidth: 32 + titleWidth, actionWidth: 138,
            prefersSeparateRow: size.height > size.width || size.height >= 600,
            separateWidth: size.width > size.height && size.height < 600 ? size.width - 2 * (side + 60 + 8) : nil)
        let f = DailyLayoutMetrics.Foundation(size: size, leadingSafeArea: safe, trailingSafeArea: safe,
            halfLength: vm.scene.cameraRig?.tableOuterHalfLength ?? CameraRig.defaultTableOuterHalfLength,
            halfWidth: vm.scene.cameraRig?.tableOuterHalfWidth ?? CameraRig.defaultTableOuterHalfWidth,
            instrumentHeight: DailyLayoutMetrics.Controls.initialInstrumentHeight, palette: showsPalette ? reservation : nil)
        let plan = DailyLayoutMetrics.Palette(size: size, sideInset: side, table: f.table,
            targetCount: paletteKeys.count, chineseEightBall: groupsEightBallPalette, obstacles: [
                CGRect(x: side + windowControls.left, y: 0, width: 44, height: 44),
                CGRect(x: side + windowControls.left + 32, y: (44 - titleSize.height) / 2, width: titleWidth, height: titleSize.height),
                CGRect(x: size.width - side - windowControls.right - 44, y: 0, width: 44, height: 44), f.left, f.right],
            capacityCount: planning?.maximumPaletteCount,
            padPerspective: showsPalette && UIDevice.current.userInterfaceIdiom == .pad && is3D && !vm.temporaryTopDownActive)
        let resolvedTitleWidth = BTTablePageTitleLayout.capacityWidth(titleLabel,
            maximumBallCount: planning?.maximumPaletteCount, legacyWidth: titleWidth,
            availableWidth: DailyLayoutMetrics.titleAvailableWidth(size: size, side: side,
                windowInsets: windowControls, table: f.table, palette: plan),
            compact: plan.diameter < DailyLayoutMetrics.regularBallDiameter)
        let pointsPerMetre = f.table.height / CGFloat(2 * (f.rotated
            ? (vm.scene.cameraRig?.tableOuterHalfLength ?? CameraRig.defaultTableOuterHalfLength)
            : (vm.scene.cameraRig?.tableOuterHalfWidth ?? CameraRig.defaultTableOuterHalfWidth)))
        let instruments = BTTeachingInstrumentLayout(foundation: f)
        let layout = BTTeachingPageLayout(stageSize: f.stage.size, rotated: f.rotated,
            pointsPerMetre: pointsPerMetre, instruments: instruments, spinPadPresented: showSpinPad,
            displayScale: displayScale, spinPadMaximumExtent: UIDevice.current.userInterfaceIdiom == .pad ? 310 : .greatestFiniteMagnitude)
        let compactTitle = plan.diameter < DailyLayoutMetrics.regularBallDiameter
        let primaryEnabled = BTTeachingInstrumentLayout.effectiveEnabled(
            planning?.primaryEnabled == true && !layoutAimDragging && !aimTouchActive,
            temporaryTopDownActive: vm.temporaryTopDownActive)
        return ZStack(alignment: .topLeading) {
            if let planning {
                planning.overlay(projector, sceneFrame)
                    .frame(width: f.stage.width, height: f.stage.height)
                    .position(x: f.stage.midX, y: f.stage.midY)
            }
            DailyTemplateHeader(size: size, safe: safe, foundation: f, plan: plan,
                targets: paletteKeys, chineseEightBall: groupsEightBallPalette, titleWidth: resolvedTitleWidth, titleHeight: usesStandardTitle ? 34 : titleSize.height,
                windowControlInsets: windowControls, fps: fps, showsDeviceStatus: !systemStatusVisible,
                keepsPaletteVisible: preservesPersonalControlLayout, showsPalette: showsPalette,
                trailingContent: planning?.headerTrailing?(plan.diameter),
                title: { navigationTitle(compact: compactTitle, width: resolvedTitleWidth) }, actions: {
                    Button { showSpinPad = false; showAtlasCushions = false; menu = .settings } label: {
                        Image(systemName: BTIcon.menuCircle).font(.system(size: 22, weight: .medium))
                            .frame(width: 44, height: 44)
                            .background { BTHUDControlBackground(shape: Circle()) }
                    }.overlay(Circle().strokeBorder(HUDStyle.hairline, lineWidth: HUDStyle.hairlineWidth).allowsHitTesting(false))
                    .accessibilityLabel(layoutLanguage.text(.layoutMore)).accessibilityIdentifier("\(identifier).more")
                    .accessibilityFocused($moreFocused)
                }, ball: { key, diameter, height in ballToken(key, diameter: diameter, slotHeight: height) },
                paletteMarker: { frameReader("palette") })
                .background(DailyWindowControlInsets { controls, window, visible in
                    windowControls = controls; windowSafeArea = window; systemStatusVisible = visible
                }.allowsHitTesting(false))
            if let pairedLeftContent {
                pairedLeftContent(instruments)
                    .environment(\.teachingInstrumentActivity, { aimTouchActive = $0 })
                    .controlLayoutGroup(.direction)
                    .frame(width: f.left.width, height: f.left.height, alignment: .top)
                    .position(x: f.left.midX, y: f.left.midY)
            } else {
                leftContent(CGSize(width: f.left.width, height: min(420, size.height - max(44, f.stage.minY))))
                    .frame(width: f.left.width)
                    .controlLayoutGroup(leftControlGroup)
                    .position(x: f.left.midX, y: f.table.midY)
            }
            if let velocity {
                VStack(spacing: 4) {
                    powerColumn(velocity: velocity, foundation: f)
                        .controlLayoutGroup(.instrument)
                    if let planning {
                        Button { showSpinPad = false; planning.onPrimary() } label: {
                            ViewThatFits(in: .horizontal) {
                                Text(effectivePrimaryTitle).fixedSize()
                                Image(systemName: effectivePrimaryKind.compactSymbol)
                            }
                            .font(.btSubheadlineSemibold)
                            .frame(width: instruments.strikeDiameter, height: instruments.strikeDiameter)
                        }.buttonStyle(DailyStrikeButtonStyle())
                            .disabled(!primaryEnabled)
                            .opacity(primaryEnabled ? 1 : 0.3)
                            .accessibilityLabel(effectivePrimaryTitle)
                            .accessibilityIdentifier(identifier + ".strike")
                            .freeControlItem(planning.primaryControlID, key: effectivePrimaryKind.layoutName)
                            .controlLayoutGroup(.primary)
                    } else if let atlasCushions {
                        Button { showSpinPad = false; menu = nil; showAtlasCushions.toggle() } label: {
                            ViewThatFits(in: .horizontal) {
                                Text(layoutLanguage.railCountLabel(atlasCushions.selection.selected)).fixedSize()
                                Text(String(atlasCushions.selection.selected))
                            }
                            .font(.btSubheadlineSemibold)
                                .frame(width: instruments.strikeDiameter, height: instruments.strikeDiameter)
                        }
                        .buttonStyle(DailyStrikeButtonStyle())
                        .overlay(alignment: .topTrailing) { TeachingMenuIndicator().allowsHitTesting(false) }
                        .accessibilityLabel(layoutLanguage.text(.tableTrajectoryCount))
                        .accessibilityValue(atlasCushions.selection.maximum == 0 ? layoutLanguage.text(.tableNoRails) : layoutLanguage.railCountLabel(atlasCushions.selection.selected))
                        .accessibilityIdentifier(identifier + ".cushions")
                        .freeControlItem("atlas.cushionCount", key: .layoutRails)
                        .controlLayoutGroup(.primary)
                    }
                }
                .frame(width: f.right.width, height: f.right.height, alignment: .top)
                .position(x: f.right.midX, y: f.right.midY)
            } else if is3D {
                cameraButtons.controlLayoutGroup(.camera).position(x: f.right.midX, y: f.table.midY)
            }
            // The camera viewport exists even when there is no information to show.
            // An empty conditional Group emits no geometry preference and would
            // incorrectly hide the 2D scene when the final notice disappears.
            ZStack {
                Color.clear.allowsHitTesting(false)
                if canPresentPlacementHint, vm.onTableKeys == [PositionPlayBall.cueKey] {
                    if showsPlacementHint {
                        BTTeachingInformationLayer(items: [.init(text: layoutLanguage.text(.tablePaletteHint), identifier: "palette.placementHint")])
                    }
                } else if let information {
                    BTTeachingInformationLayer(items: information, ballFrames: noticeBallFrames(
                        information, stageSize: f.stage.size, rotated: f.rotated),
                        permitsHorizontalClearance: permitsHorizontalNoticeClearance)
                } else {
                    status()
                }
            }
                .frame(width: f.stage.width, height: f.stage.height)
                .background(GeometryReader { proxy in
                    Color.clear.preference(key: TeachingCameraFrame.self, value: proxy.frame(in: .global))
                })
                .position(x: f.stage.midX, y: f.stage.midY)
            // A solved contact supplies geometry, not permission to keep the loupe visible.
            // Only the direction ruler's live gesture may reveal it; spin/power and idle must not.
            if (planning?.assessmentMode != true || planning?.allowsAssessmentAimCloseup == true),
               aimTouchActive, !showSpinPad, menu == nil,
               let snapshot = planning?.closeupSnapshot, !vm.temporaryTopDownActive {
                GeometryReader { proxy in
                    let inner = CGSize(
                        width: CGFloat(f.rotated ? AngleSceneCalculator.innerWidth : AngleSceneCalculator.innerLength) * pointsPerMetre,
                        height: CGFloat(f.rotated ? AngleSceneCalculator.innerLength : AngleSceneCalculator.innerWidth) * pointsPerMetre)
                    BTAimCloseupOverlay(snapshot: snapshot, sceneSize: f.stage.size, scene: vm.scene,
                        safeInsets: .init(top: 0, leading: 0, bottom: 28, trailing: 0),
                        blockedSide: nil, protectsDailySight: true, frameInWindow: proxy.frame(in: .global),
                        placementBounds: CGRect(x: (f.stage.width - inner.width) / 2, y: (f.stage.height - inner.height) / 2,
                            width: inner.width, height: inner.height), protectedFramesInWindow: protectedCloseupFrames,
                        includesSceneIdealLine: planning?.assessmentMode != true)
                }.frame(width: f.stage.width, height: f.stage.height).position(x: f.stage.midX, y: f.stage.midY)
            }
            if showSpinPad, spinHeight != nil || planning != nil {
                teachingSpinPad(spinHeight ?? planning!.spinY, foundation: f, pointsPerMetre: pointsPerMetre)
            }
            if !plan.fits && !preservesPersonalControlLayout {
                Text(insufficientSpaceMessage ?? layoutLanguage.text(.tableWindow)).font(.btFootnote).padding()
                    .background(.regularMaterial, in: Capsule())
                    .position(x: size.width / 2, y: size.height / 2)
            }
            if showAtlasCushions, let atlasCushions {
                Button { showAtlasCushions = false } label: { Color.clear.contentShape(Rectangle()) }
                    .buttonStyle(.plain).accessibilityLabel(layoutLanguage.text(.tableCollapseRails))
                    .accessibilityIdentifier(identifier + ".cushions.dismissOutside")
                BTAtlasCushionMenu(controls: atlasCushions, identifier: identifier,
                    dismiss: { showAtlasCushions = false })
                    // Foundation uses page-local points. The menu's right edge
                    // shares the stable table/HUD anchor in both camera modes.
                    .position(x: f.table.maxX - 56, y: max(92, f.table.maxY - 92))
            }
            if menu != nil {
                Button { self.menu = nil } label: { Color.clear.contentShape(Rectangle()) }
                    .buttonStyle(.plain).accessibilityLabel(layoutLanguage.text(.tableCloseMenu))
                    .accessibilityIdentifier("\(identifier).dismissMenu")
                let available = CGSize(width: size.width - 2 * (side + windowControls.right),
                                       height: size.height - DailyLayoutMetrics.Panels.top - 8)
                ZStack(alignment: .topTrailing) {
                    DailyHUDMenuPanel(title: nil, items: settingsItems(for: .settings),
                        availableSize: available, onBack: { menu = .settings }, onClose: { menu = nil },
                        grouping: .tableRoot)
                        .opacity(menu == .settings ? 1 : 0)
                        .allowsHitTesting(menu == .settings)
                        .accessibilityHidden(menu != .settings)
                    if menu == .transparency, let planning {
                        DailySpinTransparencyPanel(transparency: planning.transparency,
                            availableSize: available, onClose: { menu = nil })
                    } else if let page = menu, page != .settings {
                        let title = page == .ghostBall ? layoutLanguage.text(.tableGhost) : (page == .trajectory ? layoutLanguage.text(.tablePaths) : (page == .breakGame ? layoutLanguage.text(.tableBreakGame) : planning?.secondaryMenu?.title))
                        DailyHUDMenuPanel(title: title, items: settingsItems(for: page),
                            availableSize: available, onBack: { menu = .settings }, onClose: { menu = nil },
                            fitsShortOptions: page == .trajectory || page == .ghostBall,
                            explanation: page == .ghostBall ? preferencePage.ghostBallReference : nil)
                    }
                }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(.top, DailyLayoutMetrics.Panels.top).padding(.trailing, side + windowControls.right)
            }
        }
        .frame(width: size.width, height: size.height)
        .controlLayoutHost(page: preferencePage, mode: is3D ? .threeD : .twoD, size: size,
            leading: f.left, trailing: f.right, defaultFits: f.fits && plan.fits,
            obstacles: plan.controlLayoutProtectionFrames(table: f.table),
            busy: controlLayoutBusy, editing: $editingControlLayout, rulerHeight: instruments.rulerLength,
            primaryTitle: effectivePrimaryTitle, editorToolbarTop: plan.bottomY)
        .background {
            GeometryReader { viewport in
                let fullFrame = viewport.frame(in: .global)
                let renderFrame = is3D ? fullFrame : (cameraReadableFrame ?? fullFrame)
                sceneFullscreen.frame(width: renderFrame.width, height: renderFrame.height)
                    .position(x: renderFrame.midX - fullFrame.minX, y: renderFrame.midY - fullFrame.minY)
                    .opacity((preferencePage.usesFreeControlLayout || !editingControlLayout) && (is3D || cameraReadableFrame != nil) ? 1 : 0)
                    .allowsHitTesting(menu == nil && !showAtlasCushions && !editingControlLayout)
                    .accessibilityHidden(editingControlLayout)
            }
            .ignoresSafeArea()
        }
        .background {
            if usesPhone2DEntry { ScreenAnchoredCarpet(style: preferences.roomStyle, pointsPerMetre: pointsPerMetre, scene: vm.scene).ignoresSafeArea() }
            else if !is3D || !vm.scene.usesSceneFloorInTopDown { DailyCarpetBackground(style: preferences.roomStyle, pointsPerMetre: pointsPerMetre).ignoresSafeArea() }
        }
        .environment(\.colorScheme, .dark)
        .environment(\.dailyHUDControls, true)
        .environment(\.teachingTableLayout, layout)
        .environment(\.presentScoreDetails, { selectedScoreDetail = $0 })
        .overlay {
            if let detail = supplementalDetail?.wrappedValue {
                BTScoreDetailsOverlay(detail: detail,
                    tableRect: layout.innerRect.offsetBy(dx: f.stage.minX, dy: f.stage.minY), size: size,
                    dismiss: { supplementalDetail?.wrappedValue = nil }, heading: supplementalDetailTitle ?? layoutLanguage.text(.tableRequirements))
            } else if let detail = selectedScoreDetail {
                BTScoreDetailsOverlay(detail: detail,
                    tableRect: layout.innerRect.offsetBy(dx: f.stage.minX, dy: f.stage.minY), size: size,
                    dismiss: { selectedScoreDetail = nil })
            }
        }
        .onChange(of: size.height > size.width, initial: true) { _, value in
            portrait = value; updateProjection()
            onPocketOrientationChange(.init(portrait: value))
        }
        .onChange(of: size) { _, _ in menu = nil; showSpinPad = false; showAtlasCushions = false }
        .onChange(of: editingControlLayout) { _, active in if active { showAtlasCushions = false } }
        .onChange(of: showSpinPad) { _, active in if active { showAtlasCushions = false } }
        .onChange(of: vm.temporaryTopDownActive) { _, active in if active { showSpinPad = false } }
        .onPreferenceChange(TeachingCameraFrame.self) { cameraReadableFrame = $0 }
        .background(Color.clear.accessibilityElement().accessibilityLabel(titleLabel).accessibilityIdentifier("\(identifier).template"))
    }

    private var standardTitleWidth: CGFloat {
        guard onTrainingViewChange != nil else { return 60 }
        return max(60, min(90, ceil((titleLabel as NSString).size(withAttributes:
            [.font: UIFont.systemFont(ofSize: 15, weight: .semibold)]).width)))
    }
    private func navigationTitle(compact: Bool, width: CGFloat) -> some View {
        HStack(spacing: -12) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left").font(.system(size: 20, weight: .semibold))
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }.accessibilityLabel(layoutLanguage.text(.back)).accessibilityIdentifier("\(identifier).back")
            Group {
                if usesStandardTitle {
                    BTTablePageTitle(titleLabel, width: width, compact: compact, fitsLongText: fitsLongTitle,
                        maximumSingleLineUnits: BTTablePageTitleLayout.singleLineLimit(maximumBallCount: planning?.maximumPaletteCount))
                } else {
                    title()
                }
            }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(titleLabel)
                .accessibilityAddTraits([.isHeader, .isStaticText])
                .background(GeometryReader { g in Color.clear.preference(key: TeachingTitleSize.self, value: g.size) })
        }.fixedSize(horizontal: true, vertical: false)
            .onPreferenceChange(TeachingTitleSize.self) { titleSize = $0 }
    }

    private func updateProjection() {
        vm.scene.pocketDisplayOrientation = .init(portrait: portrait)
        guard !is3D else { return }
        let mode: AngleTrainingScene.CameraMode = portrait ? .topDown2DRotated : .topDown2D
        if vm.cameraMode != mode { vm.cameraMode = mode }
        vm.scene.setCameraMode(mode, animated: false)
    }

    private func toggleCamera() {
        guard !controlLayoutBusy, !editingControlLayout else { return }
        let requested = !is3D
        showSpinPad = false
        if let onTrainingViewChange, !onTrainingViewChange(requested) { return }
        setPagePreference(.view3D, requested ? 1 : 0)
        updateProjection()
    }

    private func settingsItems(for page: MenuPage) -> [DailyHUDMenuItem] {
        if page == .ghostBall, let style = pagePreferences.ghostBallStyle {
            return DailyHUDMenuItem.ghostBallChoices(style: style, disabled: controlLayoutBusy) { next in
                tablePreferences.setGhostBallStyle(next, for: preferencePage)
                vm.scene.tablePreferences?.ghostBallStyle = next
                vm.applyGhostBallStyle(next)
            }.map { item in
                guard let choice = GhostBallStyle.Choice.allCases.first(where: { item.id == "menu.ghostBall." + $0.rawValue }) else { return item }
                return item.tableTitle(layoutLanguage.ghostChoiceTitle(choice))
            }
        }
        if page == .secondary, let section = planning?.secondaryMenu {
            return section.items.map { item in
                var result = item
                if item.selected == nil, item.segments.isEmpty, let action = item.action {
                    result.action = { menu = nil; action() }
                }
                return result
            }
        }
        if page == .breakGame, let selection = planning?.breakGameSelection {
            return BreakFlowRunner.gameSettingItems(selection: selection,
                disabled: planning?.isAnimating == true || planning?.breakGameDisabled == true).map { item in
                    guard let option = BreakFlowRunner.gameOptions.first(where: { item.id == "break.game." + String($0.game.ballCount) }) else { return item }
                    return item.tableTitle(layoutLanguage.breakGameTitle(option.game))
                }
        }
        if page == .trajectory, let planning {
            var items: [DailyHUDMenuItem] = []
            if is3D, let hidden = planning.hides3DAssists {
                items.append(.init(id: identifier + ".trajectory.off", title: layoutLanguage.text(.tableHideLines), selected: hidden.wrappedValue,
                    action: { setPagePreference(.shows3DTrajectory, 0) }))
            }
            items += TrajectoryDetail.allCases.map { detail in
                DailyHUDMenuItem(id: identifier + ".trajectory.\(detail.rawValue)", title: detail.tableLabel(in: layoutLanguage),
                    selected: pagePreferences.trajectoryDetail == detail && !(is3D && planning.hides3DAssists?.wrappedValue == true), action: {
                        setPagePreference(.trajectory, Double(detail.rawValue))
                    })
            }
            return items
        }
        var items: [DailyHUDMenuItem] = [.init(id: "\(identifier).display", title: layoutLanguage.text(.tableDisplay)),
         .init(id: "\(identifier).cameraMode", group: .table, title: layoutLanguage.text(.tableView), detail: is3D ? "3D" : "2D",
               segments: ["2D", "3D"], disabled: controlLayoutBusy || editingControlLayout, action: toggleCamera),
         .init(id: "menu.tableGrid", group: .table, title: layoutLanguage.text(.settingsGrid), selected: pagePreferences.enabled(.grid), action: {
             setPagePreference(.grid, pagePreferences.enabled(.grid) ? 0 : 1)
         })]
        if let gridControls {
            let disabled = controlLayoutBusy || editingControlLayout || gridControls.settingsBusy
            let configuration = gridControls.configuration
            items.removeAll { $0.id == "menu.tableGrid" }
            items += [
                .init(id: identifier + ".gridDensity", group: .table, title: layoutLanguage.text(.tableGridPrecision),
                      detail: configuration.density.title, segments: ["4×8", "8×16"], disabled: disabled, action: {
                          guard !controlLayoutBusy, !editingControlLayout, !gridControls.settingsBusy else { return }
                          var next = configuration; next.density = next.density == .coarse ? .fine : .coarse
                          gridControls.change(next)
                      }),
                .init(id: identifier + ".gridSnap", group: .table, title: layoutLanguage.text(.tableGridSnap),
                      selected: configuration.snapping, disabled: disabled, action: {
                          guard !controlLayoutBusy, !editingControlLayout, !gridControls.settingsBusy else { return }
                          var next = configuration; next.snapping.toggle(); gridControls.change(next)
                      }),
                .init(id: "menu.tableGrid", group: .table, title: layoutLanguage.text(.tableShowGrid),
                      selected: pagePreferences.enabled(.grid), disabled: disabled, action: {
                          guard !controlLayoutBusy, !editingControlLayout, !gridControls.settingsBusy else { return }
                          setPagePreference(.grid, pagePreferences.enabled(.grid) ? 0 : 1)
                      })
            ]
        }
        items.insert(contentsOf: viewModeMenuItems.map { item in
            var row = item
            row.disabled = row.disabled || controlLayoutBusy || editingControlLayout
            return row
        }, at: min(2, items.count))
        if fixedView3D != nil { items.removeAll { $0.id == "\(identifier).cameraMode" } }
        if let planning {
            if planning.showsAimCloseupSetting && (!planning.assessmentMode || planning.allowsAssessmentAimCloseup) {
            items.append(.init(id: "menu.aimCloseup", group: .shot, title: layoutLanguage.text(.settingsCloseup), detail: planning.closeupUnavailableReason, selected: pagePreferences.enabled(.closeup),
                disabled: planning.closeupUnavailableReason != nil,
                action: { setPagePreference(.closeup, pagePreferences.enabled(.closeup) ? 0 : 1) }))
            }
            if !planning.assessmentMode {
            if planning.showsTrajectorySetting {
            items.append(.init(id: identifier + ".trajectory", group: .shot, title: layoutLanguage.text(.tablePathMode)
                    .replacingOccurrences(of: "{mode}", with: is3D && planning.hides3DAssists?.wrappedValue == true
                        ? layoutLanguage.text(.tableHideLines) : pagePreferences.trajectoryDetail.tableLabel(in: layoutLanguage)),
                disclosure: true, action: { menu = .trajectory }))
            }
            if planning.showsSeparationSetting {
            items += [TablePreferenceField.separation].map { field in
                DailyHUDMenuItem(id: identifier + "." + field.rawValue, group: .shot, title: layoutLanguage.text(.settingsSeparation),
                    selected: pagePreferences.enabled(field), action: {
                        setPagePreference(field, pagePreferences.enabled(field) ? 0 : 1)
                    })
            }
            }
            }
            items.append(.init(id: identifier + ".transparency", group: .controls, title: layoutLanguage.text(.tableOpacity),
                detail: "\(Int((planning.transparency.wrappedValue * 100).rounded()))%", disclosure: true, action: { showSpinPad = true; menu = .transparency }))
        }
        if preferencePage.usesFreeControlLayout && !FreeControlCatalog.ids(page: preferencePage, mode: is3D ? .threeD : .twoD).isEmpty {
            items.append(.init(id: "controlLayout.open", group: .controls, title: layoutLanguage.text(.layoutOpen),
                detail: controlLayoutBusy ? layoutLanguage.text(.layoutBusy) : nil, disclosure: true,
                disabled: controlLayoutBusy, action: {
                    guard !controlLayoutBusy else { return }
                    menu = nil; showSpinPad = false; editingControlLayout = true
                }))
        }
        if let planning {
            if let section = planning.secondaryMenu {
                items.append(.init(id: section.id, group: .practice, title: section.title, disclosure: true,
                    disabled: section.disabled, action: { menu = .secondary }))
            }
            items += planning.menuItems.map { item in
                var closingItem = item
                if item.selected == nil, item.segments.isEmpty, let action = item.action {
                    closingItem.action = { menu = nil; action() }
                }
                return closingItem
            }
        }
        items += displayMenuItems.map { item in
            var closingItem = item
            if item.selected == nil, item.segments.isEmpty, let action = item.action {
                closingItem.action = { menu = nil; action() }
            }
            return closingItem
        }
        if let style = pagePreferences.ghostBallStyle {
            let item = DailyHUDMenuItem(id: "menu.ghostBall", group: preferencePage.ghostBallReference == "预测碰撞位置" ? .shot : .diagram, title: layoutLanguage.text(.tableGhost),
                detail: !style.ring && !style.sphere ? layoutLanguage.text(.tableGhostOff) : style.summary,
                disclosure: true, disabled: controlLayoutBusy, action: { menu = .ghostBall })
            let index = items.firstIndex { $0.id == "angleDynamic.aimPipe" } ?? items.endIndex
            items.insert(item, at: index)
        }
        if let memoryHost {
            items.append(.init(id: identifier + ".reset", group: .formation, title: layoutLanguage.text(.tableResetBalls),
                disabled: planning?.isAnimating == true || (gridControls != nil && controlLayoutBusy), action: {
                    menu = nil
                    memoryHost.boardMemory.reset { memoryHost.resetRememberedBoard() }
                }))
        }
        if let planning, let selection = planning.breakGameSelection {
            let game = DailyHUDMenuItem(id: "break.settings", group: .gameplay, title: layoutLanguage.text(.tableBreakGame),
                detail: layoutLanguage.breakGameTitle(BreakFlowRunner.game(forBallCount: selection.wrappedValue)),
                disclosure: true, disabled: planning.isAnimating || planning.breakGameDisabled, action: { menu = .breakGame })
            items.append(game)
        }
        items.insertTargetContactPoint(for: preferencePage, scene: vm.scene, preferences: tablePreferences)
        return items
    }

    private var allowsClothObservation: Bool {
        guard is3D, !editingControlLayout, menu == nil, !showAtlasCushions,
              !vm.temporaryTopDownActive, !vm.isDragging, !layoutAimDragging,
              planning?.allowsClothObservation != false, gridControls?.isBusy != true else { return false }
        return planning?.isAnimating != true || (vm.isTeachingShotRolling && planning?.allowsObservationWhileAnimating == true)
    }

    private var sceneFullscreen: some View {
        AngleSceneView(
            scene: vm.scene,
            cameraMode: $vm.cameraMode,
            pocketDisplayOrientation: .init(portrait: portrait),
            interactionMode: gridControls?.isBusy == true ? .none : planning?.locksSceneInteraction == true
                && !(planning?.allowsObservationWhileAnimating == true && vm.isTeachingShotRolling)
                ? .none : (is3D ? .cameraControl : .tapsOnly),
            // Core-template fitting also handles rotated 2D; the legacy rotated
            // fitter imposes an extra minimum scale and detaches the palette from the rail.
            autoFitsLandscapeTable: !is3D,
            backgroundColor: is3D ? .black : .clear,
            onPocketTapped: vm.isTeachingShotRolling || planning?.allowsPocketSelection == false ? nil : { index in vm.selectPocket(at: index) },
            draggableBallNodes: vm.isTeachingShotRolling || gridControls?.isBusy == true ? [] : vm.draggableBalls,
            limitsPerspectiveBallDraggingToCue: allowsPaletteDrag,
            samplesFinalBallDrag: gridControls != nil,
            onDragBegan: { node in
                onFirstDrag()
                vm.beginTableBallDrag(node)
            },
            onDragMoved: { node, pos in vm.dragMoved(node: node, worldPosition: pos) },
            onDragEnded: { node in vm.endTableBallDrag(node) },
            onDragEndedAt: { node, localPoint in
                guard allowsPaletteDrag, !is3D || vm.temporaryTopDownActive,
                      BTBallPaletteDragBack.hitPalette(localPoint: localPoint, sceneFrame: sceneFrame, paletteFrame: paletteFrame),
                      let key = vm.scene.ballKey(for: node) else { return }
                vm.removeFromTable(key)
            },
            selectableBallNodes: vm.isTeachingShotRolling ? [] : vm.selectableBalls + (is3D ? [vm.scene.cueBallNode].compactMap { $0 } : []),
            onBallTapped: { node in
                if let key = vm.scene.ballKey(for: node) {
                    if PositionPlayBall.isCue(key) { vm.requestPlayerView(.thirdPerson) }
                    else { vm.selectTarget(key: key) }
                }
            },
            constraintInput: planning?.constraintInput,
            onAimNudged: planning?.onAimNudged,
            onAimDragActiveChanged: { active in
                layoutAimDragging = active
                planning?.onAimDragActiveChanged?(active)
            },
            projector: projector,
            contentIsAnimating: spinTouchActive || aimTouchActive || powerTouchActive || vm.isDragging || vm.cameraTransitionBusy || planning?.isAnimating == true || gridControls?.isBusy == true || (gridControls != nil && draggingKey != nil),
            fpsReadoutState: fps,
            twoViewReadableFrameInWindow: cameraReadableFrame,
            onCameraObservationBegan: { vm.beginCameraObservation() },
            onCameraObservationEnded: { vm.endCameraObservation() },
            resolveP01AimPan: vm.isTeachingShotRolling ? nil : planning?.resolveP01AimPan,
            onClothObservation: allowsClothObservation ? {} : nil,
            onTemporaryTopDownDismiss: { vm.endTemporaryTopDown() },
            topDownContentRevision: vm.topDownContentRevision,
            usesStandardTemporaryTable: planning != nil || vm.scene.cameraRig?.p01AnchoredTransitions == true
        )
        .clipped()
        .background(frameReader("scene"))
    }

    private var pocketPreview: PocketPreviewControl? {
        guard preferencePage.supportsPocketPreview else { return nil }
        let available = !controlLayoutBusy && !editingControlLayout && menu == nil && !showSpinPad
            && !showAtlasCushions && !paletteTouchActive && !vm.isTeachingShotRolling
        return vm.pocketPreviewControl(held: $pocketPreviewHeld, enabled: available,
            publicPocketOnly: preferencePage.pocketPreviewPolicy == .question, didBegin: { planning?.onObservation?("observation") })
    }

    @ViewBuilder private var cameraButtons: some View {
        if let rig = vm.scene.cameraRig {
            ShotPlayerCameraButtons(controlSpacing: 4, rig: rig,
                isEnabled: !layoutAimDragging && !aimTouchActive && (objectObservationOnly || vm.temporaryTopDownActive || planning?.allowsObservationWhileAnimating == true || (planning.map { !$0.isAnimating } ?? (rig.usesP01Camera || vm.currentPlayerAim != nil))),
                temporaryTopDownActive: vm.temporaryTopDownActive,
                onTemporaryTopDownBegan: { vm.beginTemporaryTopDown() },
                onTemporaryTopDownEnded: { vm.endTemporaryTopDown() },
                pocketPreview: pocketPreview,
                observationOnly: objectObservationOnly,
                observationTargetAvailable: vm.targetNode != nil,
                firstPersonAvailable: !rig.usesP01Camera || rig.p01RollingShot != nil || (vm.permitsTeachingPlayerView && vm.permitsFirstPersonAddress),
                thirdPersonAvailable: vm.permitsTeachingPlayerView && (objectObservationOnly || vm.isTeachingShotRolling || vm.teachingObservationAim != nil || vm.targetNode?.isHidden == false),
                temporaryTopDownAvailable: !rig.usesP01Camera || (vm.permitsTemporaryTopDown && !rig.p01ShotFrozen),
                onSelect: { view in
                    if objectObservationOnly, let target = vm.targetNode {
                        if rig.usesP01Camera { vm.requestTeachingObjectObservation() }
                        else { vm.refreshObservationCameraContext(); rig.observe(at: target.position) }
                    } else if view == .thirdPerson && !vm.isTeachingShotRolling && vm.teachingObservationAim == nil,
                              let target = vm.targetNode, !target.isHidden {
                        vm.refreshObservationCameraContext()
                        _ = rig.observeP01Object(at: target.position, toward: rig.observationPocket?.1,
                                                 animated: !UIAccessibility.isReduceMotionEnabled)
                    } else {
                        vm.requestPlayerView(view, resetThirdPerson: view == .thirdPerson && rig.p01AnchoredTransitions)
                    }
                })
        }
    }

    private func powerColumn(velocity: Binding<Double>, foundation f: DailyLayoutMetrics.Foundation) -> some View {
        // Measure the actual native instrument, not the reserved 60pt column.
        // Keep a >=44pt power target and the original camera's absolute centre.
        let instrumentWidth = max(CGFloat(44), f.topDiameter)
        var cameraColumn = f.right
        cameraColumn.size.width = instrumentWidth
        return BTShotInstrumentColumn(spinX: planning?.spinX.wrappedValue ?? 0, spinY: planning?.spinY.wrappedValue ?? spinHeight?.wrappedValue ?? 0,
            onSpinTap: (spinHeight == nil && planning == nil) || planning?.showsSpinSlot == false ? nil : { showSpinPad = true },
            showsDisabledSpinEntry: showsDisabledSpinEntry, velocity: velocity,
            range: planning?.velocityRange ?? ShotTuning.velocityRange,
            isDisabled: !BTTeachingInstrumentLayout.effectiveEnabled((planning?.instrumentsEnabled ?? true) || planning?.showsReadOnlyDemonstration == true,
                temporaryTopDownActive: vm.temporaryTopDownActive),
            isReadOnly: planning?.showsReadOnlyDemonstration == true,
            spinTapEnabled: !vm.temporaryTopDownActive,
            onPowerDragBegan: { powerTouchActive = true }, onPowerDragEnded: { _ in powerTouchActive = false },
            fixedPowerBarHeight: f.rulerLength,
            powerControlName: .layoutCueSpeed, compactPowerBarWidth: DailyLayoutMetrics.rulerWidth,
            compactSpinButtonDiameter: f.topDiameter, compactGroupSpacing: Spacing.xs,
            reportsPowerShellBounds: true)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("solver.power")
            .accessibilityLabel(layoutLanguage.text(.layoutCueSpeed))
            .accessibilityValue(String(format: "%.2f", velocity.wrappedValue))
            .frame(width: instrumentWidth)
            .overlayPreferenceValue(BTPowerShellBoundsKey.self) { bounds in
                GeometryReader { proxy in
                    if is3D, let bounds {
                        cameraButtons
                            .background(GeometryReader { measure in
                                Color.clear.preference(key: TeachingCameraHeight.self, value: measure.size.height)
                            })
                            .controlLayoutGroup(.camera, anchorMotion: .instrument)
                            .offset(DailyLayoutMetrics.CameraLane(column: cameraColumn, rulerHeight: f.rulerLength,
                                powerShell: proxy[bounds], stackHeight: cameraStackHeight).offset)
                    }
                }
            }
            .onPreferenceChange(TeachingCameraHeight.self) { if $0 > 0 { cameraStackHeight = $0 } }
    }

    private func teachingSpinPad(_ height: Binding<Double>, foundation f: DailyLayoutMetrics.Foundation,
                                 pointsPerMetre: CGFloat) -> some View {
        // Same unzoomed inner-cloth bounds and fixed card sizing as daily.
        let inner = CGRect(x: 0, y: 0,
            width: CGFloat(f.rotated ? AngleSceneCalculator.innerWidth : AngleSceneCalculator.innerLength) * pointsPerMetre,
            height: CGFloat(f.rotated ? AngleSceneCalculator.innerLength : AngleSceneCalculator.innerWidth) * pointsPerMetre)
        let layout = DailyLayoutMetrics.SpinPad(playingRect: inner, displayScale: displayScale,
            maximumExtent: UIDevice.current.userInterfaceIdiom == .pad ? 310 : max(inner.width, inner.height))
        return BTSceneSpinPadOverlay(spinX: planning?.spinX ?? .constant(0), spinY: height, scene: vm.scene,
            tableWidth: inner.width, bottomPadding: (f.stage.height - layout.extent) / 2,
            fixedCardExtent: layout.extent, discOpacity: planning.map { 1 - $0.transparency.wrappedValue } ?? 1,
            locksSideSpin: planning == nil,
            editingDisabled: planning.map { ($0.assessmentMode && !$0.allowsAssessmentSpinEditing) || !$0.instrumentsEnabled } ?? false,
            allowsVerticalAdjustment: planning?.allowsVerticalSpinEditing ?? true,
            allowsSideAdjustment: planning?.allowsSideSpinEditing ?? true,
            defersStrikeAccessUntilSubmission: planning?.defersStrikeAccessUntilSubmission ?? false,
            onSpinChange: planning?.onSpinChange,
            onClose: { showSpinPad = false })
            .simultaneousGesture(DragGesture(minimumDistance: 0).updating($spinTouchActive) { _, active, _ in active = true })
            .frame(width: f.stage.width, height: f.stage.height)
            .position(x: f.stage.midX, y: f.stage.midY)
            .accessibilityIdentifier(identifier + ".spinPad")
    }

    /// 球库槽位：在库点击上桌；在桌点击（非母球）撤下回库；当前目标球高亮圈。
    private func ballToken(_ key: String, diameter: CGFloat, slotHeight: CGFloat) -> some View {
        let onTable = vm.onTableKeys.contains(key)
        let assigned = planning?.paletteRoles[key]
        let state = BTBallPaletteState(allowsPaletteDrag ? .placement : .remaining,
            onTable: onTable && assigned != .completed,
            selected: vm.selectedTargetKey == key || assigned != nil, preparingBreak: vm.isBreakMode)
        let role = state.showsSelection ? assigned : nil
        let value = vm.isBreakMode ? layoutLanguage.text(.freeBreakLocked)
            : !allowsPaletteDrag && !state.isOnTable ? layoutLanguage.text(.tableDone)
            : planning?.paletteRoleDescription?(key) ?? role?.label(in: layoutLanguage)
                ?? layoutLanguage.text(onTable ? .tableOn : .tableOff)
        return Button {
            if let onPaletteTap { onPaletteTap(key) }
            else if let planning { planning.onPaletteTap(key) }
            else if onTable { vm.removeFromTable(key) } else { vm.placeFromPalette(key) }
        } label: {
            PoolBallFace(key: key, diameter: diameter).opacity(state.opacity)
                .overlay(Circle().stroke(role?.tint ?? BallRoleStyle.current.color, style: StrokeStyle(lineWidth: 2, dash: role == .upcoming ? [3, 3] : []))
                    .padding(-1).opacity(state.showsSelection ? 1 : 0))
                .overlay(alignment: .bottomTrailing) {
                    if planning?.showsPaletteRoleNumbers == true, let role {
                        BTPaletteRoleNumber(role: role)
                    }
                }
                .frame(width: diameter + 2, height: min(max(32, diameter), slotHeight))
                .frame(height: slotHeight).contentShape(Rectangle())
        }
        .buttonStyle(BTHUDPressStyle()).disabled(!paletteTokensEnabled)
        .simultaneousGesture(DragGesture(minimumDistance: BTBallPaletteMetrics.dragMinimumDistance,
                                        coordinateSpace: .named(identifier))
            .updating($paletteTouchActive) { _, active, _ in active = gridControls != nil }
            .onChanged { value in
                guard allowsPaletteDrag, paletteTokensEnabled, !onTable else { return }
                draggingKey = key
                let preview = BTPalettePlacement.sample(key: key, finger: value.location, sourceDiameter: diameter,
                    sceneFrame: sceneFrame, projector: projector, constrain: vm.palettePlacement)
                dragLocation = preview.location; dragOverTable = preview.isValid
                gridControls?.paletteCandidate(preview.resolvedWorld)
            }.onEnded { value in
                defer {
                    draggingKey = nil; dragOverTable = false; projector.palettePreview = nil
                    gridControls?.paletteCandidate(nil)
                }
                guard draggingKey == key, allowsPaletteDrag, paletteTokensEnabled, !onTable else { return }
                // The final event may differ from the last preview, especially near the table edge.
                let final = BTPalettePlacement.sample(key: key, finger: value.location, sourceDiameter: diameter,
                    sceneFrame: sceneFrame, projector: projector, constrain: vm.palettePlacement)
                guard let world = final.requestedWorld else { return }
                onPalettePlace?(key, world)
            }, including: allowsPaletteDrag && !onTable ? .all : .subviews)
        .accessibilityLabel(layoutLanguage.tableBallName(key))
        .contextMenu {
            if let clear = planning?.onPaletteClearRole, role != nil {
                Button(layoutLanguage.text(.tableClearRole)) { clear(key) }
            }
        }
        .accessibilityActions {
            if let clear = planning?.onPaletteClearRole, role != nil {
                Button(layoutLanguage.text(.tableClearRole)) { clear(key) }
            }
        }
        .accessibilityValue(value)
        .accessibilityHint(planning?.assessmentMode == true ? layoutLanguage.text(.tableLockedBall) :
            (onTable ? (planning == nil && onPaletteTap == nil ? layoutLanguage.text(.tablePutBack) : planning?.onPaletteClearRole != nil ? layoutLanguage.text(.tableChooseRole) : layoutLanguage.text(.tableLocate)) : layoutLanguage.text(.tablePlace)))
        .accessibilityIdentifier("paletteBall_\(key)")
    }

    private func frameReader(_ id: String) -> some View {
        GeometryReader { proxy in
            Color.clear.preference(key: BTShotPageFramePreference.self,
                value: [id: proxy.frame(in: .named(identifier))])
        }
    }

}

private struct TeachingTitleSize: PreferenceKey {
    static let defaultValue = CGSize.zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) { value = nextValue() }
}

private struct TeachingCameraFrame: PreferenceKey {
    static var defaultValue: CGRect? = nil
    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) { value = nextValue() ?? value }
}

private struct TeachingCameraHeight: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// Five-character teaching titles share the same two-line words and centred third character.
struct BTTeachingFiveCharacterTitle: View {
    let words: String
    let middleCharacter: String
    let identifier: String

    var body: some View {
        HStack(spacing: 1) {
            Text(words).lineLimit(2).accessibilityIdentifier(identifier + ".titleWords")
            Text(middleCharacter).accessibilityIdentifier(identifier + ".titleConjunction")
        }.font(Font.btFootnote.weight(.semibold))
    }
}

/// Logical-point contract shared by the two instrument columns. The containing
/// page aligns pairedLeftContent and the power column at Foundation.left/right.minY.
struct BTTeachingInstrumentLayout: Equatable {
    let topDiameter: CGFloat
    let rulerLength: CGFloat
    let auxiliarySize: CGFloat
    let horizontalActions: Bool
    var columnWidth: CGFloat { DailyLayoutMetrics.controlColumnWidth }
    var rulerWidth: CGFloat { DailyLayoutMetrics.rulerWidth }
    var groupSpacing: CGFloat { Spacing.xs }
    var strikeDiameter: CGFloat { DailyLayoutMetrics.controlColumnWidth }

    init(foundation: DailyLayoutMetrics.Foundation) {
        topDiameter = foundation.topDiameter
        rulerLength = foundation.rulerLength
        auxiliarySize = foundation.auxiliarySize
        horizontalActions = foundation.horizontalActions
    }

    static func effectiveEnabled(_ enabled: Bool, temporaryTopDownActive: Bool) -> Bool {
        enabled && !temporaryTopDownActive
    }
}

/// The same spin/ruler/readout ledger as the standard power column. Quiz pages
/// reserve it without exposing inactive controls; their primary action shares the
/// standard strike baseline regardless of whether an auxiliary action is present.
struct BTTeachingPrimaryActionColumn<Actions: View>: View {
    @Environment(\.cueLanguage) private var language
    let layout: BTTeachingInstrumentLayout
    @ViewBuilder var actions: () -> Actions
    var body: some View {
        VStack(spacing: 4) {
            VStack(spacing: layout.groupSpacing) {
                VStack(spacing: 2) {
                    Color.clear.frame(height: layout.topDiameter)
                    Text(language.text(language == .english ? .tableTipShort : .layoutTipPosition)).font(.btMicro)
                }
                VStack(spacing: 6) {
                    Color.clear.frame(height: layout.rulerLength)
                    VStack(spacing: 0) {
                        Text(language.text(.tableCueSpeedShort)).font(.btMicro)
                        Text("2.00").font(HUDStyle.valueFontCompact)
                    }.fixedSize()
                }.padding(.vertical, 6)
            }.hidden().accessibilityHidden(true)
            Color.clear.frame(height: layout.strikeDiameter).accessibilityHidden(true)
        }
        .frame(width: layout.columnWidth)
        .overlay(alignment: .bottom) { actions() }
        // Expose the real action children as one container, not an empty ledger element.
        .accessibilityElement(children: .contain)
    }
}

/// A top entry matching the spin button's circle + label ledger. A paired left
/// host should place this immediately before BTTeachingAimRuler with groupSpacing.
struct BTTeachingInstrumentEntry<Content: View>: View {
    let layout: BTTeachingInstrumentLayout
    let label: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 2) {
            content().frame(width: layout.topDiameter, height: layout.topDiameter)
            Text(label).font(.btMicro).foregroundStyle(.btTextSecondary)
        }.frame(width: layout.columnWidth)
    }
}

/// Matches the daily direction shell without stretching the effective track to
/// fill its hit target or adding a fake numeric footer opposite the speed readout.
private struct TeachingInstrumentActivityKey: EnvironmentKey {
    static let defaultValue: ((Bool) -> Void)? = nil
}

extension EnvironmentValues {
    var teachingInstrumentActivity: ((Bool) -> Void)? {
        get { self[TeachingInstrumentActivityKey.self] }
        set { self[TeachingInstrumentActivityKey.self] = newValue }
    }
}

struct BTTeachingAimRuler: View {
    @Environment(\.cueLanguage) private var language
    @Environment(\.teachingInstrumentActivity) private var reportActivity
    let layout: BTTeachingInstrumentLayout
    var enabled = true
    let onNudge: (Float) -> Void
    var degreesPerPoint: Float = AimWheelGain.defaultDegreesPerPoint
    var onDragActiveChanged: ((Bool) -> Void)? = nil

    var body: some View {
        VStack(spacing: 6) {
            BTAimWheel(onNudge: onNudge, degreesPerPoint: degreesPerPoint,
                degreeHapticEnabled: false, travelHapticEnabled: true,
                onDragActiveChanged: { active in
                    reportActivity?(active)
                    onDragActiveChanged?(active)
                }, visibleWidth: layout.rulerWidth,
                usesCompactAppearance: true, showsDirectionLabel: false)
                .frame(width: 44, height: layout.rulerLength)
            Text(language.text(.layoutAim)).font(.btMicro).foregroundStyle(.btTextSecondary)
        }
        .padding(.vertical, 6)
        .background {
            RoundedRectangle(cornerRadius: BTRadius.xl)
                .fill(HUDStyle.controlBackground)
                .overlay(RoundedRectangle(cornerRadius: BTRadius.xl)
                    .stroke(HUDStyle.hairline, lineWidth: HUDStyle.hairlineWidth))
                .frame(width: layout.rulerWidth + 12)
        }
        .frame(width: layout.columnWidth)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.3)
        .freeControlItem("shot.aim", key: .layoutAim)
    }
}

/// Auto-aim pages omit the direction control while retaining the same action slots.
/// Match the ruler's intrinsic label height, including Dynamic Type, without
/// registering an invisible editable control in the personal layout editor.
struct BTTeachingAimRulerSpace: View {
    @Environment(\.cueLanguage) private var language
    let layout: BTTeachingInstrumentLayout

    var body: some View {
        VStack(spacing: 6) {
            Spacer(minLength: 0).frame(height: layout.rulerLength)
                .accessibilityHidden(true)
            Text(language.text(.layoutAim)).font(.btMicro).hidden().accessibilityHidden(true)
        }
        .padding(.vertical, 6)
        .frame(width: layout.columnWidth)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Stage-local points: x right, y down. This reference is derived from the
/// unzoomed 2D table, even while the scene is showing a perspective camera.
struct BTTeachingPageLayout {
    let stageSize: CGSize
    let innerRect: CGRect
    let instruments: BTTeachingInstrumentLayout
    let spinPadPresented: Bool
    let spinPadFrame: CGRect
    /// Persistent teaching data remains readable beside, rather than underneath, the editor.
    var expandedReadoutFrame: CGRect {
        CGRect(x: innerRect.minX + Spacing.md, y: informationTop,
            width: max(1, spinPadFrame.minX - innerRect.minX - 2 * Spacing.md),
            height: max(1, innerRect.height - 2 * Spacing.md))
    }
    var informationTop: CGFloat { innerRect.minY + Spacing.md }

    init(stageSize: CGSize, rotated: Bool, pointsPerMetre: CGFloat,
         instruments: BTTeachingInstrumentLayout, spinPadPresented: Bool,
         displayScale: CGFloat = 1, spinPadMaximumExtent: CGFloat = 310) {
        self.stageSize = stageSize
        let innerSize = CGSize(
            width: CGFloat(rotated ? AngleSceneCalculator.innerWidth : AngleSceneCalculator.innerLength) * pointsPerMetre,
            height: CGFloat(rotated ? AngleSceneCalculator.innerLength : AngleSceneCalculator.innerWidth) * pointsPerMetre)
        innerRect = CGRect(x: (stageSize.width - innerSize.width) / 2,
                           y: (stageSize.height - innerSize.height) / 2,
                           width: innerSize.width, height: innerSize.height)
        let extent = DailyLayoutMetrics.SpinPad(playingRect: innerRect, displayScale: displayScale,
            maximumExtent: spinPadMaximumExtent.isFinite ? spinPadMaximumExtent : max(innerRect.width, innerRect.height)).extent
        spinPadFrame = CGRect(x: (stageSize.width - extent) / 2, y: (stageSize.height - extent) / 2,
                              width: extent, height: extent)
        self.instruments = instruments
        self.spinPadPresented = spinPadPresented
    }
}

private struct BTTeachingPageLayoutKey: EnvironmentKey {
    static let defaultValue: BTTeachingPageLayout? = nil
}

extension EnvironmentValues {
    var teachingTableLayout: BTTeachingPageLayout? {
        get { self[BTTeachingPageLayoutKey.self] }
        set { self[BTTeachingPageLayoutKey.self] = newValue }
    }
}

/// Ordinary notices yield to the spin editor; persistent teaching values do not
/// disappear merely because a notice is suppressed. Confirmation cards are not
/// represented by this type and keep their own presentation/interaction contract.
struct BTTeachingInformation: Equatable {
    enum Kind: Equatable { case notice, readout }
    let text: String
    var kind: Kind = .notice
    var symbol: String? = nil
    var identifier: String? = nil
    var expandedText: String? = nil
    var showsSymbol = true
    var detailText: String? = nil
    var overlaysLightTrajectory = false

    var effectiveSymbol: String? { showsSymbol ? (symbol ?? (kind == .notice ? "info.circle" : nil)) : nil }
    func isVisible(spinPadPresented: Bool) -> Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (kind == .readout || !spinPadPresented)
    }
}

enum BTTeachingNoticePlacement {
    /// A ball under one end of a short readout may leave no second free row.
    /// Slide within the existing scroll viewport, without changing the text width.
    static func horizontalClearance(text: CGRect, balls: [CGRect], viewportWidth: CGFloat) -> CGFloat {
        guard !text.isEmpty, text.width < viewportWidth else { return 0 }
        let obstacles = balls.map { $0.insetBy(dx: -4, dy: -4) }
        guard obstacles.contains(where: { $0.intersects(text) }) else { return 0 }
        let limit = (viewportWidth - text.width) / 2
        let offsets = obstacles.flatMap { [floor($0.minX - text.maxX), ceil($0.maxX - text.minX)] }
        return offsets.filter { delta in
            abs(delta) <= limit && !obstacles.contains { $0.intersects(text.offsetBy(dx: delta, dy: 0)) }
        }.min { abs($0) < abs($1) } ?? 0
    }

    /// A tappable score reserves the entire button, including the space above and below the text.
    static func placement(text: CGRect, balls: [CGRect], viewportWidth: CGFloat, bottom: CGFloat,
                          allowsHorizontal: Bool, top: CGFloat?) -> CGSize {
        let down = displacement(text: text, balls: balls, bottom: bottom)
        guard allowsHorizontal, down == 0 else { return CGSize(width: 0, height: down) }
        let side = horizontalClearance(text: text, balls: balls, viewportWidth: viewportWidth)
        let sameRow = CGSize(width: side, height: 0)
        guard let top, top < text.minY, text.width <= viewportWidth,
              balls.contains(where: { text.intersects($0.insetBy(dx: -4, dy: -4)) }) else {
            return sameRow
        }
        // A second ball can force a large sideways jump. Prefer the closer safe position.
        let upper = text.offsetBy(dx: 0, dy: top - text.minY)
        let dx = horizontalClearance(text: upper, balls: balls, viewportWidth: viewportWidth)
        let candidate = upper.offsetBy(dx: dx, dy: 0)
        guard candidate.maxY <= bottom,
              !balls.contains(where: { candidate.intersects($0.insetBy(dx: -4, dy: -4)) }),
              side == 0 || hypot(dx, top - text.minY) < abs(side) else { return sameRow }
        return CGSize(width: dx, height: top - text.minY)
    }

    /// Same axes as CameraRig.applyTopDown2D and applyTopDown2DRotated.
    static func ball(in stage: CGSize, rotated: Bool, worldXZ: CGPoint, pan: CGPoint,
                     orthographicScale: Double) -> CGRect? {
        guard orthographicScale.isFinite, orthographicScale > 0, stage.height > 0,
              worldXZ.x.isFinite, worldXZ.y.isFinite else { return nil }
        let ppm = stage.height / CGFloat(2 * orthographicScale)
        let x = (worldXZ.x - pan.x) * ppm
        let z = (worldXZ.y - pan.y) * ppm
        let radius = CGFloat(AngleSceneCalculator.ballRadius) * ppm
        return CGRect(x: stage.width / 2 + (rotated ? z : x) - radius,
                      y: stage.height / 2 + (rotated ? -x : z) - radius,
                      width: 2 * radius, height: 2 * radius)
    }

    /// The first free strip in the upper table. Never push a scroller into the
    /// editor, the closeup reserve or the lower two thirds of the playing area.
    static func displacement(text: CGRect, balls: [CGRect], bottom: CGFloat) -> CGFloat {
        guard !balls.isEmpty, !text.isEmpty, text.maxY <= bottom else { return 0 }
        var candidate = text
        for ball in balls.sorted(by: { $0.minY < $1.minY }) where !ball.isEmpty {
            let obstacle = ball.insetBy(dx: -4, dy: -4)
            if candidate.intersects(obstacle) {
                candidate.origin.y = obstacle.maxY.rounded(.up)
                if candidate.maxY > bottom { return 0 }
            }
        }
        return candidate.minY - text.minY
    }
}

struct BTTeachingInformationLayer: View {
    @Environment(\.teachingTableLayout) private var layout
    @State private var naturalSize = CGSize(width: 0, height: 1)
    private var naturalHeight: CGFloat { naturalSize.height }
    @State private var wideHeight: CGFloat = 1
    @Environment(\.presentScoreDetails) private var presentScoreDetails
    let items: [BTTeachingInformation]
    var ballFrames: [CGRect] = []
    var permitsHorizontalClearance = false

    var body: some View {
        if let layout {
            let expanded = layout.spinPadPresented
            let lane = layout.expandedReadoutFrame
            let fullWidth = max(1, layout.innerRect.width - 2 * Spacing.md)
            let topCapacity = max(44, layout.innerRect.maxY - layout.informationTop - Spacing.md
                - BTAimCloseupHUD.defaultDiameter - Spacing.sm)
            // When a top strip cannot fit the text, reserve the closeup's width
            // beside a scrollable information column. This also leaves a clear
            // vertical region around horizontal aiming and defensive sight lines.
            let sideColumn = !expanded && wideHeight > topCapacity
            // A portrait table often has ample room above the editor but only a
            // few characters beside it. Use that full-width space when the
            // measured readout fits; retain the side lane on short tables.
            let aboveEditorHeight = max(0, layout.spinPadFrame.minY - layout.informationTop - Spacing.sm)
            let aboveEditor = expanded && wideHeight <= aboveEditorHeight
            let leading = (expanded && !aboveEditor) || sideColumn
            let width = expanded && !aboveEditor ? lane.width : (sideColumn
                ? max(44, fullWidth - BTAimCloseupHUD.defaultDiameter - Spacing.sm) : fullWidth)
            let availableHeight = aboveEditor ? aboveEditorHeight
                : (expanded || sideColumn ? lane.height : topCapacity)
            let textFrame = CGRect(x: (layout.stageSize.width - naturalSize.width) / 2,
                y: layout.informationTop, width: naturalSize.width, height: naturalHeight)
            let hasDetails = items.contains { $0.detailText != nil }
            let offset: CGSize = expanded || sideColumn ? .zero : BTTeachingNoticePlacement.placement(
                text: textFrame, balls: ballFrames, viewportWidth: width,
                bottom: min(layout.informationTop + topCapacity, layout.innerRect.minY + layout.innerRect.height / 3),
                allowsHorizontal: permitsHorizontalClearance,
                top: hasDetails ? layout.innerRect.minY + Spacing.xs : nil)
            ScrollView(.vertical) {
                content(expanded: expanded, leading: leading)
                    .background(GeometryReader { geometry in
                        // A result can be laid out while the balls are still rolling.
                        // Keep its width even when projection is temporarily unavailable.
                        Color.clear.preference(key: BTTeachingInformationSizeKey.self, value: geometry.size)
                    })
                    .anchorPreference(key: BTTeachingInformationBoundsKey.self, value: .bounds) { $0 }
                    .offset(x: hasDetails ? 0 : offset.width)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDisabled(naturalHeight <= availableHeight)
            .frame(width: width, height: min(naturalHeight, availableHeight))
            .background {
                // Measure the preferred width independently of the chosen layout,
                // so narrowing the visible column cannot create a feedback loop.
                content(expanded: expanded, leading: false)
                    .frame(width: fullWidth).fixedSize(horizontal: false, vertical: true)
                    .background(GeometryReader { geometry in
                        Color.clear.preference(key: BTTeachingInformationWideHeightKey.self, value: geometry.size.height)
                    })
                    .hidden().allowsHitTesting(false).accessibilityHidden(true)
            }
            .backgroundPreferenceValue(BTTeachingInformationBoundsKey.self) { contentBounds in
                GeometryReader { geometry in
                    let window = geometry.frame(in: .global)
                    let visible = contentBounds.map {
                        geometry[$0].intersection(CGRect(origin: .zero, size: geometry.size))
                    } ?? .null
                    // Protect visible information, not the empty horizontal space
                    // in a wide scroll viewport. Clipped text remains scrollable.
                    let page = geometry.frame(in: .named("controlLayout"))
                    Color.clear.preference(key: BTCloseupProtectedFramesKey.self,
                        value: visible.isNull || visible.isEmpty ? [] : [
                            visible.offsetBy(dx: window.minX, dy: window.minY)])
                        .preference(key: ControlLayoutFixedFramesKey.self,
                            value: visible.isNull || visible.isEmpty ? [] : [
                                visible.offsetBy(dx: page.minX, dy: page.minY)])
                }
            }
            .accessibilityIdentifier("teaching.informationViewport")
            #if DEBUG
            .background {
                if ProcessInfo.processInfo.arguments.contains("-kBall.probe") {
                    Color.clear.frame(width: 1, height: 1).accessibilityElement()
                        .accessibilityIdentifier("kBall.noticeGeometry")
                        .accessibilityLabel("Notice geometry")
                        .accessibilityValue(Text(verbatim: "stage=\(layout.stageSize) text=\(textFrame) shift=\(offset.height) cap=\(topCapacity) side=\(sideColumn) expanded=\(expanded) balls=\(ballFrames)"))
                        .allowsHitTesting(false)
                }
            }
            #endif
            .allowsHitTesting(naturalHeight > availableHeight || hasDetails)
            // The vertical scroller can shrink to the score button's width. Move the viewport
            // with the button so the label and its hit area are never clipped at the old origin.
            .offset(x: hasDetails ? offset.width : 0)
            .onPreferenceChange(BTTeachingInformationSizeKey.self) { size in
                if size.width.isFinite, size.height.isFinite, size.height >= 0 { naturalSize = size }
            }
            .onPreferenceChange(BTTeachingInformationWideHeightKey.self) { height in
                if height.isFinite && height >= 0 { wideHeight = height }
            }
            .padding(.leading, leading ? lane.minX : 0)
            .padding(.top, layout.informationTop + offset.height)
            .frame(width: layout.stageSize.width, height: layout.stageSize.height,
                   alignment: leading ? .topLeading : .top)
        }
    }

    private func content(expanded: Bool, leading: Bool) -> some View {
        VStack(alignment: leading ? .leading : .center, spacing: Spacing.xs) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                if item.isVisible(spinPadPresented: expanded) {
                    if let detail = item.detailText {
                        Button { presentScoreDetails(detail) } label: {
                            informationLabel(item, expanded: expanded).frame(minHeight: 44).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    } else {
                        informationLabel(item, expanded: expanded)
                            .accessibilityAddTraits(.isStaticText)
                    }
                }
            }
        }
    }

    private func informationLabel(_ item: BTTeachingInformation, expanded: Bool) -> some View {
        let label = HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            if let symbol = item.effectiveSymbol {
                Image(systemName: symbol).accessibilityHidden(true)
            }
            Text(expanded ? item.expandedText ?? item.text : item.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(expanded ? .footnote : .subheadline).foregroundStyle(.white)
        return Group {
            if item.overlaysLightTrajectory {
                // Keep the dark edge close to the glyphs where a white dash crosses the result.
                label.shadow(color: .black, radius: 0.5, y: -0.5)
                    .shadow(color: .black, radius: 0.5, y: 0.5)
                    .shadow(color: .black, radius: 0.7)
            } else {
                label
            }
        }
        .shadow(color: .black.opacity(0.8), radius: 2, y: 1)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(item.text)
        .accessibilityIdentifier(item.identifier ?? "teaching.information")
    }

}

private struct BTTeachingInformationBoundsKey: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = nextValue() ?? value
    }
}

private struct BTTeachingInformationSizeKey: PreferenceKey {
    static let defaultValue = CGSize.zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        let next = nextValue()
        if next.height >= value.height { value = next }
    }
}
private struct BTTeachingInformationWideHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// Uses the actual font's advance to choose a line, without expanding the header
/// or shrinking the palette. 2D/3D are indivisible display units. For an odd count,
/// the middle unit occupies a right-hand column centred between the two equal rows.
struct BTTablePageTitleLayout: Equatable {
    let upper: String
    let lower: String?
    let middle: String?
    let fontSize: CGFloat
    let width: CGFloat

    static func singleLineLimit(maximumBallCount: Int?) -> Int? {
        guard let count = maximumBallCount, (0..<15).contains(count) else { return nil }
        return 6
    }

    static func displayUnits(_ text: String) -> [String] {
        let characters = Array(text.filter { !$0.isNewline })
        var units: [String] = []
        var index = 0
        while index < characters.count {
            if (characters[index] == "2" || characters[index] == "3"),
               index + 1 < characters.count, characters[index + 1] == "D" {
                units.append(String(characters[index...index + 1])); index += 2
            } else {
                units.append(String(characters[index])); index += 1
            }
        }
        return units
    }

    static func capacityWidth(_ text: String, maximumBallCount: Int?, legacyWidth: CGFloat,
                              availableWidth: CGFloat, compact: Bool = false,
                              preferredLineBreak: Int? = nil) -> CGFloat {
        guard let limit = singleLineLimit(maximumBallCount: maximumBallCount),
              displayUnits(text).count <= limit, preferredLineBreak == nil else { return legacyWidth }
        let font = UIFont.systemFont(ofSize: compact ? 12 : 13, weight: .semibold)
        let natural = ceil((text.filter { !$0.isNewline } as NSString).size(withAttributes: [.font: font]).width)
        return min(max(0, availableWidth), max(legacyWidth, natural))
    }

    // English titles have no spare middle glyph. Keep hyphenated names and
    // 2D / 3D together and minimize the width of the wider of the two rows.
    private static func wordLines(_ text: String, font: UIFont) -> (String, String)? {
        guard text.contains(" "), text.contains(where: { $0.isASCII && $0.isLetter }) else { return nil }
        var best: (String, String)?
        var width = CGFloat.greatestFiniteMagnitude
        for index in text.indices where text[index] == " " {
            let first = String(text[..<index]).trimmingCharacters(in: .whitespaces)
            let second = String(text[index...]).trimmingCharacters(in: .whitespaces)
            guard !first.isEmpty, !second.isEmpty else { continue }
            let required = max((first as NSString).size(withAttributes: [.font: font]).width,
                               (second as NSString).size(withAttributes: [.font: font]).width)
            if required < width {
                best = (first, second)
                width = required
            }
        }
        return best
    }

    init(_ text: String, width: CGFloat = 60, compact: Bool = false, preferredLineBreak: Int? = nil,
         maximumSingleLineUnits: Int? = nil) {
        let characters = Array(text.filter { !$0.isNewline })
        if let split = preferredLineBreak, split > 0, split < characters.count {
            upper = String(characters.prefix(split))
            lower = String(characters.dropFirst(split))
            middle = nil
            fontSize = compact ? 12 : 13
            self.width = max(0, width)
            return
        }
        let clean = String(characters)
        let units = Self.displayUnits(text)
        let singleSize: CGFloat = compact ? 13 : 15
        let measuredSize: CGFloat = maximumSingleLineUnits == nil ? singleSize : (compact ? 12 : 13)
        let font = UIFont.systemFont(ofSize: measuredSize, weight: .semibold)
        self.width = max(0, width)
        if (maximumSingleLineUnits != nil || clean != TrainingProject.aimPoint.title),
           units.count <= (maximumSingleLineUnits ?? Int.max),
           (clean as NSString).size(withAttributes: [.font: font]).width <= self.width {
            upper = clean; lower = nil; middle = nil; fontSize = singleSize
        } else if let lines = Self.wordLines(clean, font: font) {
            upper = lines.0
            lower = lines.1
            middle = nil
            fontSize = compact ? 12 : 13
        } else {
            let count = units.count / 2
            upper = units.prefix(count).joined()
            lower = units.suffix(count).joined()
            middle = units.count.isMultiple(of: 2) ? nil : units[count]
            fontSize = compact ? 12 : 13
        }
    }
}

struct BTTablePageTitle: View {
    let text: String
    var width: CGFloat = 60
    var compact = false
    var fitsLongText = false
    var preferredLineBreak: Int?
    var maximumSingleLineUnits: Int?
    @State private var naturalWidth: CGFloat = 0

    init(_ text: String, width: CGFloat = 60, compact: Bool = false, fitsLongText: Bool = false, preferredLineBreak: Int? = nil,
         maximumSingleLineUnits: Int? = nil) {
        self.text = text; self.width = width; self.compact = compact
        self.fitsLongText = fitsLongText
        self.preferredLineBreak = preferredLineBreak
        self.maximumSingleLineUnits = maximumSingleLineUnits
    }

    var body: some View {
        let layout = BTTablePageTitleLayout(text, width: width, compact: compact, preferredLineBreak: preferredLineBreak,
            maximumSingleLineUnits: maximumSingleLineUnits)
        Group {
            if fitsLongText || (layout.lower != nil && text.contains(" ") && text.contains(where: { $0.isASCII && $0.isLetter })) {
                // Measure the actual two-row SwiftUI content, including the odd
                // middle column. Fit both rows together; never truncate either row
                // or publish the natural width back to the table's reservation.
                titleContent(layout)
                    .fixedSize()
                    .background(GeometryReader { geometry in
                        Color.clear.preference(key: TablePageTitleNaturalWidth.self, value: geometry.size.width)
                    })
                    .scaleEffect(min(1, layout.width / max(layout.width, naturalWidth, 1)))
                    .frame(width: layout.width, height: 34)
                    .onPreferenceChange(TablePageTitleNaturalWidth.self) { naturalWidth = $0 }
            } else {
                titleContent(layout).frame(width: layout.width, height: 34)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.replacingOccurrences(of: "\n", with: ""))
        .accessibilityAddTraits([.isHeader, .isStaticText])

    }

    private func titleContent(_ layout: BTTablePageTitleLayout) -> some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                Text(layout.upper).lineLimit(1)
                if let lower = layout.lower { Text(lower).lineLimit(1) }
            }
            if let middle = layout.middle { Text(middle).lineLimit(1) }
        }
        .font(compact ? .btCaption.weight(.semibold) : .btFootnote.weight(.semibold))
        .foregroundStyle(.white)
    }
}

private struct TablePageTitleNaturalWidth: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// Overlay-only annotation; it never participates in palette sizing or hit testing.
struct BTPaletteRoleNumber: View {
    let role: BTTeachingBallRole
    var body: some View {
        if role != .completed {
            Text(role == .current ? "①" : role == .next ? "②" : "③")
                .font(.btMicro).foregroundStyle(role.tint)
                .offset(x: 5, y: 5)
                .allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

private extension DailyHUDMenuItem {
    func tableTitle(_ localized: String) -> Self {
        .init(id: id, group: group, title: localized, detail: detail, segments: segments,
              selected: selected, disclosure: disclosure, disabled: disabled, action: action)
    }
}

private extension CueLanguage {
    func ghostChoiceTitle(_ choice: GhostBallStyle.Choice) -> String {
        switch choice {
        case .none: text(.tableGhostNone)
        case .ring: text(.tableGhostRing)
        case .sphere: text(.tableGhostSphere)
        }
    }

    func breakGameTitle(_ game: RackGame) -> String {
        switch game {
        case .chineseEightBall: text(.historyChineseEight)
        case .nineBall: text(.homeRunoutNine)
        case .zhuifen: text(.homeRunoutDrill).replacingOccurrences(of: "{count}", with: String(game.ballCount))
        }
    }
}
