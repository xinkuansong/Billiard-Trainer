import SwiftUI
import SceneKit

struct CustomFormationPracticeView: View {
    @Environment(\.cueLanguage) private var language
    @EnvironmentObject private var authState: AuthState
    @StateObject private var library: CustomFormationLibrary
    @State private var active: CustomFormationSession?
    @State private var renaming: CustomFormationTemplate?
    @State private var renameText = ""
    @State private var deleting: CustomFormationTemplate?
    @Environment(\.dismiss) private var dismiss

    init(ownerKey: String) {
        _library = StateObject(wrappedValue: CustomFormationLibrary(ownerKey: ownerKey))
    }

    var body: some View {
        Group {
            if let active {
                let destination = $active
                CustomFormationTableView(session: active, library: library,
                    onDismiss: { destination.wrappedValue = nil }).id(active.id)
            } else {
                selectionBody
            }
        }
    }

    // As with the other practice pages, selection and table share one navigation
    // destination. An extra isPresented push here loops during iOS 17 layout.
    private var selectionBody: some View {
        List {
            Section(language.text(.formationBuiltIn)) {
                ForEach(BuiltInCustomFormations.templates) { template in
                    HStack {
                        Button { library.select(template.id) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: Spacing.xs) {
                                    Text(language.formationName(template.id, raw: template.name)).foregroundStyle(.primary)
                                    Text(language.objectBallCount(template.ballKeys.count)).font(.footnote).foregroundStyle(.secondary)
                                }
                                Spacer()
                                BTSelectionIndicator(isSelected: library.selectedID == template.id)
                            }.contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("formation.builtin.\(template.id)")
                        .accessibilityValue(library.selectedID == template.id ? language.text(.selected) : language.text(.notSelected))
                        Menu {
                            Button(language.text(.formationCopyMine), systemImage: "doc.on.doc") { library.save(template.copiedForMenu(in: language)) }
                                .disabled(library.failedToLoad)
                        } label: {
                            Image(systemName: "ellipsis.circle").frame(width: 44, height: 44)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.tint)
                        .accessibilityLabel(language.text(.formationActions).replacingOccurrences(of: "{name}", with: language.formationName(template.id, raw: template.name)))
                        .accessibilityIdentifier("formation.templateMenu.\(template.id)")
                    }
                }
            }
            Section(language.text(.formationTemplates)) {
                if library.failedToLoad {
                    Button(language.text(.formationReload)) { library.reload() }
                } else if library.templates.isEmpty {
                    Text(language.text(.formationEmpty)).foregroundStyle(.secondary)
                }
                ForEach(library.templates) { template in
                    HStack {
                        Button { library.select(template.id) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: Spacing.xs) {
                                    Text(language.formationName(template.id, raw: template.name)).foregroundStyle(.primary)
                                    Text(template.practiceIssue.map { language.text(.formationEditFirst).replacingOccurrences(of: "{issue}", with: language.formationNotice($0)) } ?? language.objectBallCount(template.ballKeys.count)).font(.footnote).foregroundStyle(.secondary)
                                    Text(language.formationNotice(library.syncLabel(for: template.id, enabled: authState.cloudSyncEnabled)))
                                        .font(.btCaption).foregroundStyle(.btTextSecondary)
                                        .accessibilityIdentifier("formation.sync.\(template.id)")
                                }
                                Spacer()
                                BTSelectionIndicator(isSelected: library.selectedID == template.id)
                            }.contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("formation.template.\(template.id)")
                        .accessibilityValue(library.selectedID == template.id ? language.text(.selected) : language.text(.notSelected))
                        BTCompactMenu {
                            BTCompactMenuAction(language.text(.summaryEdit), systemImage: "pencil") { openEditor(template) }
                            BTCompactMenuAction(language.text(.formationDuplicate), systemImage: "doc.on.doc") { library.save(template.copiedForMenu(in: language)) }
                            BTCompactMenuAction(language.text(.formationRename), systemImage: "character.cursor.ibeam") { renameText = template.name; renaming = template }
                            BTCompactMenuAction(language.text(.layoutDelete), systemImage: "trash", role: .destructive) { deleting = template }
                        } label: {
                            Image(systemName: "ellipsis.circle").frame(width: 44, height: 44)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.tint)
                        .accessibilityLabel(language.text(.formationActions).replacingOccurrences(of: "{name}", with: language.formationName(template.id, raw: template.name)))
                        .accessibilityIdentifier("formation.templateMenu.\(template.id)")
                    }
                }
            }
            if let notice = library.archive.notice {
                Section { BTTrainingSettingsNote(language.formationNotice(notice)).font(.btFootnote).foregroundStyle(.btTextSecondary) }
            }
            Section(language.text(.formationManage)) {
                Button(language.text(.formationCreate), systemImage: "plus") { openEditor(nil) }
                    .disabled(library.failedToLoad).accessibilityIdentifier("formation.new")
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .formationStoreChanged)) { _ in library.reload() }
        .onAppear { library.reload() }
        .navigationTitle(language.text(.libraryLayout))
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(language.text(.libraryLayout)).font(.btHeadline).foregroundStyle(.btPrimary)
                    .accessibilityAddTraits(.isHeader)
            }
            ToolbarItem(placement: .topBarLeading) { Button(language.text(.back)) { dismiss() } }
            ToolbarItem(placement: .topBarTrailing) {
                Button(language.text(.practiceStart)) {
                    if let template = library.selected, template.practiceIssue == nil { active = library.practiceSession(for: template) }
                }
                .fontWeight(.semibold).disabled(library.selected == nil || library.selected?.practiceIssue != nil)
                .accessibilityIdentifier("formation.start")
            }
        }
        .alert(language.text(.formationRenameTitle), isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField(language.text(.layoutName), text: $renameText)
            Button(language.text(.layoutSave)) { if let renaming { library.rename(renaming, name: renameText) }; renaming = nil }
                .disabled(renameText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button(language.text(.layoutCancel), role: .cancel) { renaming = nil }
        }
        .alert(language.text(.layoutDeleteQuestion), isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }), presenting: deleting) { template in
            Button(language.text(.formationDelete), role: .destructive) { library.delete(template.id); deleting = nil }
            Button(language.text(.layoutCancel), role: .cancel) { deleting = nil }
        } message: { template in
            Text(language.text(.formationDeleteBody).replacingOccurrences(of: "{name}", with: template.name))
        }
        .alert(language.text(.formationIncomplete), isPresented: Binding(get: { library.error != nil }, set: { if !$0 { library.error = nil } })) {
            Button(language.text(.summaryDismiss), role: .cancel) { library.error = nil }
        } message: { Text(language.formationNotice(library.error ?? "")) }
    }
    private func openEditor(_ template: CustomFormationTemplate?) {
        // The placement action opens the same editable top-down surface as the composer.
        TablePreferencesStore.shared.apply(.view3D, value: 0, to: .customFormationEditor)
        let editor = CustomFormationSession(template: template, editing: true)
        if template == nil { editor.name = language.text(.formationUntitled) }
        active = editor
    }
}

