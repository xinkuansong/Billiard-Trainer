import SwiftUI

/// The preview shares the current room, table and cloth selections.
struct ClothColorSelectionView: View {
    @Environment(\.cueLanguage) private var language
    @ObservedObject private var prefs = UserPreferences.shared
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                AppearanceCombinationPreview(label: prefs.clothColor.previewLabel(in: language),
                                             identifier: "clothColor.preview")
                Text(language.styleCombination(room: prefs.roomStyle, table: prefs.tableStyle,
                                               cloth: prefs.clothColor))
                    .font(.btSettingsFootnote).foregroundStyle(.btTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(language.text(.stylePreviewHint))
                    .font(.btSettingsFootnote).foregroundStyle(.btTextSecondary)
                VStack(spacing: 0) {
                    ForEach(ClothColor.allCases) { style in
                        Button { prefs.clothColor = style } label: {
                            HStack(spacing: Spacing.md) {
                                Circle().fill(Color(uiColor: style.swatch))
                                    .frame(width: 24, height: 24).accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: Spacing.xs) {
                                    Text(style.displayName(in: language)).font(.btSettingsTitle).foregroundStyle(.btText)
                                }
                                Spacer(minLength: Spacing.sm)
                                BTSelectionIndicator(isSelected: prefs.clothColor == style)
                                    .accessibilityHidden(true)
                            }
                            .padding(Spacing.lg)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("settings.clothColor." + style.rawValue)
                        .accessibilityLabel(style.displayName(in: language))
                        .accessibilityValue(language.text(prefs.clothColor == style ? .planDetailSelected : .planDetailUnselected))
                        .accessibilityAddTraits(prefs.clothColor == style ? .isSelected : [])
                        if style != ClothColor.allCases.last { Divider().padding(.leading, Spacing.lg) }
                    }
                }
                .background(Color.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.md))
            }
            .padding(Spacing.lg)
            .frame(maxWidth: 640).frame(maxWidth: .infinity)
        }
        .background(Color.btBG.ignoresSafeArea())
        .navigationTitle(language.text(.styleCloth))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }
}

#Preview("Light") { NavigationStack { ClothColorSelectionView() }.preferredColorScheme(.light) }
#Preview("Dark") { NavigationStack { ClothColorSelectionView() }.preferredColorScheme(.dark) }
