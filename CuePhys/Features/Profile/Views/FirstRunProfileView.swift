import SwiftUI

struct FirstRunProfileView: View {
    let ownerKey: String
    let onFinish: () -> Void
    var onBackToIntroduction: (() -> Void)? = nil
    @Environment(\.cueLanguage) private var language
    @EnvironmentObject private var authState: AuthState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var draft = InitialProfileDraft()
    @State private var step: Step = .sport
    @State private var notice: ProfileNotice?
    @State private var isPagingDrag = false
    @State private var confirmingAge = false
    private enum Step: Int, CaseIterable {
        case sport, years, gender, ageBand
        var question: CueLanguage.Key {
            switch self {
            case .sport: .profileIntroSport
            case .years: .profileIntroYears
            case .gender: .profileIntroGender
            case .ageBand: .profileIntroAge
            }
        }
    }

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 0) {
                HStack {
                    IntroBackButton(action: back).labelStyle(.iconOnly)
                        .background(.black.opacity(0.18), in: Circle())
                        .accessibilityIdentifier("firstRun.back")
                    Spacer()
                    Button(language.text(.introSkip)) {
                        if step == .ageBand { draft.ageBand = nil }
                        advance()
                    }
                    .buttonStyle(.plain).padding(.horizontal, 16).frame(minHeight: 44)
                    .background(.black.opacity(0.18), in: Capsule())
                    .accessibilityIdentifier("firstRun.skip")
                }.padding(.horizontal, 24).padding(.vertical, 8).foregroundStyle(CueBrand.paper)
                IntroPager(selection: step.rawValue, count: Step.allCases.count,
                           onSwipeForward: { if step != .ageBand { advance() } },
                           onSwipeBack: back,
                           onDragActivity: { isPagingDrag = $0 }) { index in
                    let page = Step(rawValue: index)!
                    VStack(alignment: .leading, spacing: 0) {
                        Text(language.progress(.profileIntroProgress, index: page.rawValue + 1, count: Step.allCases.count))
                            .font(.subheadline.weight(.semibold)).foregroundStyle(CueBrand.mint)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 28)
                            .accessibilityIdentifier("firstRun.profileTitle")
                        GeometryReader { area in
                            ScrollView {
                                VStack(spacing: 0) {
                                    HStack(spacing: 6) {
                                        Text(language.text(page.question)).font(.title.bold()).foregroundStyle(CueBrand.paper)
                                            .fixedSize(horizontal: false, vertical: true)
                                        Spacer(minLength: 0)
                                        let size = min(104, area.size.width * 0.20)
                                        BrandPoster(name: ["1", "8", "3", "9"][index], fit: true)
                                            .frame(width: size, height: size)
                                            .shadow(color: .black.opacity(0.28), radius: 8, y: 8)
                                    }.padding(.vertical, 10)
                                    if page == .ageBand {
                                        Text(language.text(.ageNotice))
                                            .font(.subheadline)
                                            .foregroundStyle(CueBrand.paper)
                                            .fixedSize(horizontal: false, vertical: true)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .padding(.bottom, Spacing.lg)
                                            .accessibilityIdentifier("firstRun.ageNotice")
                                    }
                                    choices(for: page)
                                    if let notice {
                                        Text(language.text(notice.detail)).font(.btFootnote).foregroundStyle(.btDestructive)
                                            .padding(.top, 16).accessibilityIdentifier("firstRun.error")
                                    }
                                }.padding(.horizontal, 28).frame(minHeight: area.size.height, alignment: .top)
                            }
                        }
                    }
                }
                IntroProgress(count: Step.allCases.count, selection: step.rawValue).padding(.vertical, 16)
                Group {
                    if step == .ageBand {
                        Button(language.text(.introContinue)) {
                            if draft.ageBand == nil { advance() }
                            else { confirmingAge = true }
                        }
                            .buttonStyle(IntroPrimaryButtonStyle())
                            .accessibilityIdentifier("firstRun.start")
                    } else {
                        Color.clear.frame(height: 56).accessibilityHidden(true)
                    }
                }.padding(.horizontal, 28).padding(.bottom, 16)
            }.frame(maxWidth: 600).frame(width: geometry.size.width, height: geometry.size.height)
        }
        .background(FirstRunProfileBackground()).preferredColorScheme(.dark)
        .alert(language.text(.ageBandConfirm), isPresented: $confirmingAge, presenting: draft.ageBand) { _ in
            Button(language.text(.ageBandEdit), role: .cancel) {}
            Button(language.text(.ageAccept)) { advance() }
        } message: { band in
            Text(band == .under14 ? ageLabel(band) + "\n\n" + language.text(.syncGuestLocalOnly) : ageLabel(band))
        }
    }

    @ViewBuilder private func choices(for page: Step) -> some View {
        switch page {
        case .sport:
            optionList(PreferredSport.onboardingChoices, selected: draft.preferredSport, id: "sport", title: { $0.profileLabel(in: language) }) {
                draft.preferredSport = $0; advance()
            }
        case .years:
            optionList(YearsPlaying.allCases, selected: draft.yearsPlaying, id: "years", title: { $0.profileLabel(in: language) }) {
                draft.yearsPlaying = $0; advance()
            }
        case .gender:
            optionList([ProfileGender.male, .female, .unspecified], selected: draft.gender, id: "gender",
                       title: { $0 == .unspecified ? language.text(.profileIntroPrivate) : $0.profileLabel(in: language) }) {
                draft.gender = $0; advance()
            }
        case .ageBand:
            optionList(ProfileAgeBand.allCases, selected: draft.ageBand, id: "ageBand",
                       rowHeight: 48, spacing: 8, title: ageLabel) {
                draft.ageBand = $0
            }
        }
    }

    private func ageLabel(_ band: ProfileAgeBand) -> String {
        switch band {
        case .under14: return language.text(.profileUnderFourteen)
        case .over55: return language.text(.profileOverFiftyFive)
        default:
            return language.text(.profileAgeRange)
                .replacingOccurrences(of: "{range}", with: band.rawValue.replacingOccurrences(of: "-", with: "–"))
        }
    }

    private func optionList<Value: RawRepresentable & Hashable>(
        _ options: [Value], selected: Value?, id: String,
        rowHeight: CGFloat = 64, spacing: CGFloat = 14, title: @escaping (Value) -> String,
        choose: @escaping (Value) -> Void
    ) -> some View where Value.RawValue == String {
        VStack(spacing: spacing) {
            ForEach(options, id: \.self) { option in
                Button {
                    guard !isPagingDrag else { return }
                    choose(option)
                } label: {
                    HStack {
                        Text(title(option)).font(.btBodyMedium).foregroundStyle(.btText)
                        Spacer()
                        BTSelectionIndicator(isSelected: selected == option)
                    }
                        .padding(.horizontal, 16).frame(maxWidth: .infinity, minHeight: rowHeight)
                        .background(Color.white.opacity(selected == option ? 0.17 : 0.055), in: RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(selected == option ? CueBrand.mint : Color.white.opacity(0.15)))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityIdentifier("firstRun.\(id).\(option.rawValue)")
                    .accessibilityValue(selected == option ? language.text(.selected) : language.text(.notSelected))
                    .accessibilityAddTraits(selected == option ? .isSelected : [])
            }
        }
    }

    private func advance() {
        notice = nil
        if step == .ageBand {
            let profile = OwnerProfileStore(ownerKey: ownerKey)
            if profile.saveInitialProfile(draft, authState: authState) { onFinish() }
            else { notice = profile.notice }
        } else {
            withAnimation(reduceMotion ? nil : BTMotion.easeInOutChrome) {
                step = Step(rawValue: step.rawValue + 1)!
            }
        }
    }

    private func back() {
        if let previous = Step(rawValue: step.rawValue - 1) {
            withAnimation(reduceMotion ? nil : BTMotion.easeInOutChrome) { step = previous }
        }
        else { onBackToIntroduction?() }
    }
}