private struct CustomFormationTableView: View {
    @Environment(\.cueLanguage) private var language
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject var session: CustomFormationSession
    @ObservedObject var library: CustomFormationLibrary
    // The navigation owner clears the destination. Reading DismissAction here
    // repeatedly invalidates this observed destination during iOS 17 pushes.
    let onDismiss: () -> Void
    @State private var saveError: String?
    @State private var confirmsProgressExit = false

    var body: some View {
        FreePlayView(editorModel: session.vm, editor: .init(
            title: language.formationName(session.startTemplateID, raw: session.name), isTryout: false,
            loadsDefaultLayout: false, setup: session.setup, onInteraction: {}, onRearrange: session.reset,
            menuItems: menuItems, overlay: AnyView(CustomFormationNotice(session: session)),
            formation: session, onBack: requestBack,
            cameraPolicy: session.isTemplateEditor ? .legacy : .p01Replayable))
        .onChange(of: scenePhase) { _, phase in if phase != .active { session.saveProgress() } }
        .onDisappear { session.finishPractice() }
        .overlay {
            if let error=session.progressSaveError {
                BTDecisionPanel {
                    Text(language.formationNotice(error)).accessibilityIdentifier("formation.progressSaveIssue")
                    Button(language.text(.layoutRetrySave)) { session.saveProgress() }
                        .buttonStyle(BTDecisionActionStyle(isPrimary:true))
                    Button(language.text(.back)) { confirmsProgressExit=true }.buttonStyle(BTDecisionActionStyle())
                        .accessibilityIdentifier("formation.progressExit")
                }
            }
        }
        .confirmationDialog(language.text(.formationLeaveUnsaved),isPresented:$confirmsProgressExit,titleVisibility:.visible) {
            Button(language.text(.back),role:.destructive) { onDismiss() }
            Button(language.text(.multiHandleIssue),role:.cancel) {}
        }
        .alert(language.text(.layoutSaveTemplate), isPresented: $session.showSave) {
            TextField(language.text(.layoutName), text: $session.name).accessibilityIdentifier("formation.name")
            Button(language.text(.layoutSave)) { save() }.disabled(session.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityIdentifier("formation.save.confirm")
            Button(language.text(.layoutCancel), role: .cancel) {}
        }
        .alert(language.text(.summaryNotSaved), isPresented: Binding(get: { saveError != nil }, set: { if !$0 { saveError = nil } })) {
            Button(language.text(.summaryDismiss), role: .cancel) { saveError = nil }
        } message: { Text(language.formationNotice(saveError ?? "")) }
        .confirmationDialog(language.text(.formationNotSaved), isPresented: $session.showExit, titleVisibility: .visible) {
            Button(language.text(.formationSaveBack)) { session.showSave = true }.disabled(!session.canSave)
            Button(language.text(.formationDiscard), role: .destructive) { onDismiss() }
            Button(language.text(.formationKeepEditing), role: .cancel) {}
        }
        .confirmationDialog(language.text(.formationClearAll), isPresented: $session.showClear, titleVisibility: .visible) {
            Button(language.text(.hudClearObjects), role: .destructive) { session.clearTargets() }
            Button(language.text(.layoutCancel), role: .cancel) {}
        }
        .overlay {
            if session.showRestart {
                GeometryReader { geometry in
                    ZStack {
                        Color.black.opacity(0.2).contentShape(Rectangle()).onTapGesture {}
                        DailyConfirmationCard(title: language.text(.formationResetQuestion),
                            availableHeight: geometry.size.height - 32, availableWidth: geometry.size.width - 32,
                            firstTitle: language.text(.layoutRestart), secondTitle: language.text(.layoutCancel), firstID: "formation.restart.confirm", secondID: "formation.restart.cancel",
                            first: { session.reset(); session.showRestart = false }, second: { session.showRestart = false })
                    }
                }
            }
        }
    }

    private func requestBack() {
        if session.isTemplateEditor && (session.hasEdits || session.original == nil) { session.showExit = true }
        else if session.finishPractice() { onDismiss() }
    }

    private func save() {
        do {
            let template = try session.templateForSaving()
            if library.save(template, basedOn: template.id == session.original?.id ? session.original : nil) {
                if session.isTemplateEditor { onDismiss() }
                else { session.notice = "已另存为模板" }
            } else { saveError = library.error; library.error = nil }
        } catch {
            PracticeRecoveryDiagnostics.record(error,stage:"formation.templateSave")
            saveError="未能保存模板，请检查球形后重试。"
        }
    }

    private var menuItems: [DailyHUDMenuItem] {
        if !session.isTemplateEditor {
            return [
                .init(id: "formation.practice", title: language.text(.practice)),
                .init(id: "formation.playback", group: .practice, title: language.text(.replay), disabled: session.busy || !session.vm.canPlayback || session.vm.temporaryTopDownActive,
                    action: { session.vm.cancelPowerRelease(); session.vm.replayLastShot() }),
                .init(id: "formation.save", group: .formation, title: language.text(.formationSaveBoard), disabled: !session.canSave,
                    action: { session.saveAsNew = true; session.showSave = true })
            ]
        }
        var items: [DailyHUDMenuItem] = [.init(id: "formation.heading", title: session.isTemplateEditor ? language.text(.formationTemplate) : language.text(.practice))]
        if session.trialBoard != nil {
            items += [
                .init(id: "formation.returnDraft", group: .formation, title: language.text(.formationBackToSetup), disabled: session.busy, action: { session.resumeArrangement() }),
                .init(id: "formation.adoptTrial", group: .formation, title: language.text(.formationAdopt), disabled: session.busy, action: { session.resumeArrangement(adoptTrial: true) })]
        } else {
            items.append(.init(id: "formation.save", group: .formation, title: session.isTemplateEditor ? language.text(.layoutSaveTemplate) : language.text(.formationSaveBoard),
                disabled: !session.canSave, action: { session.saveAsNew = !session.isTemplateEditor; session.showSave = true }))
            if session.isTemplateEditor && session.original != nil {
                items.append(.init(id: "formation.saveCopy", group: .formation, title: language.text(.formationSaveCopy), disabled: !session.canSave,
                    action: { session.saveAsNew = true; session.showSave = true }))
            }
        }
        items += [
            .init(id: "formation.arrange", group: .formation, title: session.toolsActive ? language.text(.formationFinish) : language.text(.formationTools), disabled: session.busy,
                  action: { if session.toolsActive { session.clearTools(); session.toolsActive = false } else { session.resumeArrangement() } }),
            .init(id: "formation.line", group: .formation, title: session.guide.phase == .off ? language.text(.formationLineTool) : language.text(.formationClearGuide), disabled: session.busy,
                  action: { if session.guide.phase == .off { session.startLine() } else { session.guide.clear(scene: session.vm.scene) } }),
            .init(id: "formation.cue", group: .formation, title: language.text(.layoutReturnCueBall), disabled: session.busy, action: { session.place(PositionPlayBall.cueKey, world: nil) }),
            .init(id: "formation.clear", group: .formation, title: language.text(.hudClearObjects), disabled: session.busy, action: { session.showClear = true })]
        if !session.isTemplateEditor {
            items.append(.init(id: "formation.settings", group: .practice, title: language.text(.templateSettings), disclosure: true, disabled: session.busy, action: { onDismiss() }))
        }
        return items
    }
}

struct CustomFormationNotice: View {
    @Environment(\.cueLanguage) private var language
    @ObservedObject var session: CustomFormationSession
    var body: some View {
        VStack(spacing: Spacing.xs) {
            if let text = session.isTemplateEditor ? session.editHint : (session.guide.hint ?? (session.swapMode ? "点选目标球，与母球交换位置" : session.notice)) {
                BTNoticeContent(message: .init(language.formationNotice(text), tone: .info), compact: true, textOnly: true)
                    .accessibilityIdentifier("formation.notice")
            }
            if !session.isTemplateEditor && session.guide.isPicking {
                HStack(spacing: Spacing.sm) {
                    Button(language.text(.formationConfirm)) { session.confirmLine() }.disabled(!session.guide.hasCurrentPoint)
                        .accessibilityIdentifier("formation.line.confirm")
                    Button(language.text(.layoutCancel)) { session.guide.clear(scene: session.vm.scene) }
                        .accessibilityIdentifier("formation.line.cancel")
                }.buttonStyle(BTAdaptiveToolActionStyle())
            }
        }.fixedSize(horizontal: false, vertical: true)
    }
}

struct CustomFormationToolEntry: View {
    @Environment(\.cueLanguage) private var language
    @ObservedObject var session: CustomFormationSession
    let diameter: CGFloat
    var body: some View {
        Button { session.showRestart = true } label: { label("arrow.clockwise", title: language.text(.layoutRestart)) }
            .buttonStyle(BTHUDPressStyle())
            .disabled(session.busy)
            .accessibilityIdentifier("formation.restart")
            .freeControlItem("formation.restart", key: .layoutRestart)
    }
    private func label(_ symbol: String, title: String) -> some View {
        VStack(spacing: 2) {
            Image(systemName: symbol).font(.title2).btHUDActionContent()
                .frame(width: diameter, height: diameter)
                .background { BTHUDControlBackground(shape: Circle()) }
            Text(title).font(.btMicro).foregroundStyle(.white)
        }
    }
}

struct FormationEditorLeft: View {
    @Environment(\.cueLanguage) private var language
    @ObservedObject var session: CustomFormationSession
    var body: some View {
        VStack(spacing: Spacing.xs) {
            ForEach(FormationEditTool.allCases, id: \.self) { tool in
                BTHUDCompactAction(title: language.text(tool == .line ? .formationShortLine : (tool == .distance ? .formationShortDistance : .formationShortAngle)),
                    symbol: tool == .line ? "line.diagonal" : tool == .distance ? "ruler" : "angle",
                    selected: session.editTool == tool) { session.beginTool(tool) }
                    .accessibilityLabel(language.text(tool == .line ? .layoutDrawLine : (tool == .distance ? .layoutMeasureDistance : .layoutMeasureAngle)))
                    .accessibilityIdentifier("formation.tool.\(tool)")
                    .freeControlItem("formation.tool.\(tool)",
                                     key: tool == .line ? .layoutDrawLine : (tool == .distance ? .layoutMeasureDistance : .layoutMeasureAngle))
            }
            Spacer(minLength: Spacing.xs)
            action(language.text(.layoutUndo), icon: "arrow.uturn.backward", id: "undo", disabled: session.undoStack.isEmpty, run: session.undoEdit)
            action(language.text(.layoutRedo), icon: "arrow.uturn.forward", id: "redo", disabled: session.redoStack.isEmpty, run: session.redoEdit)
        }
        .padding(.vertical, Spacing.xs)
        .accessibilityElement(children: .contain)
        .foregroundStyle(.btText).buttonStyle(BTHUDPressStyle())
    }
    private func action(_ title: String, icon: String, id: String, disabled: Bool, run: @escaping () -> Void) -> some View {
        BTHUDCompactAction(title: title, symbol: icon, action: run)
            .disabled(disabled).accessibilityIdentifier("formation.edit.\(id)")
            .freeControlItem("formation.edit.\(id)", key: id == "undo" ? .layoutUndo : .layoutRedo)
    }
}

struct FormationEditorRight: View {
    @Environment(\.cueLanguage) private var language
    @ObservedObject var session: CustomFormationSession
    var projector: TableProjector? = nil
    var body: some View {
        VStack(spacing: Spacing.xs) {
            if session.editTool == .distance || session.editTool == .angle {
                readout(session.editTool == .distance ? language.text(.formationDistanceCM) : language.text(.formationAngleDeg), value: number(session.measurementValue), id: "measurement")
            } else if session.selectedLine != nil {
                readout(language.text(.formationBallCount), value: String(session.lineBallCount), id: "count")
                readout(language.text(.formationGapCM), value: number(session.lineSpacingCM), id: "spacing")
                readout(language.text(.formationLengthCM), value: number(session.lineLengthCM), id: "length")
            }
            Spacer(minLength: Spacing.xs)
            if session.editTool == .distance || session.editTool == .angle {
                operation(language.text(.formationClear), key: .layoutClearMeasurement, id: "clearMeasure", enabled: !session.measurement.isEmpty, run: session.clearMeasurement)
                operation(language.text(.layoutFinish), key: .layoutFinish, id: "finish", run: session.cancelTool)
            } else if session.editTool == .line {
                operation(language.text(.layoutFinish), key: .layoutFinish, id: "finish", run: session.cancelTool)
            } else {
                if session.selectedLine != nil {
                    operation(shortSortTitle, key: sortName, id: "sort", enabled: session.lineBallCount > 1) {
                        guard let line = session.selectedLine,
                              let a = session.drawing.vertex(line.start,y:session.vm.scene.surfaceY + BallPhysics.radius),
                              let b = session.drawing.vertex(line.end,y:session.vm.scene.surfaceY + BallPhysics.radius),
                              let start = projector?.project?(a), let end = projector?.project?(b) else { return }
                        session.sortSelectedLine(startPrecedesEnd:FormationGeometry.startPrecedesEnd(start,end))
                    }
                    .accessibilityLabel(language.text(.formationSortTitle))
                    .accessibilityValue(language.text(sortName == .layoutSort ? .formationOriginal : sortName))
                    .accessibilityHint(language.text(.formationSortHint))
                }
                if let key = session.focusKey, !PositionPlayBall.isCue(key) {
                    operation(language.text(.formationDeleteBall), key: .layoutDeleteBall, id: "delete") { session.remove(key, permanently: true) }
                } else if session.selectedLine != nil {
                    operation(language.text(.formationDeleteLine), key: .layoutDeleteLine, id: "deleteLine", run: session.deleteSelectedLine)
                }
                operation(language.text(.layoutSave), key: .layoutSave, id: "save", enabled: session.canSave) { session.showSave = true }
            }
        }
        .padding(.vertical, Spacing.xs)
        .accessibilityElement(children: .contain)
        .foregroundStyle(.btText).buttonStyle(BTHUDPressStyle())
    }
    private func number(_ value: Double?) -> String {
        value.map { $0.formatted(.number.grouping(.never).precision(.fractionLength(1))) } ?? "—"
    }
    private func readout(_ title: String, value: String, id: String) -> some View {
        VStack(spacing: 2) {
            Text(title).font(HUDStyle.labelFont).foregroundStyle(HUDStyle.labelColor).lineLimit(1)
            BTReadout(value: value, emphasis: id == "measurement" ? .measured : .adjustable).lineLimit(1)
        }.frame(width: 56, height: 44)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title).accessibilityValue(value)
            .accessibilityIdentifier("formation.parameter." + id)
    }
    private var shortSortTitle: String {
        switch sortName {
        case .layoutSortLeftRight: language.text(.formationLeftRight)
        case .layoutSortRightLeft: language.text(.formationRightLeft)
        default: language.text(.layoutSort)
        }
    }
    private var sortName: CueLanguage.Key {
        guard let id = session.selectedLineID, let sort = session.lineSorts[id] else { return .layoutSort }
        return sort.reversed ? .layoutSortRightLeft : .layoutSortLeftRight
    }

