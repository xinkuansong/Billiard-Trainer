import SwiftUI

/// The preview shares the current room, table and cloth selections.
struct TableStyleSelectionView: View {
    @Environment(\.cueLanguage) private var language
    @ObservedObject private var prefs = UserPreferences.shared
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                AppearanceCombinationPreview(label: prefs.tableStyle.previewLabel(in: language),
                                             identifier: "tableStyle.preview")
                Text(language.styleCombination(room: prefs.roomStyle, table: prefs.tableStyle,
                                               cloth: prefs.clothColor))
                    .font(.btSettingsFootnote).foregroundStyle(.btTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(language.text(.stylePreviewHint))
                    .font(.btSettingsFootnote).foregroundStyle(.btTextSecondary)
                VStack(spacing: 0) {
                    ForEach(TableStyle.allCases) { style in
                        Button { prefs.tableStyle = style } label: {
                            HStack(spacing: Spacing.md) {
                                VStack(alignment: .leading, spacing: Spacing.xs) {
                                    Text(style.displayName(in: language)).font(.btSettingsTitle).foregroundStyle(.btText)
                                    Text(style.subtitle(in: language)).font(.btSettingsFootnote).foregroundStyle(.btTextSecondary)
                                }
                                Spacer(minLength: Spacing.sm)
                                BTSelectionIndicator(isSelected: prefs.tableStyle == style)
                                    .accessibilityHidden(true)
                            }
                            .padding(Spacing.lg)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("settings.tableStyle." + style.rawValue)
                        .accessibilityLabel(style.displayName(in: language))
                        .accessibilityValue(language.text(prefs.tableStyle == style ? .planDetailSelected : .planDetailUnselected))
                        .accessibilityAddTraits(prefs.tableStyle == style ? .isSelected : [])
                        if style != TableStyle.allCases.last { Divider().padding(.leading, Spacing.lg) }
                    }
                }
                .background(Color.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.md))
            }
            .padding(Spacing.lg)
            .frame(maxWidth: 640).frame(maxWidth: .infinity)
        }
        .background(Color.btBG.ignoresSafeArea())
        .navigationTitle(language.text(.styleTable))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }
}

#Preview("Light") { NavigationStack { TableStyleSelectionView() }.preferredColorScheme(.light) }
#Preview("Dark") { NavigationStack { TableStyleSelectionView() }.preferredColorScheme(.dark) }
