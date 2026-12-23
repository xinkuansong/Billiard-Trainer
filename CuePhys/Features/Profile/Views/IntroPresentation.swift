import SwiftUI

struct IntroBackground: View {
    var body: some View {
        CueBrand.backdrop.ignoresSafeArea().accessibilityHidden(true)
    }
}

struct IntroProgress: View {
    @Environment(\.cueLanguage) private var language
    let count: Int
    let selection: Int
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { index in
                Capsule().fill(index == selection ? CueBrand.mint : Color.white.opacity(0.22))
                    .frame(height: 3)
            }
        }.padding(.horizontal, 28).accessibilityElement(children: .ignore)
            .accessibilityLabel(language.progress(.introStep, index: selection + 1, count: count))
    }
}

struct IntroPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.btBodyMedium).foregroundStyle(CueBrand.deep)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(CueBrand.paper, in: Capsule())
            .contentShape(Rectangle()).opacity(configuration.isPressed ? 0.75 : 1)
    }
}

struct IntroWelcomeView: View {
    var percentage: Int = 0
    var onFilmEnded: () -> Void = {}
    @Environment(\.cueLanguage) private var language
    @StateObject private var playback = BrandPlayback()

    var body: some View {
        GeometryReader { canvas in
            let w = canvas.size.width
            let h = canvas.size.height
            let wide = w > h
            let type = min(56, w * 0.096, h * (wide ? 0.052 : 0.045))
            ZStack {
                RadialGradient(colors: [
                    Color(red: 0.13, green: 0.51, blue: 0.29),
                    Color(red: 0.08, green: 0.36, blue: 0.21),
                    Color("BrandLaunch"), Color(red: 0.02, green: 0.18, blue: 0.11)
                ], center: .center, startRadius: 0, endRadius: max(w, h) * 0.62)
                BrandFilm(name: "strike", playback: playback, opening: true)
                    .onChange(of: playback.ended) { _, ended in
                        if ended { onFilmEnded() }
                    }
                    .frame(width: w, height: h * (wide ? 0.68 : 0.55))
                    .mask(LinearGradient(stops: [
                        .init(color: .clear, location: 0), .init(color: .black, location: 0.21),
                        .init(color: .black, location: 0.78), .init(color: .clear, location: 1)
                    ], startPoint: .top, endPoint: .bottom))
                    .position(x: w / 2, y: h * 0.585)
                VStack(spacing: 0) {
                    CueBrand.mark(type * 2.3)
                    Text(verbatim: "CuePhys")
                        .accessibilityLabel(language.text(.introHeader).replacingOccurrences(of: "{app}", with: AppMetadata.displayName))
                        .font(.system(size: type, weight: .heavy)).tracking(-0.05 * type)
                }
                .position(x: w / 2, y: h * (wide ? 0.20 : 0.23))
                Text(language.text(.introSlogan))
                    .accessibilityIdentifier("startup.slogan")
                    .font(.system(size: min(24, max(15, type * 0.48)), weight: .medium))
                    .tracking(1).multilineTextAlignment(.center).padding(.horizontal, 24)
                    .position(x: w / 2, y: min(h * 0.856, h - 86))
                let width = min(300, max(144, w * 0.43))
                let baseline = h - min(80, max(38, h * (wide ? 0.05 : 0.069)))
                ProgressView(value: Double(percentage), total: 100)
                    .progressViewStyle(.linear).tint(CueBrand.mint)
                    .frame(width: width)
                    .accessibilityLabel(language.text(.introLoading))
                    .accessibilityValue("\(percentage)%")
                    .accessibilityIdentifier("startup.progress")
                    .position(x: w / 2, y: baseline)
                Text("\(percentage)%").font(.footnote.monospacedDigit())
                    .foregroundStyle(CueBrand.paper.opacity(0.78))
                    .position(x: (w + width) / 2 + 34, y: baseline)
                    .accessibilityHidden(true)
            }.foregroundStyle(CueBrand.paper)
        }
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("intro.welcome")
    }
}


#Preview { IntroWelcomeView() }

/// Button and swipe navigation share the same page state and retain each page's scroll position.
struct IntroPager<Content: View>: View {
    @GestureState private var dragActive = false
    let selection: Int
    let count: Int
    let onSwipeForward: () -> Void
    let onSwipeBack: () -> Void
    var onDragActivity: (Bool) -> Void = { _ in }
    @ViewBuilder let content: (Int) -> Content

    var body: some View {
        GeometryReader { viewport in
            HStack(spacing: 0) {
                ForEach(0..<count, id: \.self) { page in
                    content(page)
                        .frame(width: viewport.size.width, height: viewport.size.height)
                        .allowsHitTesting(page == selection)
                        .accessibilityHidden(page != selection)
                }
            }
            .offset(x: -CGFloat(selection) * viewport.size.width)
        }
        .clipped()
        .contentShape(Rectangle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 24)
                .updating($dragActive) { _, active, _ in active = true }
                .onChanged { _ in onDragActivity(true) }
                .onEnded { value in
                    // A simultaneous drag can also end a child Button press. Keep
                    // selection suppressed until this touch event has been delivered.
                    DispatchQueue.main.async { onDragActivity(false) }
                    // Require a deliberate horizontal swipe. Vertical scrolling and the
                    // birthday wheels continue to receive their native gestures.
                    let movement = value.translation
                    guard abs(movement.width) >= 60,
                          abs(movement.width) > abs(movement.height) * 1.5 else { return }
                    if movement.width < 0 { onSwipeForward() }
                    else { onSwipeBack() }
                }
        )
        .onChange(of: dragActive) { _, active in
            // GestureState also resets when the system cancels a gesture.
            if !active { DispatchQueue.main.async { onDragActivity(false) } }
        }
    }
}

struct IntroBackButton: View {
    @Environment(\.cueLanguage) private var language
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(language.text(.back), systemImage: "chevron.left")
                .font(.btFootnote14)
                .foregroundStyle(CueBrand.paper)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(language.text(.back))
    }
}
