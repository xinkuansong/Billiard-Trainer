import SwiftUI

/// Existing SF Symbols remain the geometry source; the generated image is only
/// sampled inside the mask. Small or high-contrast presentations deliberately
/// fall back to the flat semantic foreground for a crisp silhouette.
struct BTPremiumMaterialSymbol: View {
    let systemName: String
    var size: CGFloat
    var weight: Font.Weight = .regular

    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var usesTexture: Bool {
        size >= 24 && colorSchemeContrast != .increased && !reduceTransparency
    }

    var body: some View {
        Group {
            if usesTexture {
                Image("btPremiumTexture")
                    .resizable()
                    .scaledToFill()
                    .frame(width: size * 1.3, height: size * 1.3)
                    .mask(symbolMask)
            } else {
                symbolMask
                    .foregroundStyle(.btPremiumForeground)
            }
        }
        .frame(width: size * 1.3, height: size * 1.3)
        .accessibilityHidden(true)
    }

    private var symbolMask: some View {
        Image(systemName: systemName)
            .symbolRenderingMode(.monochrome)
            .font(.system(size: size, weight: weight))
            .frame(width: size * 1.3, height: size * 1.3)
    }
}

/// Shared Freemium daily-limit card for Angle Training pages (W2-9 / F-ST-04).
/// Does **not** change usage limits — only visual + CTA copy.
struct BTDailyLimitGate: View {
    @Environment(\.cueLanguage) private var language

    let dailyLimit: Int
    var onUnlock: () -> Void

    /// Compact inline variant used inside result sections.
    var compact: Bool = false

    var body: some View {
        if compact {
            compactBody
        } else {
            cardBody
        }
    }

    func allowanceText(in language: CueLanguage) -> String {
        language.countText(dailyLimit == 1 ? .freeQuestionOne : .freeQuestionMany, dailyLimit)
    }

    private var cardBody: some View {
        VStack(spacing: Spacing.md) {
            BTProfileCrown(width: 48)

            Text(language.text(.freeLimitReached))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .font(.btHeadline)
                .foregroundStyle(.white)

            Text(allowanceText(in: language))
                .font(.btSubheadline)
                .foregroundStyle(.white.opacity(0.65))
                .multilineTextAlignment(.center)

            Button(action: onUnlock) {
                BTProUnlockLabel()
            }
            .buttonStyle(BTProUnlockButtonStyle(font: .btCTALabelRounded, expands: false))
            // This gate is hosted on the permanently dark table/scene surface.
            .environment(\.colorScheme, .dark)
        }
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity)
        .background(.white.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.lg))
    }

    private var compactBody: some View {
        VStack(spacing: Spacing.sm) {
            Text(language.text(.freeLimitReached))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .font(.btSubheadlineMedium)
                .foregroundStyle(.white.opacity(0.65))

            Button(action: onUnlock) {
                BTProUnlockLabel()
            }
            .buttonStyle(BTProUnlockButtonStyle(font: .btCTALabelRounded, expands: false))
            // This gate is hosted on the permanently dark table/scene surface.
            .environment(\.colorScheme, .dark)
        }
    }
}

/// Unified PRO / lock corner badge (grid + plan cards + list rows).
struct BTProBadge: View {
    @Environment(\.cueLanguage) private var language
    let isUnlocked: Bool
    var prominent: Bool = false

    var body: some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: isUnlocked ? "lock.open.fill" : "lock.fill")
                .font(prominent ? .btFootnote.weight(.bold) : .btMicro.weight(.bold))
            Text("PRO")
                .font(prominent ? .btSubheadline.weight(.heavy) : .btCaption2.weight(.heavy))
        }
        .foregroundStyle(.btPremiumOnDark)
        .padding(.horizontal, prominent ? Spacing.md : Spacing.sm)
        .padding(.vertical, prominent ? Spacing.sm : Spacing.xs)
        .background(Color.black.opacity(0.88))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.btPremiumBorder.opacity(0.72), lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(language.text(.summaryPro))
        .accessibilityValue(language.text(isUnlocked ? .summaryUnlocked : .summaryLockedBadge))
        .accessibilityIdentifier("proBadge")
    }
}


extension TrainingProject {
    /// Keep the legacy Chinese spacing in the allowance row. The round selector has no space.
    func allowance(remaining: Int? = nil, language: CueLanguage) -> String {
        let key: CueLanguage.Key = remaining == nil
            ? .practiceDaily
            : (self == .multiBall ? .practiceRemainingMulti : .practiceRemaining)
        #if DEBUG
        let group: [CueLanguage.Key] = self == .multiBall
            ? [.sceneRackOne, .sceneRackMany, key]
            : [.sceneQuestionOne, .sceneQuestionMany, key]
        let display = language.presentationLanguage(requiring: group)
        #else
        let display = CueLanguage.simplified
        #endif
        let count = remaining ?? freeDailyLimit
        let amount = display == .simplified ? "\(count) \(quantityUnit)" : quantity(count, language: display)
        return display.text(key).replacingOccurrences(of: "{amount}", with: amount)
    }
}

/// Free daily allowance and Pro round length are distinct product settings.
/// The caller owns purchase/cancellation intent through the existing binding.
struct BTTrainingModePicker: View {
    @Environment(\.cueLanguage) private var language
    let project: TrainingProject
    let isPremium: Bool
    let remainingToday: Int
    @Binding var freePractice: Bool
    @Environment(\.colorScheme) private var colorScheme
    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            if isPremium {
                HStack(spacing: 2) {
                    segment(project.quantity(project.roundCount, language: language), free: false)
                    segment(language.text(.practiceContinuous), free: true)
                }
                .padding(3)
                .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 18))
            } else {
                HStack {
                    Text(project.allowance(language: language))
                        .fixedSize(horizontal: false, vertical: true)
                        .font(.btFootnote.weight(.medium)).foregroundStyle(.btText)
                    Spacer()
                    Button { freePractice = true } label: {
                        BTProUnlockLabel()
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                        .buttonStyle(.plain)
                        .accessibilityLabel(language.text(.proUnlockAction))
                        .accessibilityIdentifier("training.volume.unlock")
                }
                BTTrainingSettingsNote(project.allowance(remaining: remainingToday, language: language))
                    .font(.btCaption).foregroundStyle(.btTextSecondary)
                    .accessibilityIdentifier(project == .multiBall ? "multiBall.remaining" : "training.remaining")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(language.text(.practiceVolume))
    }

    private func segment(_ title: String, free: Bool) -> some View {
        Button { freePractice = free } label: {
            HStack(spacing: Spacing.xs) {
                Text(title).font(.btFootnote.weight(.medium))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if free { BTProBadge(isUnlocked: true).accessibilityHidden(true) }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .frame(minHeight: 44)
            .background(freePractice == free ? (colorScheme == .dark ? Color(uiColor: .systemGray2) : Color(uiColor: .systemBackground)) : .clear,
                        in: RoundedRectangle(cornerRadius: 15))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).foregroundStyle(.btText)
        .accessibilityIdentifier(free ? "training.volume.continuous" : "training.volume.round")
        .accessibilityLabel(title)
        .accessibilityValue(language.text(freePractice == free ? .selected : .notSelected))
        .accessibilityAddTraits(freePractice == free ? .isSelected : [])
    }
}
