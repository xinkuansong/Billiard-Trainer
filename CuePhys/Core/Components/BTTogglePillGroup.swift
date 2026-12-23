import SwiftUI

/// Persistent affordance for custom choice rows. Native switches keep their own style.
struct BTSelectionIndicator: View {
    let isSelected: Bool
    var selectedColor: Color = .btPrimary
    var unselectedColor: Color = .btTextSecondary

    var body: some View {
        Image(systemName: isSelected ? BTIcon.checkmarkSquare : BTIcon.square)
            .foregroundStyle(isSelected ? selectedColor : unselectedColor)
            .frame(width: 20, height: 20)
            .accessibilityHidden(true)
    }
}

struct BTTogglePillGroup<T: Hashable>: View {
    let options: [T]
    @Binding var selected: T
    var disabledOptions: Set<T> = []
    let label: (T) -> String

    private func fillColor(isActive: Bool) -> Color {
        isActive ? .btPrimary : .btBGSecondary
    }

    private func textColor(isActive: Bool) -> Color {
        isActive ? .white : .btTextSecondary
    }

    private func textFont(isActive: Bool) -> Font {
        isActive ? .btSubheadlineSemibold : .btSubheadlineMedium
    }

    private func borderColor(isActive: Bool) -> Color {
        isActive ? .clear : .btSeparator
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.sm) { pills }
                .fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .leading, spacing: Spacing.sm) { pills }
        }
    }

    private var pills: some View {
        ForEach(options, id: \.self) { option in
            let isActive = option == selected
            let isDisabled = disabledOptions.contains(option)
            Button {
                withAnimation(BTMotion.easeInOutFast) {
                    selected = option
                }
            } label: {
                Text(label(option))
                    .font(textFont(isActive: isActive))
                    .foregroundStyle(isDisabled ? Color.btTextTertiary : textColor(isActive: isActive))
                    .padding(.horizontal, Spacing.md)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 36)
                    .background(fillColor(isActive: isActive))
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .stroke(borderColor(isActive: isActive), lineWidth: 1)
                    )
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isDisabled)
            .accessibilityLabel(label(option))
            .accessibilityAddTraits(isActive ? .isSelected : [])
        }
    }
}

// MARK: - Preview

private enum TimerMode: String, CaseIterable {
    case countdown = "倒计时"
    case countup = "正计时"
}

private enum MetricType: String, CaseIterable {
    case rate = "成功率"
    case balls = "进球数"
    case duration = "用时"
}

private enum LevelFilter: String, CaseIterable {
    case all = "全"
    case beginner = "入"
    case elementary = "初"
    case intermediate = "中"
    case advanced = "高"
}

#Preview("BTTogglePillGroup Light") {
    VStack(spacing: Spacing.xxl) {
        StatefulPillPreview(TimerMode.countdown) { binding in
            BTTogglePillGroup(options: TimerMode.allCases, selected: binding) { $0.rawValue }
        }
        StatefulPillPreview(MetricType.rate) { binding in
            BTTogglePillGroup(options: MetricType.allCases, selected: binding) { $0.rawValue }
        }
        StatefulPillPreview(LevelFilter.all) { binding in
            BTTogglePillGroup(options: LevelFilter.allCases, selected: binding) { $0.rawValue }
        }
    }
    .padding(Spacing.xxl)
    .background(Color.btBG)
}

#Preview("BTTogglePillGroup Dark") {
    VStack(spacing: Spacing.xxl) {
        StatefulPillPreview(TimerMode.countdown) { binding in
            BTTogglePillGroup(options: TimerMode.allCases, selected: binding) { $0.rawValue }
        }
        StatefulPillPreview(MetricType.rate) { binding in
            BTTogglePillGroup(options: MetricType.allCases, selected: binding) { $0.rawValue }
        }
        StatefulPillPreview(LevelFilter.all) { binding in
            BTTogglePillGroup(options: LevelFilter.allCases, selected: binding) { $0.rawValue }
        }
    }
    .padding(Spacing.xxl)
    .background(Color.btBG)
    .preferredColorScheme(.dark)
}

#Preview("BTTogglePillGroup Disabled") {
    StatefulPillPreview(TimerMode.countdown) { binding in
        BTTogglePillGroup(options: TimerMode.allCases, selected: binding) { $0.rawValue }
            .disabled(true)
            .opacity(0.55)
    }
    .padding(Spacing.xxl)
    .background(Color.btBG)
}

private struct StatefulPillPreview<Value, Content: View>: View {
    @State private var value: Value
    let content: (Binding<Value>) -> Content

    init(_ initialValue: Value, @ViewBuilder content: @escaping (Binding<Value>) -> Content) {
        _value = State(initialValue: initialValue)
        self.content = content
    }

    var body: some View {
        content($value)
    }
}
