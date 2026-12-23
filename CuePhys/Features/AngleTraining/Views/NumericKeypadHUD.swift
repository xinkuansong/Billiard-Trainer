import SwiftUI

/// The 2D table renderer and its stage use the same local point coordinates.
/// Keep the trailing edge stable when there is room, even if the grid narrows.
struct AngleKeypadPlacement: Equatable {
    let width: CGFloat
    let trailingInset: CGFloat

    static func resolve(stageWidth: CGFloat, ballFrames: [CGRect], customized: Bool,
                        pocket: CGRect? = nil) -> Self {
        let original = Self(width: min(280, stageWidth), trailingInset: 0)
        guard !customized, stageWidth >= 220, ballFrames.count >= 2,
              ballFrames.allSatisfy({ !$0.isEmpty && $0.minX.isFinite && $0.maxX.isFinite }) else { return original }
        if let pocket, let fit = fit(stageWidth, avoiding: ballFrames + [pocket]) { return fit }
        return fit(stageWidth, avoiding: ballFrames) ?? original
    }

    private static func fit(_ stageWidth: CGFloat, avoiding obstacles: [CGRect]) -> Self? {
        guard let rightEdge = obstacles.map(\.maxX).max(),
              let leftEdge = obstacles.map(\.minX).min() else { return nil }
        // Three keys, the localized submit label and a three-digit readout must all fit.
        let trailing = floor(stageWidth - rightEdge - 4)
        if trailing >= 220 { return Self(width: min(280, trailing), trailingInset: 0) }
        let leading = floor(leftEdge - 4)
        if leading >= 220 {
            let width = min(280, leading)
            return Self(width: width, trailingInset: stageWidth - width)
        }
        // Two balls on opposite ends can leave a full grid between them.
        let ordered = obstacles.sorted { $0.minX < $1.minX }
        var occupiedUntil: CGFloat = 0
        for (left, right) in zip(ordered, ordered.dropFirst()) {
            occupiedUntil = max(occupiedUntil, ceil(left.maxX + 4))
            let end = min(stageWidth, floor(right.minX - 4))
            let gap = end - occupiedUntil
            if gap >= 220 { return Self(width: min(280, gap), trailingInset: stageWidth - end) }
        }
        return nil
    }
}

/// In-app numeric keypad that replaces the system keyboard for angle entry.
/// Compact 3×4 grid with backspace and submit. Total height ≈ 250pt vs
/// system keyboard's ~290pt PLUS our wrapper, freeing ~50% of screen for the table.
struct NumericKeypadHUD: View {
    @Environment(\.cueLanguage) private var layoutLanguage
    @Binding var input: String
    let title: String
    let subtitle: String?
    /// P5.1（问题集合 v3）：紧凑档——键高/读数再压一档，保证角度预测页
    /// 「换题 / 显示参考」按钮在键盘弹出时仍完整可见。
    var compact: Bool = false
    /// Table layout only: inline readout, no subtitle and no external shadow.
    /// Colors always follow the caller's color scheme, independently of this layout.
    var usesSceneStyle: Bool = false
    let onSubmit: () -> Void
    let onCancel: () -> Void

    private let maxLength = 3 // Keep an out-of-range draft editable, including its last digit.

    nonisolated static func accepts(_ input: String) -> Bool {
        guard let angle = Double(input) else { return false }
        return (0...90).contains(angle)
    }

    private var canSubmit: Bool { Self.accepts(input) }

    private var keyHeight: CGFloat { usesSceneStyle || compact ? 44 : 48 }
    private var displayFontSize: CGFloat { compact ? 24 : 38 }

