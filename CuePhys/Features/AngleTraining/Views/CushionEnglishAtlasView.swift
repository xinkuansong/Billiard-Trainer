import SwiftUI
import SceneKit

/// Eight real side-spin cushion trajectories in the shared daily teaching shell.
struct CushionEnglishAtlasView: View {
    @Environment(\.cueLanguage) private var language
    @StateObject private var vm = CushionEnglishAtlasViewModel()

    var body: some View {
        BTTeachingTablePage(vm: vm, titleLabel: language.text(.practiceHomeRailChart), identifier: "cushionEnglishAtlas", preferencePage: .cushionEnglishAtlas,
            velocity: $vm.velocity, spinHeight: $vm.spinY,
            atlasCushions: .init(selection: vm.cushionSelection, isComputing: vm.isComputing, onSelect: vm.selectCushionCount),
            leftControlGroup: .information, layoutEditingBlocked: vm.isComputing,
            information: teachingInformation, usesStandardTitle: true,
            title: { EmptyView() },
            leftContent: { size in
                VStack(spacing: 4) {
                    VStack(spacing: 2) {
                        Text(language.text(.atlasCutShort)).font(.btCaption2).foregroundStyle(.white.opacity(0.6))
                            .lineLimit(1).minimumScaleFactor(0.8)
                            .accessibilityLabel(language.text(.dynamicCut))
                        Text(vm.selectedTargetKey == nil ? "—" : "\(Int(vm.cutAngleDegrees.rounded()))°")
                            .font(.btFootnote.weight(.medium).monospacedDigit())
                    }.accessibilityElement(children: .combine)
                        .accessibilityIdentifier("cushionEnglishAtlas.metrics")
                    CushionEnglishAtlasSpinLegend(spinY: vm.spinY, enabledTracks: vm.enabledTracks, onToggle: vm.toggleTrack)
                    Text("\(vm.enabledTracks.count)/8").font(.btCaption2)
                        .foregroundStyle(.white.opacity(0.6))
                        .accessibilityIdentifier("cushionEnglishAtlas.trackCount")
                }.frame(height: min(size.height, 320)).foregroundStyle(.white)
            }, status: { EmptyView() }, onPalettePlace: { vm.placeFromPalette($0, atWorld: $1) })
            .onChange(of: vm.velocity) { _, _ in vm.onVelocityChanged() }
            .onChange(of: vm.spinY) { _, _ in vm.onCueHeightChanged() }
            .overlay(alignment: .bottom) {
                if ProcessInfo.processInfo.arguments.contains("-w2.uiHooks") {
                    HStack {
                        Button(language.text(.sceneTipHigh)) { vm.spinY = 0.3 }
                            .buttonStyle(.plain)
                            .foregroundStyle(.tint).accessibilityIdentifier("w2.bumpCueHeight")
                        Button(language.text(.atlasHighSpeed)) { vm.velocity = 5.5 }
                            .buttonStyle(.plain)
                            .foregroundStyle(.tint).accessibilityIdentifier("w2.bumpPower")
                        Button(language.text(.atlasMinSpeed)) { vm.velocity = Double(ShotTuning.velocityRange.lowerBound) }
                            .buttonStyle(.plain)
                            .foregroundStyle(.tint).accessibilityIdentifier("w2.minimumPower")
                        Text(String(format: "%.1f", vm.lastParallelSimMs)).accessibilityIdentifier("w2.parallelSimMs")
                    }.font(.btCaption)
                }
            }
            #if DEBUG
            .overlay(alignment: .bottom) {
                if DailyLayoutProbe.enabled {
                    Color.clear.frame(width: 1, height: 1).allowsHitTesting(false)
                        .accessibilityElement().accessibilityIdentifier("cushionEnglishAtlas.layoutState")
                        .accessibilityValue(Text(verbatim: "rails=\(vm.cushionSelection.selected) maxRails=\(vm.cushionSelection.maximum) computing=\(vm.isComputing) target=\(vm.selectedTargetKey ?? "none") pocket=\(vm.selectedPocketIndex) velocity=\(vm.velocity) tracks=\(vm.enabledTracks.sorted().map(String.init).joined(separator: ",")) spinY=\(vm.spinY)"))
                }
            }
            #endif
            .background(Color.clear.accessibilityIdentifier("cushionEnglishAtlas.root"))
    }
    private var teachingInformation: [BTTeachingInformation] {
        guard let text = vm.statusText, !vm.isComputing else { return [] }
        return [.init(text: language.atlasMessage(text), identifier: "cushionEnglishAtlas.status")]
    }

}

