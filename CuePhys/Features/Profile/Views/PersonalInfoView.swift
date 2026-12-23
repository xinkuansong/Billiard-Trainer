import SwiftUI
import PhotosUI
import Photos

struct PersonalInfoView: View {
    let ownerKey: String
    @ObservedObject var profile: OwnerProfileStore
    @Environment(\.cueLanguage) private var language
    @Environment(\.locale) private var locale
    @EnvironmentObject private var authState: AuthState
    @EnvironmentObject private var avatarStore: AvatarStore
    @State private var editingName = false
    @State private var nameText = ""
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var cropSource: UIImage?
    @State private var showCropper = false
    @State private var photoNotice: ProfileNotice?
    @State private var editingBirthday = false
    @State private var birthdayDraft = Date.now
    @FocusState private var nameFieldFocused: Bool

    var body: some View {
        ZStack {
            Color.btBG.ignoresSafeArea()

            ScrollView {
                VStack(spacing: Spacing.lg) {
                    avatarSection
                    basicInfoSection
                    ballInfoSection
                    yearsSection
                    if authState.isLoggedIn {
                        accountBindingSection
                    }
                }
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, Spacing.lg)
                .padding(.top, Spacing.sm)
                .padding(.bottom, Spacing.xxxl)
            }
        }
        .navigationTitle(language.text(.profileTitle))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .onAppear {
            profile.load(from: authState.currentUser)
            if !editingName { nameText = profile.nickname(for: authState.currentUser) ?? "" }
        }
        .task(id: selectedPhoto) {
            guard let selectedPhoto else { return }
            await preparePhoto(selectedPhoto)
        }
        .sheet(isPresented: $showCropper) {
            if let cropSource {
                AvatarCropView(image: cropSource) { cropped in
                    showCropper = false
                    Task {
                        _ = await avatarStore.save(cropped, user: authState.currentUser,
                                                   ownerKey: ownerKey, authState: authState)
                    }
                }
            }
        }
        .sheet(isPresented: $editingBirthday) { birthdayEditor }
        .alert(language.text(activeNotice?.title ?? .profileSaveFailed), isPresented: Binding(
            get: { !editingBirthday && activeNotice != nil },
            set: { if !$0 { dismissNotice() } }
        ), presenting: activeNotice) { _ in
            Button(language.text(.summaryDismiss), role: .cancel) {}
        } message: { notice in
            Text(language.text(notice.detail)).accessibilityIdentifier("personalInfo.error")
        }
    }

    private var activeNotice: ProfileNotice? { photoNotice ?? profile.notice ?? avatarStore.notice }

    private func dismissNotice() {
        if photoNotice != nil { photoNotice = nil }
        else if profile.notice != nil { profile.notice = nil }
        else { avatarStore.notice = nil }
    }

    // MARK: - Avatar + Name

    private var avatarSection: some View {
        let gender = profile.gender
        return VStack(spacing: Spacing.lg) {
            PhotosPicker(selection: $selectedPhoto, matching: .images) {
                ZStack(alignment: .bottomTrailing) {
                    ProfileAvatarView(size: 80, gender: gender, badgeAlignment: .bottomLeading)
                    Image(systemName: "camera.fill")
                        .font(.btCaption)
                        .foregroundStyle(.white)
                        .padding(7)
                        .background(Color.btPrimary)
                        .clipShape(Circle())
                }
            }
            .buttonStyle(.plain)
            .disabled(avatarStore.phase != .idle)
            .accessibilityLabel(language.text(.avatarChoose))
            .accessibilityIdentifier("personalInfo.avatarPicker")

            if avatarStore.image != nil {
                Button(role: .destructive) {
                    Task {
                        _ = await avatarStore.delete(user: authState.currentUser,
                                                     ownerKey: ownerKey, authState: authState)
                    }
                } label: {
                    Text(language.text(.avatarRemove)).frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.btDestructive)
                .font(.btCaption)
                .disabled(avatarStore.phase != .idle)
                .accessibilityIdentifier("personalInfo.avatarDelete")
            }

            if editingName {
                HStack(spacing: Spacing.sm) {
                    TextField(language.text(.profileNamePrompt), text: $nameText)
                        .font(.btHeadline)
                        .foregroundStyle(.btText)
                        .multilineTextAlignment(.center)
                        .focused($nameFieldFocused)
                        .padding(.horizontal, Spacing.lg)
                        .padding(.vertical, Spacing.sm)
                        .background(Color.btBGTertiary)
                        .clipShape(Capsule())
                        .onSubmit { saveName() }
                        .accessibilityIdentifier("personalInfo.displayNameField")

                    Button(action: saveName) {
                        Text(language.text(.historyDone))
                            .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                    }
                        .buttonStyle(.plain)
                        .font(.btCallout.weight(.medium))
                        .foregroundStyle(.btPrimary)
                        .accessibilityIdentifier("personalInfo.displayNameSave")
                }
                .padding(.horizontal, Spacing.xl)
            } else {
                let name = profile.presentedName(for: authState.currentUser, in: language)
                Button {
                    nameText = profile.nickname(for: authState.currentUser) ?? ""
                    editingName = true
                    nameFieldFocused = true
                } label: {
                    HStack(spacing: Spacing.xs) {
                        Text(name)
                            .font(.btHeadline)
                            .foregroundStyle(.btText)
                        Image(systemName: "pencil")
                            .font(.btCaption)
                            .foregroundStyle(.btTextTertiary)
                    }
                    .padding(.horizontal, Spacing.md)
                    .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(language.text(.profileEditName))
                .accessibilityValue(name)
                .accessibilityIdentifier("personalInfo.displayNameButton")
            }

            if let user = authState.currentUser, authState.isLoggedIn {
                Text("ID: \(OwnerProfileStore.shortID(user))")
                    .accessibilityIdentifier("personalInfo.accountID")
                    .font(.btCaption)
                    .foregroundStyle(.btTextTertiary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.xl)
        .background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
    }

    // MARK: - Basic Information

    private var basicInfoSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.profileBasics)).font(.btSubheadlineMedium).foregroundStyle(.btTextSecondary)
                .padding(.leading, Spacing.xs)
            VStack(spacing: 0) {
                BTCompactMenu {
                    ForEach(ProfileGender.allCases) { gender in
                        BTCompactMenuAction(gender.profileLabel(in: language)) {
                            Task { _ = await profile.setGender(gender, authState: authState) }
                        }
                    }
                } label: {
                    basicInfoRow(language.text(.profileGender), value: profile.gender == .unspecified ? language.text(.profileUnset) : profile.gender.profileLabel(in: language))
                }
                .accessibilityIdentifier("personalInfo.gender")
                Divider().padding(.leading, Spacing.lg)
                Button {
                    birthdayDraft = profile.birthDate.flatMap { ProfileBirthday.date($0) }
                        ?? Calendar(identifier: .gregorian).date(from: DateComponents(year: 2000, month: 1, day: 1))!
                    editingBirthday = true
                } label: {
                    basicInfoRow(language.text(.profileAge), value: profile.birthDate.flatMap { ProfileBirthday.age($0) }.map { language.countText(.profileAgeValue, $0) } ?? language.text(.profileUnset))
                }
                .accessibilityIdentifier("personalInfo.age")
            }
            .buttonStyle(.plain)
            .disabled(profile.isSaving)
            .background(Color.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.md))
        }
    }

    private func basicInfoRow(_ title: String, value: String) -> some View {
        HStack(spacing: Spacing.md) {
            Text(title).font(.btBody).foregroundStyle(.btText)
            Spacer(minLength: Spacing.sm)
            Text(value).font(.btSubheadline).foregroundStyle(.btTextSecondary)
            Image(systemName: BTIcon.chevronRight).font(.btFootnote).foregroundStyle(.btTextTertiary)
        }
        .padding(Spacing.lg).frame(minHeight: 56).contentShape(Rectangle())
    }

    // Only change the picker language. The region, civil date and Gregorian
    // persistence contract remain independent of the selected translation.
    private var birthdayLocale: Locale {
        var components = Locale.Components(locale: locale)
        let region = components.languageComponents.region
        components.languageComponents = Locale.Language.Components(identifier: language.rawValue)
        components.languageComponents.region = region
        return Locale(components: components)
    }

    private var birthdayEditor: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.lg) {
                    DatePicker(language.text(.profileBirthday), selection: $birthdayDraft,
                               in: Calendar(identifier: .gregorian).date(from: DateComponents(year: 1900, month: 1, day: 1))!...Date.now,
                               displayedComponents: .date)
                        .datePickerStyle(.wheel).labelsHidden()
                        .environment(\.calendar, Calendar(identifier: .gregorian))
                        .environment(\.locale, birthdayLocale)
                        .accessibilityIdentifier("personalInfo.birthDatePicker")
                    Text(language.text(.profileAgeHint))
                        .font(.btFootnote).foregroundStyle(.btTextSecondary)
                    if profile.birthDate != nil {
                        Button {
                            Task {
                                if await profile.setBirthDate(nil, authState: authState) { editingBirthday = false }
                            }
                        } label: {
                            Text(language.text(.profileClearBirthday)).frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.tint)
                        .accessibilityIdentifier("personalInfo.clearBirthday")
                    }
                }
                .padding(Spacing.lg).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
            .background(Color.btBG)
            .disabled(profile.isSaving)
            .navigationTitle(language.text(.profileDateOfBirth)).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language.text(.accountCancel)) { editingBirthday = false }.disabled(profile.isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(language.text(.historyDone)) {
                        Task {
                            if await profile.setBirthDate(ProfileBirthday.string(birthdayDraft), authState: authState) {
                                editingBirthday = false
                            }
                        }
                    }
                    .disabled(profile.isSaving)
                    .accessibilityIdentifier("personalInfo.saveBirthday")
                }
            }
        }
        .alert(language.text(.profileSaveFailed), isPresented: Binding(
            get: { profile.notice != nil },
            set: { if !$0 { profile.notice = nil } }
        ), presenting: profile.notice) { _ in
            Button(language.text(.summaryDismiss), role: .cancel) {}
        } message: { notice in
            Text(language.text(notice.detail)).accessibilityIdentifier("personalInfo.error")
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(profile.isSaving)
    }

    // MARK: - Ball Info

    private var ballInfoSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.profileMainSport))
                .font(.btSubheadlineMedium)
                .foregroundStyle(.btTextSecondary)
                .padding(.leading, Spacing.xs)

            // Older profiles can still carry nineBall. Show the stored value without
            // inventing a selection among today's four choices or rewriting the record.
            if let sport = profile.selectedSport, !PreferredSport.onboardingChoices.contains(sport) {
                Text(language.text(.profileCurrentSport)
                    .replacingOccurrences(of: "{sport}", with: sport.profileLabel(in: language)))
                    .font(.btBody)
                    .foregroundStyle(.btText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("personalInfo.currentSport")
            }

            // The same choices need more room for full game names. Keep one row
            // when it fits, then two pairs, then a single column.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Spacing.sm) { sportButtons(PreferredSport.onboardingChoices) }
                    .fixedSize(horizontal: true, vertical: false)
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    HStack(spacing: Spacing.sm) { sportButtons(Array(PreferredSport.onboardingChoices.prefix(2))) }
                    HStack(spacing: Spacing.sm) { sportButtons(Array(PreferredSport.onboardingChoices.dropFirst(2))) }
                }
                .fixedSize(horizontal: true, vertical: false)
                VStack(alignment: .leading, spacing: Spacing.sm) { sportButtons(PreferredSport.onboardingChoices) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Spacing.lg)
            .background(Color("btBGSecondary"))
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        }
    }

    // MARK: - Years Playing

    private var yearsSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.profileYears))
                .font(.btSubheadlineMedium)
                .foregroundStyle(.btTextSecondary)
                .padding(.leading, Spacing.xs)

            VStack(spacing: 0) {
                ForEach(YearsPlaying.allCases) { years in
                    Button {
                        Task<Void, Never> {
                            await profile.setYearsPlaying(years, authState: authState)
                        }
                    } label: {
                        HStack {
                            Text(years.profileLabel(in: language))
                                .font(.btBody)
                                .foregroundStyle(.btText)

                            Spacer()

                            BTSelectionIndicator(isSelected: profile.selectedYears == years)
                                .font(.btSubheadlineMedium)
                        }
                        .padding(.horizontal, Spacing.lg)
                        .padding(.vertical, Spacing.md)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(profile.selectedYears == years ? .isSelected : [])

                    if years != YearsPlaying.allCases.last {
                        Divider().padding(.leading, Spacing.lg)
                    }
                }
            }
            .background(Color("btBGSecondary"))
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        }
    }

    // MARK: - Account Binding

    private var accountBindingSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(language.text(.profileLinkedAccounts))
                .font(.btSettingsSection)
                .foregroundStyle(.btTextSecondary)
                .padding(.leading, Spacing.xs)

            VStack(spacing: 0) {
                bindingRow(
                    icon: "apple.logo",
                    title: "Apple ID",
                    provider: .apple
                )

                Divider().padding(.leading, 56)

                bindingRow(
                    icon: "message.fill",
                    title: language.text(.profileWeChat),
                    provider: .wechat
                )
            }
            .background(Color.btBGSecondary)
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        }
    }

    private func bindingRow(
        icon: String,
        title: String,
        provider: AuthProvider
    ) -> some View {
        let isBound = authState.currentUser?.linkedProviders.contains(provider) == true
        return HStack(spacing: Spacing.md) {
            Image(systemName: icon)
                .font(.btSubheadline)
                .foregroundStyle(.btText)
                .frame(width: 40)

            SettingsLabelPair(
                title: title,
                detail: language.text(isBound ? .accountLinked : .profileNotLinked),
                detailColor: isBound ? .btPrimary : .btTextTertiary
            )
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(language.text(isBound ? .accountLinked : .profileNotLinked))
        .accessibilityIdentifier("personalInfo.binding.\(provider.rawValue)")
    }

    // MARK: - Actions

    private func saveName() {
        let submitted = nameText
        let trimmed = submitted.trimmingCharacters(in: .whitespacesAndNewlines)
        Task {
            if await profile.saveDisplayName(trimmed, authState: authState) {
                // A new edit may have arrived while the server confirmed the previous one.
                guard nameText == submitted else { return }
                nameText = profile.nickname(for: authState.currentUser) ?? ""
                editingName = false
                nameFieldFocused = false
            }
        }
    }

    private func sportButtons(_ choices: [PreferredSport]) -> some View {
        ForEach(choices) { sport in
            let selected = profile.selectedSport == sport
            Button {
                Task<Void, Never> { await profile.setPreferredSport(sport, authState: authState) }
            } label: {
                Text(sport.profileLabel(in: language))
                    .font(selected ? .btSubheadlineSemibold : .btSubheadlineMedium)
                    .foregroundStyle(selected ? .white : .btTextSecondary)
                    .padding(.horizontal, Spacing.md)
                    .frame(minHeight: 36)
                    .background(selected ? Color.btPrimary : .btBGSecondary, in: Capsule())
                    .overlay(Capsule().stroke(selected ? .clear : Color.btSeparator, lineWidth: 1))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selected ? .isSelected : [])
        }
    }

    private func preparePhoto(_ item: PhotosPickerItem) async {
        defer { if selectedPhoto == item { selectedPhoto = nil } }
        do {
            let data = try await item.loadTransferable(type: Data.self)
            guard !Task.isCancelled, selectedPhoto == item else { return }
            guard let data, let image = UIImage(data: data) else {
                photoNotice = ProfileNotice(.avatarReadFailed, .avatarReadOther)
                return
            }
            cropSource = image
            showCropper = true
        } catch {
            guard !Task.isCancelled, selectedPhoto == item else { return }
            photoNotice = ProfileNotice(photoError: error)
        }
    }
}