private struct FirstRunProfileBackground: View {
    var body: some View {
        GeometryReader { area in
            let width = area.size.width
            let height = area.size.height
            ZStack(alignment: .bottom) {
                LinearGradient(
                    colors: [Color(red: 0.017, green: 0.106, blue: 0.085),
                             Color(red: 0.019, green: 0.242, blue: 0.162),
                             CueBrand.deep],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )

                // Keep the 5:4 artwork below the questions and limit its height in wide windows.
                BrandPoster(name: "pro")
                    .frame(width: width, height: min(width * 0.8, height * 0.65))
                    .mask(LinearGradient(
                        stops: [.init(color: .clear, location: 0),
                                .init(color: .black, location: 0.34),
                                .init(color: .black, location: 0.66),
                                .init(color: .clear, location: 1)],
                        startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.89)
                    ))
                    .opacity(height < 800 ? 0.14 : 0.35)
                    .offset(y: -min(72, height * 0.065))

                LinearGradient(
                    colors: [.clear, CueBrand.deep.opacity(0.92)],
                    startPoint: UnitPoint(x: 0.5, y: 0.74), endPoint: UnitPoint(x: 0.5, y: 0.89)
                )
            }
            .frame(width: width, height: height)
            .clipped()
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#Preview {
    FirstRunProfileView(ownerKey: "guest:preview", onFinish: {})
        .environmentObject(AuthState())
}
