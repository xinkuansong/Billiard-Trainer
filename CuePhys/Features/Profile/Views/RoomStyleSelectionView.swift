import SwiftUI

/// The preview shares the current room, table and cloth selections.
struct RoomStyleSelectionView: View {
    @Environment(\.cueLanguage) private var language
    @ObservedObject private var prefs = UserPreferences.shared
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                AppearanceCombinationPreview(label: prefs.roomStyle.previewLabel(in: language),
                                             identifier: "roomStyle.preview", showsRoomOverview: true)
                Text(language.styleCombination(room: prefs.roomStyle, table: prefs.tableStyle,
                                               cloth: prefs.clothColor))
                    .font(.btSettingsFootnote).foregroundStyle(.btTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(language.text(.stylePreviewHint))
                    .font(.btSettingsFootnote).foregroundStyle(.btTextSecondary)
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    Text(language.text(.roomMainLight)).font(.btSettingsTitle).foregroundStyle(.btText)
                    Picker(language.text(.roomMainLight), selection: $prefs.roomMainLight) {
                        Text(language.text(.roomMainLightOn)).tag(RoomMainLight.on)
                        Text(language.text(.roomMainLightOff)).tag(RoomMainLight.off)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("settings.roomMainLight")
                    Text(language.text(.roomMainLightHint))
                        .font(.btSettingsFootnote).foregroundStyle(.btTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                VStack(spacing: 0) {
                    ForEach(RoomStyle.allCases) { style in
                        Button { prefs.roomStyle = style } label: {
                            HStack(spacing: Spacing.md) {
                                VStack(alignment: .leading, spacing: Spacing.xs) {
                                    Text(style.displayName(in: language)).font(.btSettingsTitle).foregroundStyle(.btText)
                                    Text(style.subtitle(in: language)).font(.btSettingsFootnote).foregroundStyle(.btTextSecondary)
                                }
                                Spacer(minLength: Spacing.sm)
                                BTSelectionIndicator(isSelected: prefs.roomStyle == style)
                                    .accessibilityHidden(true)
                            }
                            .padding(Spacing.lg)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("settings.roomStyle." + style.rawValue)
                        .accessibilityLabel(style.displayName(in: language))
                        .accessibilityValue(language.text(prefs.roomStyle == style ? .planDetailSelected : .planDetailUnselected))
                        .accessibilityAddTraits(prefs.roomStyle == style ? .isSelected : [])
                        if style != RoomStyle.allCases.last { Divider().padding(.leading, Spacing.lg) }
                    }
                }
                .background(Color.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.md))
            }
            .padding(Spacing.lg)
            .frame(maxWidth: 640).frame(maxWidth: .infinity)
        }
        .background(Color.btBG.ignoresSafeArea())
        .navigationTitle(language.text(.styleRoom))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }
}

#Preview("Light") { NavigationStack { RoomStyleSelectionView() }.preferredColorScheme(.light) }
#Preview("Dark") { NavigationStack { RoomStyleSelectionView() }.preferredColorScheme(.dark) }
