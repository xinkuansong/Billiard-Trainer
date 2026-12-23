import SwiftUI
import StoreKit

struct AboutView: View {
    @Environment(\.cueLanguage) private var language
    @Environment(\.requestReview) private var requestReview

    var body: some View {
        ZStack {
            Color.btBG.ignoresSafeArea()

            ScrollView {
                VStack(spacing: Spacing.lg) {
                    appIdentitySection
                    feedbackSection
                    legalSection
                    copyrightFooter
                }
                .padding(.horizontal, Spacing.lg)
                .padding(.top, Spacing.sm)
                .padding(.bottom, Spacing.xxxl)
            }
        }
        .navigationTitle(language.text(.profileAbout))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    // MARK: - App Identity

    private var appIdentitySection: some View {
        VStack(spacing: Spacing.md) {
            BTBrandLogo(size: 128, style: .onTile)

            VStack(spacing: Spacing.xs) {
                Text(AppMetadata.displayName)
                    .font(.btTitle2)
                    .foregroundStyle(.btText)

                Text(language.text(.aboutTagline))
                    .font(.btSettingsDetail)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Spacing.md)
                    .foregroundStyle(.btTextSecondary)

                Text(AppMetadata.versionDisplay(in: language))
                    .accessibilityIdentifier("about.version")
                    .font(.btSettingsDetail)
                    .foregroundStyle(.btTextTertiary)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.xl)
        .background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
    }

    // MARK: - Feedback

    private var feedbackSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.aboutContact))
                .font(.btSettingsSection)
                .foregroundStyle(.btTextSecondary)
                .padding(.leading, Spacing.xs)

            VStack(spacing: 0) {
                Button { sendFeedback() } label: {
                    aboutRow(
                        icon: "envelope.fill",
                        iconBG: Color.btPrimary.opacity(0.12),
                        iconColor: .btPrimary,
                        title: language.text(.aboutFeedback)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("about.feedback")

                Divider().padding(.leading, 56)

                Button { requestReview() } label: {
                    aboutRow(
                        icon: "star.fill",
                        iconBG: Color.btPrimaryMuted,
                        iconColor: .btPrimary,
                        title: language.text(.aboutRate)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("about.rate")
            }
            .background(Color.btBGSecondary)
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        }
    }

    // MARK: - Legal

    private var legalSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.aboutLegal))
                .font(.btSettingsSection)
                .foregroundStyle(.btTextSecondary)
                .padding(.leading, Spacing.xs)

            if let termsURL = AppConfig.termsURL,
               let privacyURL = AppConfig.privacyURL {
                VStack(spacing: 0) {
                    Link(destination: termsURL) {
                        aboutRow(
                            icon: "doc.text.fill",
                            iconBG: Color.btPrimary.opacity(0.12),
                            iconColor: .btPrimary,
                            title: language.text(.aboutTerms)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("about.terms")

                    Divider().padding(.leading, 56)

                    Link(destination: privacyURL) {
                        aboutRow(
                            icon: "hand.raised.fill",
                            iconBG: Color.btPrimary.opacity(0.12),
                            iconColor: .btPrimary,
                            title: language.text(.proPrivacy)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("about.privacy")
                }
                .background(Color.btBGSecondary)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
            } else {
                Text(language.text(.aboutPending))
                    .accessibilityIdentifier("about.legalPending")
                    .font(.btSettingsFootnote)
                    .foregroundStyle(.btTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(Spacing.lg)
                    .background(Color.btBGSecondary)
                    .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
            }
        }
    }

    // MARK: - Footer

    private var copyrightFooter: some View {
        Text("© 2026 \(AppMetadata.displayName)")
            .font(.btCaption)
            .foregroundStyle(.btTextTertiary)
            .frame(maxWidth: .infinity)
            .padding(.top, Spacing.lg)
    }

    // MARK: - Row Helper

    private func aboutRow(
        icon: String,
        iconBG: Color,
        iconColor: Color,
        title: String
    ) -> some View {
        HStack(spacing: Spacing.md) {
            ZStack {
                Circle()
                    .fill(iconBG)
                    .frame(width: 32, height: 32)
                Image(systemName: icon)
                    .font(.btSubheadline)
                    .foregroundStyle(iconColor)
            }
            .frame(width: 40)

            Text(title)
                .font(.btSettingsAction)
                .foregroundStyle(.btText)

            Spacer()

            Image(systemName: "chevron.right")
                .font(.btCaption).fontWeight(.medium)
                .foregroundStyle(.btTextTertiary)
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
        .contentShape(Rectangle())
    }

    // MARK: - Actions

    private func sendFeedback() {
        let device = UIDevice.current
        let subject = language.text(.aboutSubject)
            .replacingOccurrences(of: "{app}", with: AppMetadata.displayName)
            .replacingOccurrences(of: "{version}", with: AppMetadata.versionDisplay(in: language))
        let model = language.text(.aboutDevice).replacingOccurrences(of: "{model}", with: device.model)
        let system = language.text(.aboutSystem)
            .replacingOccurrences(of: "{system}", with: "\(device.systemName) \(device.systemVersion)")
        let body = "\n\n---\n\(model)\n\(system)"
        let encodedSubject = subject.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let encodedBody = body.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        if let url = URL(string: "mailto:\(AppMetadata.supportAddress)?subject=\(encodedSubject)&body=\(encodedBody)") {
            UIApplication.shared.open(url)
        }
    }

}

#Preview("About") {
    NavigationStack {
        AboutView()
    }
}

#Preview("About Dark") {
    NavigationStack {
        AboutView()
    }
    .preferredColorScheme(.dark)
}