    var body: some View {
        if usesSceneStyle {
            keypadContent.background(Color.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.lg))
        } else {
            keypadContent.background(.regularMaterial)
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: BTRadius.lg, topTrailingRadius: BTRadius.lg))
                .shadow(color: .black.opacity(0.25), radius: 12, y: -4)
        }
    }

    private var keypadContent: some View {
        VStack(spacing: Spacing.sm) {
            // Header — title + subtitle + cancel button
            HStack(spacing: usesSceneStyle ? 0 : nil) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(title)
                        .font(.btFootnote.weight(.semibold))
                        .foregroundStyle(.btText)
                    if let subtitle, !usesSceneStyle {
                        Text(subtitle)
                            .font(.btCaption)
                            .foregroundStyle(.btTextSecondary)
                    } else if usesSceneStyle && !input.isEmpty && !canSubmit {
                        Text(verbatim: "0°–90°")
                            .font(.btCaption)
                            .accessibilityLabel(layoutLanguage.text(.quizRange))
                    }
                }
                Spacer(minLength: usesSceneStyle ? 4 : nil)
                if usesSceneStyle {
                    angleReadout
                        .fixedSize()
                    Spacer(minLength: 4)
                }
                Button(action: onCancel) {
                    Text(layoutLanguage.text(.layoutCancel))
                        .font(.btCaption)
                        .foregroundStyle(.btTextSecondary)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("angleKeypad.cancel")
                .freeControlItem("angle.cancel", key: .layoutCancelInput)
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.top, Spacing.sm)

            if !usesSceneStyle {
                angleReadout
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, compact ? 2 : Spacing.xs)
            }

            // 3×4 keypad grid
            VStack(spacing: Spacing.xs) {
                keyRow(["1", "2", "3"])
                keyRow(["4", "5", "6"])
                keyRow(["7", "8", "9"])
                HStack(spacing: Spacing.xs) {
                    keyButton(label: nil, icon: "delete.left", role: .erase) { backspace() }
                        .accessibilityLabel(layoutLanguage.text(.layoutBackspace))
                        .accessibilityIdentifier("angleKeypad.erase")
                        .freeControlItem("angle.erase", key: .layoutBackspace)
                    digitButton("0")
                    keyButton(label: layoutLanguage.text(.layoutSubmit), icon: nil, role: .submit) {
                        guard canSubmit else { return }
                        onSubmit()
                    }
                    .disabled(!canSubmit)
                    .accessibilityHint(layoutLanguage.text(.quizRange))
                    .accessibilityIdentifier("angleKeypad.submit")
                    .freeControlItem("angle.submit", key: .layoutSubmitAnswer)
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.bottom, Spacing.sm)
        }

    }

    @ViewBuilder private var angleReadout: some View {
        if input.isEmpty {
            // A visible placeholder is not an entered zero or a degree-only answer.
            angleDigits.accessibilityHidden(true)
        } else {
            angleDigits
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: input + "°"))
                .accessibilityIdentifier("angleKeypad.readout")
        }
    }

    private var angleDigits: some View {
        HStack(alignment: .lastTextBaseline, spacing: Spacing.xs) {
            Text(input.isEmpty ? "0" : input)
                .font(.system(size: displayFontSize, weight: .bold, design: .rounded))
                .foregroundStyle(input.isEmpty ? .btTextTertiary : .btText)
                .contentTransition(.numericText())
            Text("°")
                .font(.system(size: displayFontSize * 0.68, weight: .semibold, design: .rounded))
                .foregroundStyle(.btTextSecondary)
        }
    }

    // MARK: - Helpers

    private func keyRow(_ digits: [String]) -> some View {
        HStack(spacing: Spacing.xs) {
            ForEach(digits, id: \.self) { digitButton($0) }
        }
    }

    private func digitButton(_ d: String) -> some View {
        keyButton(label: d, icon: nil, role: .digit) { append(d) }
            .accessibilityIdentifier("angleKeypad.digit." + d)
            .freeControlItem("angle.digit." + d, name: layoutLanguage.text(.layoutDigit).replacingOccurrences(of: "{digit}", with: d))
    }

    private enum KeyRole { case digit, erase, submit }

    private func keyButton(label: String?, icon: String?, role: KeyRole,
                           action: @escaping () -> Void) -> some View {
        Button(action: {
            #if os(iOS)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            #endif
            action()
        }) {
            ZStack {
                Group {
                    if let icon {
                        Image(systemName: icon)
                            .font(.system(size: compact ? 17 : 20, weight: .medium))
                    } else if let label {
                        Text(label)
                            .font(.system(size: role == .submit ? (compact ? 15 : 17)
                                                                : (compact ? 20 : 24),
                                          weight: role == .submit ? .semibold : .regular,
                                          design: .rounded))
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: keyHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(KeypadKeyStyle(normalBackground: background(for: role)))
    }

    private func background(for role: KeyRole) -> Color {
        switch role {
        case .digit, .submit: return .btBGTertiary
        case .erase: return .btBGSecondary
        }
    }

    private func append(_ digit: String) {
        guard input.count < maxLength else { return }
        if input == "0" { input = "" }
        input.append(digit)
    }

    private func backspace() {
        guard !input.isEmpty else { return }
        input.removeLast()
    }
}

private struct KeypadKeyStyle: ButtonStyle {
    let normalBackground: Color
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let pressed = isEnabled && configuration.isPressed
        return configuration.label
            .foregroundStyle(Color.btText)
            .background(pressed ? HUDStyle.selectedBackground : normalBackground,
                        in: RoundedRectangle(cornerRadius: BTRadius.sm))
            .overlay {
                RoundedRectangle(cornerRadius: BTRadius.sm)
                    .stroke(Color.btSeparator, lineWidth: HUDStyle.hairlineWidth)
            }
            .scaleEffect(pressed ? 0.95 : 1)
            .opacity(isEnabled ? 1 : HUDStyle.chipTextDisabledOpacity)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

#Preview("Keypad Light") {
    NumericKeypadHUD(input: .constant("28"), title: "第1题", subtitle: nil,
                     compact: true, usesSceneStyle: true, onSubmit: {}, onCancel: {})
        .environment(\.colorScheme, .light)
}

#Preview("Keypad Dark") {
    NumericKeypadHUD(input: .constant("28"), title: "第1题", subtitle: nil,
                     compact: true, usesSceneStyle: true, onSubmit: {}, onCancel: {})
        .environment(\.colorScheme, .dark)
}
