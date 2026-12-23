import SwiftUI
import SceneKit

struct AngleDynamicView: View {
    @Environment(\.cueLanguage) private var language
    @StateObject private var vm = AngleDynamicViewModel()
    private var is3D: Bool { vm.cameraMode == .perspective3D }

    /// 首拖提示（T-P18-51）：首次进页不知道球能拖，提示常驻到第一次拖动为止（跨启动记忆）。
    @AppStorage(PracticeStorageKey.angleDynamicHasDraggedOnce) private var hasDraggedOnce = false

    var body: some View {
        BTTeachingTablePage(vm: vm, titleLabel: language.text(.practiceHomeAngles), identifier: "angleDynamic", preferencePage: .angleDynamic,
            leftControlGroup: .information,
            displayMenuItems: [
                .init(id: "angleDynamic.aimLine", group: .diagram, title: language.text(.settingsAimLine), selected: vm.showsAimLine,
                      action: { vm.showsAimLine.toggle() }),
                .init(id: "angleDynamic.potLine", group: .diagram, title: language.text(.sceneObjectLine), selected: vm.showsPotLine,
                      action: { vm.showsPotLine.toggle() }),
                .init(id: "angleDynamic.angle", group: .diagram, title: language.text(.markerAngle), selected: vm.showsAngle,
                      action: { vm.showsAngle.toggle() }),
                .init(id: "angleDynamic.aimPipe", group: .diagram, title: language.text(.dynamicAimCorridor), selected: vm.showsAimPipe,
                      action: { vm.showsAimPipe.toggle() }),
                .init(id: "angleDynamic.potPipe", group: .diagram, title: language.text(.dynamicPotCorridor), selected: vm.showsPotPipe,
                      action: { vm.showsPotPipe.toggle() })
            ],
            gridControls: .init(configuration: vm.gridConfiguration, isBusy: vm.gridBusy,
                settingsBusy: vm.gridSettingsBusy,
                change: { vm.setGridConfiguration($0) }, boardReady: vm.finishGridRestoration,
                paletteCandidate: { vm.showGridCandidate(at: $0) }),
            viewModeMenuItems: [
                .init(id: "angleDynamic.multipleTargets", group: .table, title: language.text(.dynamicMultiple),
                      detail: language.text(vm.multipleTargetsEnabled ? .hudYes : .hudNo),
                      segments: [language.text(.hudYes), language.text(.hudNo)],
                      disabled: vm.gridSettingsBusy,
                      action: { vm.setMultipleTargetsEnabled(!vm.multipleTargetsEnabled) })
            ],
            information: teachingInformation, usesStandardTitle: true, fitsLongTitle: true,
            title: { EmptyView() }, leftContent: { size in primaryMetricChip(height: size.height) }, status: { EmptyView() },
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
        if let error = vm.gridError { items.append(.init(text: language.dynamicMessage(error), identifier: "angleDynamic.gridError")) }
        if let text = statusText { items.append(.init(text: text, identifier: "angleDynamic.status")) }
        return items
    }

    // MARK: - Primary metric chip (常驻：角度 / 厚度图示 / d/R / 横移 / 偏移 一排展示)

    private func primaryMetricChip(height: CGFloat) -> some View {
        let reading = AngleDynamicReadout(enabled: vm.showsFeasibleMetrics, angle: vm.cutAngleDegrees,
            thickness: vm.thicknessName, ratio: vm.dOverR, millimeters: vm.displacementMM, percent: vm.offsetPercent)
        return ViewThatFits(in: .vertical) {
            metricStack(reading, spacing: 14).fixedSize(horizontal: false, vertical: true)
            metricStack(reading, spacing: 4).fixedSize(horizontal: false, vertical: true)
            ScrollView(.vertical) { metricStack(reading, spacing: 4) }.scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxHeight: height)
    }

    private func metricStack(_ reading: AngleDynamicReadout, spacing: CGFloat) -> some View {
        VStack(spacing: spacing) {
            if vm.multipleTargetsEnabled, let key = vm.selectedTargetKey, let number = PositionPlayBall.number(for: key) {
                Text(language.text(.tableNumberedBall).replacingOccurrences(of: "{number}", with: String(number)))
                    .font(.btCaption.weight(.semibold)).multilineTextAlignment(.center)
                    .accessibilityIdentifier("angleDynamic.activeTarget")
            }
            teachingReadout(language.text(.dynamicCut), value: reading.cut)
            VStack(spacing: 3) {
                ThicknessOverlapIcon(cutAngle: vm.showsFeasibleMetrics ? vm.cutAngleDegrees : 0).frame(width: 26, height: 14)
                    .opacity(vm.showsFeasibleMetrics ? 1 : 0)
                    .accessibilityHidden(true)
                Text(language.dynamicThickness(reading.thickness, compact: true)).font(.btCaption)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(language.dynamicThickness(reading.thickness))
            }
            teachingReadout("d/R", value: reading.ratio, spoken: .dynamicRatioAX)
            teachingReadout(language.text(.dynamicShift), value: reading.distance, spoken: .dynamicShiftAX)
            teachingReadout(language.text(.dynamicOffset), value: reading.offset, spoken: .dynamicOffsetAX)
        }
        .foregroundStyle(.white)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("angleDynamic.metrics")
    }

    private func teachingReadout(_ label: String, value: String, spoken: CueLanguage.Key? = nil) -> some View {
        VStack(spacing: 2) {
            Text(label).font(.btCaption2).foregroundStyle(.white.opacity(0.6))
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(spoken.map { language.text($0) } ?? label)
            Text(value).font(.btFootnote.weight(.medium).monospacedDigit()).lineLimit(1).minimumScaleFactor(0.8)
        }.accessibilityElement(children: .combine)
    }

    private var statusText: String? {
        if vm.isDragging { return nil }
        if vm.multipleTargetsEnabled {
            if vm.selectedTargetKey == nil { return language.text(.toleranceAdd) }
            if !vm.isFeasible { return language.dynamicMessage(vm.infeasibleReason) }
            return nil
        }
        if !hasDraggedOnce && !is3D { return language.text(.dynamicDragHint) }
        if vm.selectedPocketIndex < 0 { return language.text(.toleranceChoose) }
        if !vm.isFeasible { return language.dynamicMessage(vm.infeasibleReason) }
        return nil
    }

}


/// Formats the four existing VM values independently. None is derived from rounded HUD text.
struct AngleDynamicReadout: Equatable {
    let cut, thickness, ratio, distance, offset: String

