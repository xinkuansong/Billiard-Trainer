import SwiftUI

/// Shared library search field for Practice / Drill list pages (v28 W0).
///
/// Layout: tertiary fill, `BTRadius.sm`, optional trailing accessory (e.g. filter Menu).
struct BTLibrarySearchBar<Trailing: View>: View {
    /// 字段固定高（= 筛选按钮边长）：无论有无 trailing，各页搜索框高度一致。
    static var fieldHeight: CGFloat { 44 }

    @Environment(\.cueLanguage) private var language
    let placeholder: String
    @Binding var text: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: Spacing.sm) {
            HStack(spacing: Spacing.sm) {
                Image(systemName: "magnifyingglass")
                    .font(.btBody)
                    .foregroundStyle(.btTextTertiary)
                TextField(placeholder, text: $text)
                    .font(.btCallout)
                    .foregroundStyle(.btText)
                    .frame(maxWidth: .infinity, minHeight: Self.fieldHeight)
                    .accessibilityIdentifier("librarySearchField")
                if !text.isEmpty {
                    Button {
                        text = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.btBody)
                            .foregroundStyle(.btTextSecondary)
                            .frame(width: Self.fieldHeight, height: Self.fieldHeight)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(language.text(.libraryClear))
                }
            }
            .padding(.leading, Spacing.md)
            .padding(.trailing, text.isEmpty ? Spacing.md : 0)
            .frame(height: Self.fieldHeight)
            .background(Color.btBGTertiary)
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))

            trailing()
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.top, Spacing.sm)
        .padding(.bottom, Spacing.sm)
    }
}

extension BTLibrarySearchBar where Trailing == EmptyView {
    init(placeholder: String, text: Binding<String>) {
        self.placeholder = placeholder
        self._text = text
        self.trailing = { EmptyView() }
    }
}
