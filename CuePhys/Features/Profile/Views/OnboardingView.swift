import SwiftUI

struct OnboardingView: View {
    var onFinish: (() -> Void)? = nil
    var initialPage: Int = 0
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cueLanguage) private var language
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type
    @State private var currentPage = 0
    @StateObject private var playback = BrandPlayback()

    private struct Chapter {
        let topic: CueLanguage.Key
        let title: CueLanguage.Key
        let body: CueLanguage.Key
    }

    private let chapters: [Chapter] = [
        Chapter(topic: .introAim, title: .introFilmAimTitle, body: .introFilmAimBody),
        Chapter(topic: .introSeparation, title: .introFilmSeparationTitle, body: .introFilmSeparationBody),
        Chapter(topic: .introSpin, title: .introFilmSpinTitle, body: .introFilmSpinBody),
        Chapter(topic: .introPosition, title: .introFilmPositionTitle, body: .introFilmPositionBody),
        Chapter(topic: .introRunout, title: .introFilmRunoutTitle, body: .introFilmRunoutBody),
        Chapter(topic: .introPlans, title: .introFilmPlansTitle, body: .introFilmPlansBody)
    ]

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let wide = w > h && w >= 640
            let inset = min(48, w * 0.065)
            let panel = wide ? w * 0.44 : w
            let tablet = panel > 432 && h >= 750 && !type.isAccessibilitySize
            let short = h < 700 || type.isAccessibilitySize
            let filmHeight = wide ? h : h * (short ? 0.57 : 0.65)
            ZStack(alignment: .topLeading) {
                RadialGradient(colors: [Color(red: 0.102, green: 0.42, blue: 0.235),
                                        Color(red: 0.027, green: 0.227, blue: 0.153), CueBrand.deep],
                               center: UnitPoint(x: 0.42, y: 0.26), startRadius: 0, endRadius: max(w, h) * 0.72)
                    .ignoresSafeArea()
                film(wide: wide)
                    .frame(width: wide ? w * 0.60 : w, height: filmHeight)
                VStack(spacing: 0) {
                    if wide { Spacer(minLength: 0) }
                    ViewThatFits(in: .vertical) {
                        story(tablet: tablet).fixedSize(horizontal: false, vertical: true)
                        ScrollView { story(tablet: tablet) }
                    }
                    Spacer(minLength: 0)
                    footer.padding(.bottom, tablet ? 24 : 0)
                }
                .padding(.horizontal, wide ? inset * 0.70 : inset)
                .frame(maxWidth: 640)
                .frame(width: panel, height: max(0, h - (wide ? 54 : filmHeight - 30)))
                .position(x: w - panel / 2, y: h / 2 + (wide ? 54 : filmHeight - 30) / 2)
                header.padding(.horizontal, inset).padding(.top, 6)
            }
            .contentShape(Rectangle())
            .simultaneousGesture(DragGesture(minimumDistance: 28).onEnded { gesture in
                let delta = gesture.translation
                guard abs(delta.width) > max(52, abs(delta.height) * 1.5) else { return }
                select(currentPage + (delta.width < 0 ? 1 : -1))
            })
        }
        .padding(.bottom, 12)
        .background(CueBrand.deep.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear { currentPage = min(chapters.count - 1, max(0, initialPage)) }
    }

    private var filmName: String {
        let number = String(format: "%02d", currentPage + 1)
        // Only the final film contains a recording of the localized course UI.
        return currentPage == 5 && language != .simplified ? number + "-" + language.rawValue : number
    }

    private func film(wide: Bool) -> some View {
        BrandFilm(name: filmName, playback: playback)
            .ignoresSafeArea(edges: .top)
            .overlay(LinearGradient(colors: [.black.opacity(0.6), .clear, .clear, .clear],
                                    startPoint: .top, endPoint: .bottom).ignoresSafeArea(edges: .top))
            .mask(LinearGradient(stops: [
                .init(color: .black, location: playback.overhead ? 0.89 : 0.72),
                .init(color: .clear, location: 1)
            ], startPoint: wide ? .leading : .top, endPoint: wide ? .trailing : .bottom)
                .ignoresSafeArea(edges: .top))
            .contentShape(Rectangle())
            .onTapGesture { playback.toggle() }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(language.text(chapters[currentPage].title))
            .accessibilityIdentifier("onboarding.image.\(currentPage)")
    }

    private var header: some View {
        HStack {
            if currentPage == 0 {
                CueBrand.mark(42)
            } else {
                Button { select(currentPage - 1) } label: {
                    Image(systemName: "chevron.left").frame(width: 44, height: 44)
                }
                .background(.black.opacity(0.28), in: Circle())
                .accessibilityLabel(language.text(.back))
                .accessibilityIdentifier("onboarding.back")
            }
            Spacer()
            Button(language.text(language == .simplified ? .introSkip : .introSkipTour), action: finish)
                .font(.subheadline.weight(.semibold)).padding(.horizontal, 16)
                .frame(minHeight: 44).background(.black.opacity(0.28), in: Capsule())
                .accessibilityIdentifier("onboarding.skip")
        }.buttonStyle(.plain).foregroundStyle(CueBrand.paper)
    }

    private func story(tablet: Bool) -> some View {
        let chapter = chapters[currentPage]
        let action = language.text(playback.playing ? .introClipPause : (playback.ended ? .introClipReplay : .introClipPlay))
        return VStack(alignment: .leading, spacing: tablet ? 18 : 10) {
            HStack(spacing: 9) {
                Text(String(format: "%02d", currentPage + 1)).monospacedDigit()
                Rectangle().fill(CueBrand.mint.opacity(0.5)).frame(width: 22, height: 1)
                Text(language.text(currentPage == 4 ? .introDailyChallenge : chapter.topic))
                Spacer(minLength: 0)
                if currentPage == 4 {
                    Button(language.text(playback.overhead ? .introClipFollow : .introClipOverhead)) {
                        playback.changeAngle(autoplay: !reduceMotion)
                    }.padding(.horizontal, 12).frame(minHeight: 44)
                        .background(.white.opacity(0.09), in: Capsule())
                        .accessibilityIdentifier("onboarding.angle")
                }
                Button { playback.toggle() } label: {
                    Image(systemName: playback.playing ? "pause.fill" : (playback.ended ? "arrow.counterclockwise" : "play.fill"))
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.09), in: Circle())
                        .overlay(Circle().strokeBorder(.white.opacity(0.18)))
                }
                .accessibilityLabel(action)
                .accessibilityIdentifier("onboarding.playback")
            }.foregroundStyle(CueBrand.mint).font(tablet ? .headline : .subheadline.weight(.semibold)).buttonStyle(.plain)
            Text(language.text(chapter.title))
                .font(tablet ? .system(size: currentPage == 1 ? 44 : 49, weight: .bold) : .largeTitle.bold())
                .tracking(tablet ? -1.2 : -0.7).minimumScaleFactor(0.78)
                .foregroundStyle(CueBrand.paper).accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("onboarding.title.\(currentPage)")
            Text(language.text(chapter.body)).font(tablet ? .title2 : .body).lineSpacing(tablet ? 8 : 5).foregroundStyle(CueBrand.paper.opacity(0.78))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("onboarding.message.\(currentPage)")
        }
    }

    private var footer: some View {
        VStack(spacing: 0) {
            HStack(spacing: 5) {
                ForEach(chapters.indices, id: \.self) { page in
                    Button { select(page) } label: {
                        Capsule().fill(page == currentPage ? Color.white : (page < currentPage ? CueBrand.mint : Color.white.opacity(0.2)))
                            .frame(height: 3).frame(height: 44).contentShape(Rectangle())
                    }.accessibilityLabel(language.progress(.introStep, index: page + 1, count: chapters.count))
                        .accessibilityAddTraits(page == currentPage ? .isSelected : [])
                }
            }.buttonStyle(.plain)
            Button {
                if currentPage == chapters.count - 1 { finish() } else { select(currentPage + 1) }
            } label: {
                Text(language.text(currentPage < chapters.count - 1 ? .introContinue : (onFinish == nil ? .introGetStarted : .introAboutYou)))
                    .padding(.horizontal, 36).frame(maxWidth: .infinity)
                    .overlay(alignment: .trailing) {
                        Image(systemName: "arrow.right").accessibilityHidden(true).padding(.trailing, 20)
                    }
            }.buttonStyle(IntroPrimaryButtonStyle()).accessibilityIdentifier("onboarding.continue")
        }
    }

    private func select(_ page: Int) {
        guard chapters.indices.contains(page) else { return }
        withAnimation(reduceMotion ? nil : BTMotion.easeInOutChrome) { currentPage = page }
    }

    private func finish() { if let onFinish { onFinish() } else { dismiss() } }
}

#Preview { OnboardingView() }
