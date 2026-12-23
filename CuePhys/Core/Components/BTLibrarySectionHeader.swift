import SwiftUI

/// Pinned section header shared by Practice / Drill (and Training where applicable) (v28 W0).
struct BTLibrarySectionHeader<Leading: View>: View {
    let title: String
    var caption: String? = nil
    var stableTitle: String? = nil
    var wrapsCaption = false
    @ViewBuilder var leading: () -> Leading

    var body: some View {
        HStack(spacing: Spacing.sm) {
            leading()
            if wrapsCaption {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Spacing.sm) { labels }
                        .fixedSize(horizontal: true, vertical: true)
                    VStack(alignment: .leading, spacing: Spacing.xs) { labels }
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                labels
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
        .background(.btBG)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("librarySectionHeader_\(stableTitle ?? title)")
    }

    @ViewBuilder private var labels: some View {
        Text(title)
            .font(.btTitle2)
            .foregroundStyle(.btText)
        if let caption {
            Text(caption)
                .font(.btCaption)
                .foregroundStyle(.btTextSecondary)
                .lineLimit(wrapsCaption ? nil : 1)
        }
    }
}

extension BTLibrarySectionHeader where Leading == BTLibrarySectionHeaderSymbol {
    init(systemImage: String, title: String, caption: String? = nil) {
        self.title = title
        self.caption = caption
        self.leading = { BTLibrarySectionHeaderSymbol(systemImage: systemImage) }
    }
}

struct BTLibrarySectionHeaderSymbol: View {
    let systemImage: String

    var body: some View {
        Image(systemName: systemImage)
            .font(.btSubheadline)
            .foregroundStyle(.btPrimary)
    }
}

extension BTLibrarySectionHeader where Leading == EmptyView {
    init(title: String, caption: String? = nil) {
        self.title = title
        self.caption = caption
        self.leading = { EmptyView() }
    }
}
