import SwiftUI

struct ProfileAvatarView: View {
    @EnvironmentObject private var avatarStore: AvatarStore
    @Environment(\.cueLanguage) private var language
    let size: CGFloat
    var gender: ProfileGender = .unspecified
    var badgeAlignment: Alignment = .bottomTrailing

    var body: some View {
        ZStack {
            Circle().fill(Color.btPrimary.opacity(0.15))
            if let image = avatarStore.image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .clipShape(Circle())
            } else {
                Image(systemName: BTIcon.person)
                    .font(.system(size: size * 0.44, weight: .medium))
                    .foregroundStyle(.btPrimary)
            }
            if avatarStore.phase != .idle {
                Circle().fill(.black.opacity(0.28))
                ProgressView().tint(.white)
            }
        }
        .frame(width: size, height: size)
        .overlay(alignment: badgeAlignment) {
            if let symbol = gender.symbol {
                Text(symbol)
                    .font(.btFootnote.weight(.bold))
                    .dynamicTypeSize(.medium)
                    .foregroundStyle(.white)
                    .frame(width: size >= 80 ? 24 : 20, height: size >= 80 ? 24 : 20)
                    .background(gender == .female ? Color.btGenderFemale : Color.btGenderMale, in: Circle())
                    .overlay { Circle().stroke(Color.btBGSecondary, lineWidth: 2) }
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.spokenLabel(hasPhoto: avatarStore.image != nil, gender: gender, in: language))
        .accessibilityValue(Self.spokenStatus(avatarStore.phase, in: language))
    }

    static func spokenStatus(_ phase: AvatarStore.Phase, in language: CueLanguage) -> String {
        switch phase {
        case .idle: ""
        case .loading: language.text(.profilePhotoLoading)
        case .uploading: language.text(.profilePhotoUploading)
        case .deleting: language.text(.profilePhotoDeleting)
        }
    }

    static func spokenLabel(hasPhoto: Bool, gender: ProfileGender, in language: CueLanguage) -> String {
        let photo = language.text(hasPhoto ? .profileUserPhoto : .profileDefaultPhoto)
        guard gender != .unspecified else { return photo }
        return language.text(.profilePhotoWithGender)
            .replacingOccurrences(of: "{photo}", with: photo)
            .replacingOccurrences(of: "{gender}", with: gender.profileLabel(in: language))
    }
}
