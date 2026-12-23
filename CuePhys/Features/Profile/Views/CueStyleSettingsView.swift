import SwiftUI

struct CueStyleSettingsView: View {
    @Environment(\.cueLanguage) private var language
    @ObservedObject private var prefs = UserPreferences.shared

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Spacing.lg) {
                Text(language.text(.styleCueHint))
                    .font(.btSettingsFootnote).foregroundStyle(.btTextSecondary)
                styleButton(.original)
                ForEach(CueKind.allCases) { kind in
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(kind.displayName(in: language)).font(.btSettingsGroup).foregroundStyle(.btText)
                        Text(kind.detail(in: language)).font(.btSettingsFootnote).foregroundStyle(.btTextSecondary)
                    }.padding(.top, Spacing.sm)
                    ForEach(CueStyle.allCases.filter { $0.kind == kind }) { style in
                        styleButton(style)
                    }
                }
                Text(language.text(.styleCueFootnote))
                    .font(.btSettingsFootnote).foregroundStyle(.btTextSecondary)
            }.padding(Spacing.lg)
        }
        .background(Color.btBG.ignoresSafeArea())
        .navigationTitle(language.text(.styleCue))
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("settings.cueStyles")
    }

    private func styleButton(_ style: CueStyle) -> some View {
        Button { prefs.cueStyle = style } label: {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack {
                    Text(style.displayName(in: language)).font(.btSettingsHeading).foregroundStyle(.btText)
                    Spacer(minLength: Spacing.sm)
                    BTSelectionIndicator(isSelected: prefs.cueStyle == style)
                }
                Text(style.detail(in: language)).font(.btSettingsDetail).foregroundStyle(.btTextSecondary)
                if let image = CueStyleModel.preview(style) {
                    Image(uiImage: image).resizable().scaledToFit()
                        .frame(maxWidth: .infinity).frame(height: 36)
                        .accessibilityHidden(true)
                }
                if let detail = CueStyleModel.preview(style, detail: true) {
                    Image(uiImage: detail).resizable().scaledToFit()
                        .frame(maxWidth: .infinity).frame(height: 58)
                        .accessibilityHidden(true)
                }
            }
            .padding(Spacing.lg).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(Color.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.md))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings.cue." + style.rawValue)
        .accessibilityLabel(style.accessibilityLabel(in: language))
        .accessibilityValue(language.text(prefs.cueStyle == style ? .planDetailSelected : .planDetailUnselected))
        .accessibilityAddTraits(prefs.cueStyle == style ? .isSelected : [])
    }
}

#Preview("Light") { NavigationStack { CueStyleSettingsView() }.preferredColorScheme(.light) }
#Preview("Dark") { NavigationStack { CueStyleSettingsView() }.preferredColorScheme(.dark) }

extension BreakCueStyle {
    private var keys: (name: CueLanguage.Key, detail: CueLanguage.Key) {
        switch self {
        case .ember: (.styleBreakEmber, .styleBreakEmberDetail)
        case .obsidian: (.styleBreakObsidian, .styleBreakObsidianDetail)
        case .aurora: (.styleBreakAurora, .styleBreakAuroraDetail)
        case .thunder: (.styleBreakThunder, .styleBreakThunderDetail)
        case .polar: (.styleBreakPolar, .styleBreakPolarDetail)
        }
    }

    func displayName(in language: CueLanguage) -> String { language.text(keys.name) }
    func detail(in language: CueLanguage) -> String { language.text(keys.detail) }
}

struct BreakCueStyleSettingsView: View {
    @Environment(\.cueLanguage) private var language
    @ObservedObject private var prefs = UserPreferences.shared

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Spacing.lg) {
                Text(language.text(.styleBreakCueHint))
                    .font(.btSettingsFootnote).foregroundStyle(.btTextSecondary)
                ForEach(BreakCueStyle.allCases) { style in
                    styleButton(style)
                }
                Text(language.text(.styleCueFootnote))
                    .font(.btSettingsFootnote).foregroundStyle(.btTextSecondary)
            }.padding(Spacing.lg)
        }
        .background(Color.btBG.ignoresSafeArea())
        .navigationTitle(language.text(.styleBreakCue))
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("settings.breakCueStyles")
    }

    private func styleButton(_ style: BreakCueStyle) -> some View {
        let selected = prefs.breakCueStyle == style
        return Button { prefs.breakCueStyle = style } label: {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                HStack {
                    Text(style.displayName(in: language)).font(.btSettingsHeading).foregroundStyle(.btText)
                    Spacer(minLength: Spacing.sm)
                    BTSelectionIndicator(isSelected: selected)
                }
                Text(style.detail(in: language)).font(.btSettingsDetail).foregroundStyle(.btTextSecondary)
                VStack(spacing: 0) {
                    ForEach(CueStyleModel.BreakPreview.allCases, id: \.rawValue) { section in
                        if let image = CueStyleModel.preview(style, section: section) {
                            Image(uiImage: image).resizable().scaledToFit()
                        }
                    }
                }
                .frame(maxWidth: 520)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            }
            .padding(Spacing.lg).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(Color.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.md))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("settings.breakCue." + style.rawValue)
        .accessibilityLabel(style.displayName(in: language))
        .accessibilityHint(style.detail(in: language))
        .accessibilityValue(language.text(selected ? .planDetailSelected : .planDetailUnselected))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

#Preview("Break cues · Light") { NavigationStack { BreakCueStyleSettingsView() }.preferredColorScheme(.light) }
#Preview("Break cues · Dark") { NavigationStack { BreakCueStyleSettingsView() }.preferredColorScheme(.dark) }
