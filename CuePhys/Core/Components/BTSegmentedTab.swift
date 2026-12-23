import SwiftUI

struct BTSegmentedTab<T: Hashable>: View {
    let tabs: [T]
    @Binding var selected: T
    /// Optional leading SF Symbol; omitted tabs retain their text-only labels.
    var systemImage: ((T) -> String)? = nil
    /// nil hides the badge; a Bool shows the current unlocked state.
    var proBadgeState: ((T) -> Bool?)? = nil
    let label: (T) -> String
    /// 可选无障碍标识前缀：每个分段按钮获得 `"\(prefix)_\(label)"` 标识，
    /// 供 UI 测试在标签与底部 Tab 重名时（如「训练」）精确定位。
    var accessibilityIdentifierPrefix: String? = nil

    @Namespace private var underline

    private func tabLabel(_ tab: T) -> some View {
        HStack(spacing: Spacing.xs) {
            if let systemImage {
                Image(systemName: systemImage(tab))
                    .accessibilityHidden(true)
            }
            Text(label(tab))
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: proBadgeState == nil ? 24 : Spacing.sm) {
            ForEach(tabs, id: \.self) { tab in
                let isActive = tab == selected
                let badgeState = proBadgeState?(tab)
                Button {
                    withAnimation(BTMotion.easeFast) {
                        selected = tab
                    }
                } label: {
                    VStack(spacing: 6) {
                        HStack(alignment: .top, spacing: Spacing.sm) {
                            Group {
                                if badgeState != nil {
                                    // Preserve the full name next to PRO. The decorative
                                    // symbol can yield when the text needs more room.
                                    ViewThatFits(in: .horizontal) {
                                        tabLabel(tab).fixedSize(horizontal: true, vertical: false)
                                        Text(label(tab))
                                    }
                                } else {
                                    tabLabel(tab)
                                }
                            }
                            .font(.btCallout)
                            .fontWeight(.medium)
                            .foregroundStyle(isActive ? Color.btPrimary : Color.btTextSecondary)
                            .frame(maxWidth: .infinity, alignment: badgeState == nil ? .center : .trailing)

                            if let badgeState {
                                BTProBadge(isUnlocked: badgeState)
                                    .fixedSize()
                                    .hidden()
                            }
                        }

                        if isActive {
                            Capsule()
                                .fill(Color.btPrimary)
                                .frame(height: 2)
                                .matchedGeometryEffect(id: "underline", in: underline)
                        } else {
                            Capsule()
                                .fill(Color.clear)
                                .frame(height: 2)
                        }
                    }
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(label(tab))
                .accessibilityIdentifier(
                    accessibilityIdentifierPrefix.map { "\($0)_\(label(tab))" } ?? ""
                )
                .accessibilityAddTraits(isActive ? .isSelected : [])
                .overlay(alignment: .topTrailing) {
                    if let badgeState {
                        // The hidden badge reserves its intrinsic width in the row;
                        // the visible sibling retains its own accessibility element.
                        BTProBadge(isUnlocked: badgeState)
                            .fixedSize()
                    }
                }
            }
        }
    }
}

// MARK: - Preview

private enum SampleTab: String, CaseIterable {
    case history = "历史"
    case stats = "统计"
}

private enum PlanTab: String, CaseIterable {
    case official = "官方计划"
    case custom = "自定义模板"
    case personal = "个人计划"
}

#Preview("BTSegmentedTab Light") {
    VStack(spacing: Spacing.xxxl) {
        StatefulPreview(SampleTab.history) { binding in
            BTSegmentedTab(tabs: SampleTab.allCases, selected: binding) { $0.rawValue }
        }
        StatefulPreview(PlanTab.official) { binding in
            BTSegmentedTab(tabs: PlanTab.allCases, selected: binding) { $0.rawValue }
        }
    }
    .padding(Spacing.xxl)
    .background(Color.btBG)
}

#Preview("BTSegmentedTab Dark") {
    VStack(spacing: Spacing.xxxl) {
        StatefulPreview(SampleTab.history) { binding in
            BTSegmentedTab(tabs: SampleTab.allCases, selected: binding) { $0.rawValue }
        }
        StatefulPreview(PlanTab.official) { binding in
            BTSegmentedTab(tabs: PlanTab.allCases, selected: binding) { $0.rawValue }
        }
    }
    .padding(Spacing.xxl)
    .background(Color.btBG)
    .preferredColorScheme(.dark)
}

/// Wrapper to provide @State in previews
private struct StatefulPreview<Value, Content: View>: View {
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
