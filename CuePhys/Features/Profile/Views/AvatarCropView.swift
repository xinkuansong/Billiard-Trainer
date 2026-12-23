import SwiftUI

struct AvatarCropView: View {
    @Environment(\.cueLanguage) private var language
    @Environment(\.dismiss) private var dismiss
    let image: UIImage
    let onConfirm: (UIImage) -> Void
    @State private var zoom: CGFloat = 1

    var body: some View {
        NavigationStack {
            VStack(spacing: Spacing.xl) {
                Spacer()
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .scaleEffect(zoom)
                    .frame(width: 280, height: 280)
                    .clipped()
                    .clipShape(Circle())
                    .overlay(Circle().stroke(.white.opacity(0.8), lineWidth: 2))
                    .accessibilityLabel(language.text(.avatarPreview))

                VStack(spacing: Spacing.sm) {
                    Text(language.text(.avatarZoom))
                        .font(.btCaption)
                        .foregroundStyle(.btTextSecondary)
                    Slider(value: $zoom, in: 1...3)
                        .tint(.btPrimary)
                        .accessibilityLabel(language.text(.avatarZoom))
                        .accessibilityIdentifier("avatarCrop.zoom")
                }
                .padding(.horizontal, Spacing.xxl)
                Spacer()
            }
            .background(Color.btBG.ignoresSafeArea())
            .navigationTitle(language.text(.avatarCrop))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language.text(.accountCancel)) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(language.text(.avatarUse)) { onConfirm(AvatarImageProcessor.cropped(image, zoom: zoom)) }
                }
            }
        }
    }
}
