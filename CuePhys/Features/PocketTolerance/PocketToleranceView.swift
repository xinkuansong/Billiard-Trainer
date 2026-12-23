import SwiftUI

struct PocketToleranceView: View {
    @Environment(\.cueLanguage) private var language
    @StateObject private var vm = PocketToleranceViewModel()
    @State private var orientation = PocketDisplay.Orientation(portrait: false)

    var body: some View {
        BTTeachingTablePage(vm: vm, titleLabel: language.text(.practiceHomeTolerance), identifier: "pocketTolerance", preferencePage: .pocketTolerance,
            leftControlGroup: .information,
            information: vm.message.isEmpty ? [] : [.init(text: language.toleranceMessage(vm.message), identifier: "pocketTolerance.status")],
            usesStandardTitle: true, fitsLongTitle: true,
            objectObservationOnly: true, onPaletteTap: vm.paletteTapped,
            onPocketOrientationChange: { orientation = $0 },
            title: { EmptyView() }, leftContent: { _ in metrics }, status: { EmptyView() },
            onPalettePlace: { vm.placeFromPalette($0, atWorld: $1) })
        #if DEBUG
        .overlay(alignment: .bottom) {
            if ProcessInfo.processInfo.arguments.contains("-pocketTolerance.probe") {
                Color.clear.frame(width: 1, height: 1).allowsHitTesting(false)
                    .accessibilityElement().accessibilityIdentifier("pocketTolerance.probe")
                    .accessibilityValue("t=\(vm.selectedTargetKey ?? "none") p=\(vm.selectedPocketIndex) c=\(vm.onTableKeys.count) e=\(vm.boundaryCount) m=\(vm.centerLineCount) d=\(vm.standardPipeCount)")
            }
        }
        #endif
    }
    private var metrics: some View {
        VStack(spacing: 14) {
            readout(language.text(.tableObjectBall), value: vm.selectedTargetKey.flatMap { PositionPlayBall.number(for: $0) }.map { language.text(.toleranceBall).replacingOccurrences(of: "{number}", with: String($0)) } ?? "—", id: "ball")
            readout(language.text(.tolerancePocket),
                    value: PocketDisplay.name(index: vm.selectedPocketIndex, orientation: orientation, language: language),
                    id: "pocket", compact: language.tolerancePocket(index: vm.selectedPocketIndex, orientation: orientation))
            readout(language.text(.toleranceMargin), value: vm.angleText, id: "angle")
        }.foregroundStyle(.white)
    }
    private func readout(_ label: String, value: String, id: String, compact: String? = nil) -> some View {
        VStack(spacing: 2) {
            Text(label).font(.btCaption2).foregroundStyle(.white.opacity(0.6))
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Text(compact ?? value).font(.btFootnote.weight(.medium).monospacedDigit())
                .lineLimit(id == "pocket" ? nil : 1).minimumScaleFactor(0.8)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }.accessibilityElement(children: .ignore)
            .accessibilityIdentifier("pocketTolerance." + id)
            .accessibilityLabel(label)
            .accessibilityValue(value)
    }
}

extension CueLanguage {
    /// The sidebar already says "Pocket". Use the same physical direction for its
    /// short value and the fully spoken name, in either reference orientation.
    func tolerancePocket(index: Int, orientation: PocketDisplay.Orientation) -> String? {
        guard self == .english, let key = PocketDisplay.nameKey(index: index, orientation: orientation) else { return nil }
        switch key {
        case .scenePocketTopLeft: return text(.toleranceTopLeft)
        case .scenePocketTopRight: return text(.toleranceTopRight)
        case .scenePocketBottomLeft: return text(.toleranceBottomLeft)
        case .scenePocketBottomRight: return text(.toleranceBottomRight)
        case .scenePocketTop: return text(.toleranceTop)
        case .scenePocketBottom: return text(.toleranceBottom)
        case .scenePocketLeft: return text(.toleranceLeft)
        case .scenePocketRight: return text(.toleranceRight)
        default: return nil
        }
    }

    func toleranceMessage(_ source: String) -> String {
        switch source {
        case "点击袋口选择目标": text(.toleranceChoose)
        case "从球库添加目标球": text(.toleranceAdd)
        case "暂无直线管道；袋角附近暂无法评估": text(.toleranceJaws)
        case "当前球位暂无法评估": text(.toleranceUnavailable)
        default: source
        }
    }
}
