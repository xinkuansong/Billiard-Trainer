import SwiftUI

struct BallStickerSettingsView: View {
    @Environment(\.cueLanguage) private var language
    @ObservedObject private var prefs = UserPreferences.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                Text(language.text(.styleBallHint))
                    .font(.btSettingsFootnote).foregroundStyle(.btTextSecondary)
                ForEach(BallStickerStyle.allCases) { style in
                    Button { prefs.ballStickerStyle = style } label: {
                        VStack(alignment: .leading, spacing: Spacing.sm) {
                            HStack {
                                Text(style.displayName(in: language)).font(.btSettingsHeading).foregroundStyle(.btText)
                                Spacer(minLength: Spacing.sm)
                                BTSelectionIndicator(isSelected: prefs.ballStickerStyle == style)
                            }
                            if let image = BallStickerAppearance.image(named: style.previewName) {
                                Image(uiImage: image).resizable().scaledToFit()
                                    .frame(maxWidth: .infinity).frame(height: 88)
                                    .accessibilityHidden(true)
                            }
                            Text(style.subtitle(in: language)).font(.btSettingsFootnote).foregroundStyle(.btTextSecondary)
                        }
                        .padding(Spacing.lg).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.btBGSecondary)
                        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings.ballSticker." + style.rawValue)
                    .accessibilityLabel(style.accessibilityLabel(in: language))
                    .accessibilityValue(language.text(prefs.ballStickerStyle == style ? .planDetailSelected : .planDetailUnselected))
                    .accessibilityAddTraits(prefs.ballStickerStyle == style ? .isSelected : [])
                }
            }.padding(Spacing.lg)
        }
        .background(Color.btBG.ignoresSafeArea())
        .navigationTitle(language.text(.styleBall))
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("settings.ballStickers")
    }
}