    init(enabled: Bool, angle: Double, thickness: String, ratio: Double, millimeters: Double, percent: Double) {
        cut = enabled ? "\(Int(angle.rounded()))°" : "—"
        self.thickness = enabled ? thickness : "—"
        self.ratio = enabled ? String(format: "%.2f", ratio) : "—"
        distance = enabled ? String(format: "%.1fmm", millimeters) : "—"
        offset = enabled ? String(format: "%.0f%%", percent) : "—"
    }
}

extension CueLanguage {
    func dynamicThickness(_ original: String, compact: Bool = false) -> String {
        guard let thickness = AngleSceneCalculator.namedBallThickness(name: original) else { return original }
        if compact && self == .english {
            switch thickness {
            case AngleSceneCalculator.threeQuarterBall: return text(.dynamicThreeQuarter)
            case AngleSceneCalculator.halfBall: return text(.dynamicHalf)
            case AngleSceneCalculator.quarterBall: return text(.dynamicQuarter)
            case AngleSceneCalculator.thinBall: return text(.dynamicThin)
            default: break
            }
        }
        return thickness.displayName(in: self)
    }

    func dynamicMessage(_ raw: String) -> String {
        guard self != .simplified else { return raw }
        switch raw {
        case "切角过大，该角度不可进球": return text(.multiCut)
        case "库边阻挡，无法直接瞄准该袋": return text(.dynamicRailBlocked)
        case "白球遮挡进球路线": return text(.multiCueInWay)
        case "有球遮挡进球路线": return text(.dynamicBallBlocked)
        case "附近没有可用网格点，请先移开其它球。": return text(.dynamicGridNearby)
        case "可用网格点不足，球形保持不变。": return text(.dynamicGridFull)
        case "暂时无法生成合法网格球形。": return text(.dynamicGridGenerate)
        case "暂时无法分配合法网格点，设置和球形保持不变。": return text(.dynamicGridAssign)
        case "球形暂时无法吸附，已保留原位并关闭吸附。": return text(.dynamicGridSnap)
        default: return raw
        }
    }
}

#Preview("Light") { NavigationStack { AngleDynamicView() } }
#Preview("Dark") { NavigationStack { AngleDynamicView() }.preferredColorScheme(.dark) }