// MARK: - Left-edge 8 mini spin pads (horizontal english)

/// 左缘竖列 8 个迷你打点盘：每档一点、与 `trackColors`/spinX 档一一对应。
/// 点落在当前高低杆的打滑弦上（高杆点偏上、弦更短）。
/// 纯左塞（index 0）在上 → 纯右塞（index 7）在下；点选开关对应色轨迹。
struct CushionEnglishAtlasSpinLegend: View {
    @Environment(\.cueLanguage) private var layoutLanguage
    let spinY: Double
    let enabledTracks: Set<Int>
    let onToggle: (Int) -> Void

    private var levels: [Float] {
        CushionEnglishAtlasGeometry.spinXLevels(spinY: Float(spinY))
    }
    private let pull = Double(CuePhysics.tipContactPullFactor)
    private let miscue = Double(CuePhysics.miscueLimitFraction)

    var body: some View {
        GeometryReader { geo in
            let count = levels.count
            let spacing: CGFloat = 2
            let rowHeight = min(32, max(16, (geo.size.height - spacing * CGFloat(count - 1)) / CGFloat(count)))
            VStack(spacing: spacing) {
                ForEach(0..<count, id: \.self) { i in
                    miniPad(index: i, size: min(28, rowHeight), rowHeight: rowHeight)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cushionEnglishAtlas.spinLegend")
        .accessibilityLabel(layoutLanguage.text(.atlasSideLegend))
    }

    private func miniPad(index: Int, size: CGFloat, rowHeight: CGFloat) -> some View {
        let sx = Double(levels[index])
        let placeX = sx / pull
        let placeY = spinY / pull
        let ballR = size / 2 - 1
        let placementLimit = miscue / pull
        // spinX 正 = 左塞 → 屏上向左（负 x）；spinY 正 = 高杆 → 屏上向上（负 y）。
        let dx = -CGFloat(placeX) * ballR
        let dy = -CGFloat(placeY) * ballR
        let enabled = enabledTracks.contains(index)
        let label = layoutLanguage.text(.layoutSidespinLevel)
            .replacingOccurrences(of: "{index}", with: String(index + 1))
        return Button {
            onToggle(index)
        } label: {
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [.white, Color(white: 0.86)],
                                         center: .init(x: 0.38, y: 0.34),
                                         startRadius: 1, endRadius: ballR * 2))
                    .overlay(Circle().stroke(.white.opacity(enabled ? 0.45 : 0.22), lineWidth: 0.8))
                Circle()
                    .stroke(.black.opacity(0.28), style: StrokeStyle(lineWidth: 0.7, dash: [2, 2]))
                    .frame(width: ballR * 2 * CGFloat(placementLimit),
                           height: ballR * 2 * CGFloat(placementLimit))
                Circle()
                    .fill(Color(uiColor: CushionEnglishAtlasGeometry.trackColor(at: index)))
                    .overlay(Circle().stroke(.white.opacity(0.85), lineWidth: 0.8))
                    .frame(width: max(size * 0.22, 4), height: max(size * 0.22, 4))
                    .offset(x: dx, y: dy)
            }
            .frame(width: size, height: size)
            .opacity(enabled ? 1 : 0.35)
            .frame(width: 44, height: rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(BTAtlasTrackButtonStyle(isSelected: enabled))
        .accessibilityIdentifier("cushionEnglishAtlas.spinLegend.\(index)")
        .accessibilityLabel(label)
        .accessibilityAddTraits(enabled ? .isSelected : [])
        .accessibilityValue(layoutLanguage.text(enabled ? .selected : .notSelected))
        .accessibilityHint(layoutLanguage.atlasPathHint(enabled: enabled, selectedCount: enabledTracks.count))
        .freeControlItem("cushion.legend.\(index)", name: layoutLanguage.text(.layoutSidespinLevel).replacingOccurrences(of: "{index}", with: String(index + 1)))
    }
}

#Preview("Light") { NavigationStack { CushionEnglishAtlasView() } }
#Preview("Dark") { NavigationStack { CushionEnglishAtlasView() }.preferredColorScheme(.dark) }