    private func operation(_ title: String, key: CueLanguage.Key, id: String, enabled: Bool = true, run: @escaping () -> Void) -> some View {
        BTTextActionButton(title: title, role: id == "delete" || id == "deleteLine" ? .destructive : (id == "save" ? .primary : .plain),
                           isDisabled: !enabled, height: 44, action: run)
            .fixedSize().frame(width: 56, height: 44)
            .accessibilityLabel(language.text(key))
            .accessibilityIdentifier("formation.edit." + id)
            .freeControlItem("formation.edit." + id, key: key)
    }
}
#Preview("Editor Light") { FormationEditorLeft(session: .init(template: nil, editing: true)).frame(width: 60, height: 300) }
#Preview("Editor Dark") { FormationEditorRight(session: .init(template: nil, editing: true)).frame(width: 60, height: 300).preferredColorScheme(.dark) }

/// Screen-space text stays readable at every table scale; geometry remains on the X/Z plane.
struct FormationMeasurementOverlay: View {
    @ObservedObject var session: CustomFormationSession
    let projector: TableProjector
    @State private var labelSize: CGSize = .zero
    var body: some View {
        // Camera zoom/pan happens in SceneKit without publishing a new measurement.
        TimelineView(.animation(minimumInterval: 1.0/30, paused: session.measurementValue == nil)) { _ in
            // Project on every timeline tick, before GeometryReader. Capturing only
            // the stable projector/session in its closure leaves the layout cached.
            let projected = session.measurementLabelPoint.flatMap { projector.project?($0) }
            GeometryReader { geometry in
                if let point = projected, let value = session.measurementValue {
                    let label = value.formatted(.number.grouping(.never).precision(.fractionLength(1))) + (session.editTool == .distance ? " cm" : "°")
                    Text(label).font(.btCaption).monospacedDigit().fontWeight(.semibold)
                        .foregroundStyle(Color(session.measurementAnnotationColor))
                        .fixedSize()
                        .background {
                            GeometryReader { measured in
                                Color.clear.onAppear { labelSize = measured.size }
                                    .onChange(of: measured.size) { _, size in labelSize = size }
                            }
                        }
                        .position(labelPosition(point,in:geometry.size))
                        .accessibilityIdentifier("formation.measurement.label")
                }
            }
        }.allowsHitTesting(false)
    }
    private func labelPosition(_ point: CGPoint, in size: CGSize) -> CGPoint {
        var centre = point
        if session.editTool == .angle, session.measurement.count == 3,
           let vertex = projector.project?(session.measurement[1]) {
            let dx = point.x-vertex.x, dy = point.y-vertex.y, radius = hypot(dx,dy)
            if radius > 0.1 {
                // The whole measured label rectangle clears the arc, including compact screens.
                let clearance = hypot(labelSize.width,labelSize.height)/2 + Spacing.xs
                centre.x += dx/radius*clearance; centre.y += dy/radius*clearance
            } else { centre.y -= labelSize.height/2 + Spacing.xs }
        } else { centre.y -= labelSize.height/2 + Spacing.xs }
        let marginX = labelSize.width/2 + Spacing.xs, marginY = labelSize.height/2 + Spacing.xs
        return CGPoint(x:min(max(centre.x,marginX),max(marginX,size.width-marginX)),
                       y:min(max(centre.y,marginY),max(marginY,size.height-marginY)))
    }
}