extension ProfileNotice {
    init?(photoError error: Error) {
        switch error {
        case PHPhotosError.userCancelled: return nil
        case PHPhotosError.accessRestricted, PHPhotosError.accessUserDenied, CocoaError.fileReadNoPermission:
            self.init(.avatarReadFailed, .avatarPhotoAccess)
        default:
            self.init(.avatarReadFailed, error: error)
        }
    }
}

#Preview("Personal Info - Guest") {
    NavigationStack {
        PersonalInfoView(ownerKey: DeviceGuestIdentity.ownerKey(),
                         profile: OwnerProfileStore(ownerKey: DeviceGuestIdentity.ownerKey()))
            .environmentObject(AuthState())
            .environmentObject(AvatarStore.shared)
    }
}

#Preview("Personal Info - Logged In") {
    let state = AuthState()
    state.login(user: AppUser(id: "abc12345678", provider: .apple, displayName: "台球小王子"))
    return NavigationStack {
        PersonalInfoView(ownerKey: OwnerKey.account("abc12345678"),
                         profile: OwnerProfileStore(ownerKey: OwnerKey.account("abc12345678")))
            .environmentObject(state)
            .environmentObject(AvatarStore.shared)
    }
}

#Preview("Personal Info - Dark") {
    let state = AuthState()
    state.login(user: AppUser(id: "abc12345678", provider: .apple, displayName: "台球小王子"))
    return NavigationStack {
        PersonalInfoView(ownerKey: OwnerKey.account("abc12345678"),
                         profile: OwnerProfileStore(ownerKey: OwnerKey.account("abc12345678")))
            .environmentObject(state)
            .environmentObject(AvatarStore.shared)
    }
    .preferredColorScheme(.dark)
}
