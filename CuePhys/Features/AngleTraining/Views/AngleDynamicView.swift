import SwiftUI
import SceneKit

struct AngleDynamicView: View {
    @StateObject private var vm = AngleDynamicViewModel()
    private var is3D: Bool { vm.cameraMode == .perspective3D }

    /// 首拖提示（T-P18-51）：首次进页不知道球能拖，提示常驻到第一次拖动为止（跨启动记忆）。
    @AppStorage(PracticeStorageKey.angleDynamicHasDraggedOnce) private var hasDraggedOnce = false

    var body: some View {
        BTTeachingTablePage(vm: vm, titleLabel: "角度与瞄准", identifier: "angleDynamic", preferencePage: .angleDynamic,
            leftControlGroup: .information,
            displayMenuItems: [
                .init(id: "angleDynamic.aimLine", group: .diagram, title: "瞄准线", selected: vm.showsAimLine,
                      action: { vm.showsAimLine.toggle() }),
                .init(id: "angleDynamic.potLine", group: .diagram, title: "进球线", selected: vm.showsPotLine,
                      action: { vm.showsPotLine.toggle() }),
                .init(id: "angleDynamic.angle", group: .diagram, title: "角度", selected: vm.showsAngle,
                      action: { vm.showsAngle.toggle() }),
                .init(id: "angleDynamic.aimPipe", group: .diagram, title: "瞄准管道", selected: vm.showsAimPipe,
                      action: { vm.showsAimPipe.toggle() }),
                .init(id: "angleDynamic.potPipe", group: .diagram, title: "进球管道", selected: vm.showsPotPipe,
                      action: { vm.showsPotPipe.toggle() })
            ],
            gridControls: .init(configuration: vm.gridConfiguration, isBusy: vm.gridBusy,
                settingsBusy: vm.gridSettingsBusy,
                change: { vm.setGridConfiguration($0) }, boardReady: vm.finishGridRestoration,
                paletteCandidate: { vm.showGridCandidate(at: $0) }),
            viewModeMenuItems: [
                .init(id: "angleDynamic.multipleTargets", group: .table, title: "多目标球模式",
                      detail: vm.multipleTargetsEnabled ? "是" : "否", segments: ["是", "否"],
                      disabled: vm.gridSettingsBusy,
                      action: { vm.setMultipleTargetsEnabled(!vm.multipleTargetsEnabled) })
            ],
            information: teachingInformation, usesStandardTitle: true,
            title: { EmptyView() }, leftContent: { _ in primaryMetricChip }, status: { EmptyView() },
            onPalettePlace: { vm.placeFromPalette($0, atWorld: $1) },
            onFirstDrag: { hasDraggedOnce = true })
        #if DEBUG
        .overlay(alignment: .bottom) {
            if DailyLayoutProbe.enabled {
                Color.clear.frame(width: 1, height: 1).allowsHitTesting(false)
                    .accessibilityElement().accessibilityIdentifier("angleDynamic.gridState")
                    .accessibilityValue(Text(verbatim: gridDiagnostic))
                Color.clear.frame(width: 1, height: 1).allowsHitTesting(false)
                    .accessibilityElement().accessibilityIdentifier("angleDynamic.multiTargetState")
                    .accessibilityValue(Text(verbatim: "enabled=\(vm.multipleTargetsEnabled) selected=\(vm.selectedTargetKey ?? "none") pockets=\(vm.targetPocketIndices.sorted { $0.key < $1.key }.map { "\($0.key):\($0.value)" }.joined(separator: ",")) readings=\(vm.targetReadings.count) diagrams=\(vm.scene.additionalTargetDiagrams.count)"))
                Color.clear.frame(width: 1, height: 1).allowsHitTesting(false)
                    .accessibilityElement().accessibilityIdentifier("angleDynamic.layoutState")
                    .accessibilityValue(Text(verbatim: "target=\(vm.selectedTargetKey ?? "none") pocket=\(vm.selectedPocketIndex) aim=\(vm.showsAimLine) pot=\(vm.showsPotLine) ghost=\(vm.showsGhost3D) aimPipe=\(vm.showsAimPipe) potPipe=\(vm.showsPotPipe)"))
            }
        }
        #endif
    }

    #if DEBUG
    private var gridDiagnostic: String {
        let offGrid = vm.draggableBalls.filter { vm.activeGrid.node(at: $0.position) == nil }.count
        let grid = vm.scene.rootNode.childNode(withName: "tableGrid", recursively: false)
        return "density=\(vm.gridConfiguration.density.rawValue) snap=\(vm.gridConfiguration.snapping) visible=\(grid?.isHidden == false) lines=\(grid?.childNodes.count ?? 0) offGrid=\(offGrid) candidate=\(vm.scene.gridCandidatePosition != nil) busy=\(vm.gridBusy)"
    }
    #endif

    /// Teaching guidance remains visible for its underlying state; changing its
    /// placement must not turn first-drag guidance into a timed toast.
    private var teachingInformation: [BTTeachingInformation] {
        var items: [BTTeachingInformation] = []
        if let error = vm.gridError { items.append(.init(text: error, identifier: "angleDynamic.gridError")) }
        if let text = statusText { items.append(.init(text: text, identifier: "angleDynamic.status")) }
        return items
    }

    // MARK: - Primary metric chip (常驻：角度 / 厚度图示 / d/R / 横移 / 偏移 一排展示)

    private var primaryMetricChip: some View {
        let enabled = vm.showsFeasibleMetrics
        return VStack(spacing: 14) {
            if vm.multipleTargetsEnabled, let key = vm.selectedTargetKey, let number = PositionPlayBall.number(for: key) {
                Text("\(number)号球").font(.btCaption.weight(.semibold))
                    .accessibilityIdentifier("angleDynamic.activeTarget")
            }
            teachingReadout("切角", value: enabled ? "\(Int(vm.cutAngleDegrees.rounded()))°" : "—")
            VStack(spacing: 3) {
                ThicknessOverlapIcon(cutAngle: enabled ? vm.cutAngleDegrees : 0).frame(width: 26, height: 14)
                    .opacity(enabled ? 1 : 0)
                Text(enabled ? vm.thicknessName : "—").font(.btCaption)
            }
            teachingReadout("d/R", value: enabled ? String(format: "%.2f", vm.dOverR) : "—")
            teachingReadout("横移", value: enabled ? String(format: "%.1fmm", vm.displacementMM) : "—")
            teachingReadout("偏移", value: enabled ? String(format: "%.0f%%", vm.offsetPercent) : "—")
        }
        .foregroundStyle(.white)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("angleDynamic.metrics")
    }

    private func teachingReadout(_ label: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(label).font(.btCaption2).foregroundStyle(.white.opacity(0.6))
            Text(value).font(.btFootnote.weight(.medium).monospacedDigit()).lineLimit(1).minimumScaleFactor(0.8)
        }.accessibilityElement(children: .combine)
    }

    private var statusText: String? {
        if vm.isDragging { return nil }
        if vm.multipleTargetsEnabled {
            if vm.selectedTargetKey == nil { return "从球库添加目标球" }
            if !vm.isFeasible { return vm.infeasibleReason }
            return nil
        }
        if !hasDraggedOnce && !is3D { return "母球和目标球都可以拖动，指标实时联动" }
        if vm.selectedPocketIndex < 0 { return "点击袋口选择目标" }
        if !vm.isFeasible { return vm.infeasibleReason }
        return nil
    }

}


#Preview("Light") { NavigationStack { AngleDynamicView() } }
#Preview("Dark") { NavigationStack { AngleDynamicView() }.preferredColorScheme(.dark) }