extension CustomFormationTemplate {
    /// A new name is generated only for the two explicit copy commands. Existing copies
    /// and sync conflicts keep their saved names even when the display language changes.
    func copiedForMenu(in language: CueLanguage) -> Self {
        var copy = copied()
        guard language != .simplified else { return copy }
        let isBuiltIn = BuiltInCustomFormations.templates.contains { $0.id == id && $0.name == name }
        let base = isBuiltIn ? language.formationName(id, raw: name) : name
        // The original three-scalar suffix fits through 117. Never shorten a user's name
        // or allow an over-limit copy that the original command would reject.
        if language == .english, (116...117).contains(base.unicodeScalars.count) {
            copy.name = base + " ⧉"
        } else {
            copy.name = language.text(.formationCopyName).replacingOccurrences(of: "{name}", with: base)
        }
        return copy
    }
}

extension CueLanguage {
    func formationName(_ id: UUID?, raw: String) -> String {
        if id == BuiltInCustomFormations.fourFourFourThreeID { return text(.formationFour) }
        if id == BuiltInCustomFormations.lShapeID { return text(.formationL) }
        return raw
    }

    func objectBallCount(_ count: Int) -> String {
        countText(count == 1 ? .formationOne : .formationMany, count)
    }

    /// Only app-authored validation and sync labels. Never feed template names through this map.
    func formationNotice(_ raw: String) -> String {
        switch raw {
        case "最多15颗目标球（母球另计）": return text(.formationLimit)
        case "目标球只能使用1至15号球": return text(.formationRange)
        case "每个球号只能有一颗": return text(.formationUnique)
        case "练习进度无法读取，原文件已保留": return text(.formationProgressRead)
        case "练习进度与球形不符": return text(.formationProgressMismatch)
        case "模板版本暂不支持，原文件已保留": return text(.formationUnsupportedVersion)
        case "模板数据重复或游标无效，原文件已保留": return text(.formationInvalidArchive)
        case "模板同步记录缺失，原文件已保留": return text(.formationMissingSync)
        case "模板同步记录无效，原文件已保留": return text(.formationInvalidSync)
        case "待同步操作无效，原文件已保留": return text(.formationInvalidPending)
        case "其他设备也修改或删除了此球形，已将当前修改保留为副本": return text(.formationChangedElsewhere)
        case "原球形已删除，当前修改已保存为副本": return text(.formationDeletedElsewhere)
        case "其他设备也修改了此球形，已保留两个版本": return text(.formationBothVersions)
        case "其他设备已更新此球形，如需删除请再次操作": return text(.formationRetryDelete)
        case "模板名称最多120字": return text(.formationNameLimit)
        case "同步球形超过旧版25颗目标球上限": return text(.formationLegacyLimit)
        case "最多256条辅助线和512个端点": return text(.formationGuideLimit)
        case "球形数据超过256KB": return text(.formationDataLimit)
        case "请填写模板名称": return text(.formationNeedName)
        case "模板需要一颗母球和至少一颗目标球": return text(.formationNeedBalls)
        case "球位超出台面，请重新摆放": return text(.formationOutside)
        case "辅助线数据无效，原模板已保留": return text(.formationInvalidLines)
        case "请检查目标球的球号": return text(.formationCheckNumbers)
        case "未能读取球形模板，请重试。": return text(.formationRead)
        case "请先重新读取模板，避免覆盖原文件": return text(.formationReloadFirst)
        case "未能保存球形模板，请重试。": return text(.formationWrite)
        case "请先复制内置球形再修改": return text(.formationCopyFirst)
        case "未能打开这个球形，请重试。": return text(.formationOpen)
        case "已保存到本机": return text(.formationLocal)
        case "同步未完成，本机模板已保留": return text(.formationSyncFailed)
        case "已保存到本机，待同步": return text(.formationPending)
        case "已同步": return text(.formationSynced)
        case "练习进度未能保存，请重试。": return text(.spatialProgressFailed)
        case "已另存为模板": return text(.formationSavedCopy)
        case "未能保存模板，请检查球形后重试。": return text(.formationCheckLayout)
        case "点选目标球，与母球交换位置": return text(.formationSwap)
        case "此处放不下，请移到台内空位": return text(.formationPlaceInside)
        case "线上空间不足或与其他球重叠，请调整端点": return text(.formationLineOverlap)
        case "点起点，可连接已有端点": return text(.formationLineStart)
        case "点终点": return text(.formationLineEnd)
        case "点第一点": return text(.formationPointOne)
        case "点第二点": return text(.formationPointTwo)
        case "点角顶点": return text(.formationVertex)
        case "点第三点": return text(.formationPointThree)
        case "这两个端点已有连线": return text(.formationConnected)
        case "台面没有可用空位": return text(.formationFull)
        case "线段空间不足，请调整端点": return text(.formationShortSegment)
        case "球位重叠，请调整端点或放球位置": return text(.formationOverlapLine)
        case "球位重叠，请调整位置": return text(.formationOverlap)
        case "球位重叠或线段过短，请调整端点": return text(.formationTooClose)
        case "移除后球位重叠，请先调整辅助线": return text(.formationRemoveOverlap)
        case "点按球桌选起点": return text(.formationGuideStart)
        case "可拖动微调起点": return text(.formationGuideDrag)
        case "点按球桌选终点": return text(.formationGuideEnd)
        case "±10° 自动吸附水平/垂直": return text(.formationGuideSnap)
        default: return raw
        }
    }
}
