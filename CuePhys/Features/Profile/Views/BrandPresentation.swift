import AVFoundation
import SwiftUI

enum CueBrand {
    static let deep = Color(red: 0.024, green: 0.122, blue: 0.098)
    static let paper = Color(red: 0.98, green: 0.98, blue: 0.95)
    static let gold = Color(red: 0.95, green: 0.84, blue: 0.60)
    static let mint = Color(red: 0.68, green: 0.94, blue: 0.79)
    static let backdrop = LinearGradient(
        colors: [Color(red: 0.02, green: 0.21, blue: 0.14), Color(red: 0.09, green: 0.37, blue: 0.22),
                 Color(red: 0.025, green: 0.19, blue: 0.13)],
        startPoint: .top, endPoint: .bottom)
    static let champagne = LinearGradient(
        colors: [Color(red: 1, green: 0.94, blue: 0.78), gold, Color(red: 0.90, green: 0.73, blue: 0.48)],
        startPoint: .topLeading, endPoint: .bottomTrailing)

    static func resource(_ name: String, _ ext: String) -> URL? {
        Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "BrandFilms")
    }

    static func mark(_ width: CGFloat, premium: Bool = false) -> some View {
        Image("BrandLogoMark").renderingMode(.template).resizable().scaledToFit()
            .foregroundStyle(premium ? AnyShapeStyle(champagne) : AnyShapeStyle(Color.white))
            .frame(width: width, height: width).accessibilityHidden(true)
    }
}

struct BrandPoster: View {
    let name: String
    var fit = false
    @State private var picture: UIImage?

    var body: some View {
        GeometryReader { area in
            if let picture {
                Image(uiImage: picture).resizable()
                    .aspectRatio(contentMode: fit ? .fit : .fill)
                    .frame(width: area.size.width, height: area.size.height)
                    .clipped()
            }
        }
        .accessibilityHidden(true)
        .onAppear(perform: load)
        .onChange(of: name) { _, _ in load() }
    }

    private func load() {
        picture = (CueBrand.resource(name, "jpg") ?? CueBrand.resource(name, "png")).flatMap { UIImage(contentsOfFile: $0.path) }
    }
}

private final class FilmLayerView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var video: AVPlayerLayer { layer as! AVPlayerLayer }
}

private struct FilmSurface: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> FilmLayerView {
        let view = FilmLayerView()
        view.video.videoGravity = .resizeAspectFill
        view.video.player = player
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: FilmLayerView, context: Context) {
        if view.video.player !== player { view.video.player = player }
    }

    static func dismantleUIView(_ view: FilmLayerView, coordinator: ()) {
        view.video.player = nil
    }
}

/// Exactly one current item per visible surface. Never changes the app audio session.
@MainActor
final class BrandPlayback: ObservableObject {
    @Published private(set) var player: AVPlayer?
    @Published private(set) var playing = false
    @Published private(set) var ended = false
    @Published private(set) var overhead = false
    @Published private(set) var started = false
    private var wantsPlayback = false
    private var foreground = true
    private var observer: NSObjectProtocol?
    private var current: String?

    func open(_ name: String, autoplay: Bool, active: Bool) {
        if current == name {
            setActive(active)
            return
        }
        close()
        guard let url = CueBrand.resource(name, "mp4") else { return }
        let video = AVPlayer(url: url)
        video.isMuted = true
        video.actionAtItemEnd = .pause
        player = video
        current = name
        wantsPlayback = autoplay
        observer = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: video.currentItem, queue: .main
        ) { [weak self, weak video] _ in
            Task { @MainActor in
                guard let self, let video, self.player === video else { return }
                self.ended = true
                self.pause()
            }
        }
        setActive(active)
    }

    func setActive(_ active: Bool) {
        foreground = active
        playing = player != nil && active && wantsPlayback && !overhead
        if playing { started = true; player?.play() } else { player?.pause() }
    }

    func pause() {
        wantsPlayback = false
        setActive(foreground)
    }

    func toggle() {
        if overhead || ended {
            overhead = false
            ended = false
            player?.seek(to: .zero)
            wantsPlayback = true
        } else {
            wantsPlayback.toggle()
        }
        setActive(foreground)
    }

    func changeAngle(autoplay: Bool) {
        overhead.toggle()
        if !overhead {
            player?.seek(to: .zero)
            ended = false
        }
        wantsPlayback = !overhead && autoplay
        setActive(foreground)
    }

    func close() {
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        player = nil
        started = false
        playing = false
        ended = false
        overhead = false
        wantsPlayback = false
        current = nil
    }

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
    }
}

private struct BrandFilmVisibilityKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    var brandFilmVisible: Bool {
        get { self[BrandFilmVisibilityKey.self] }
        set { self[BrandFilmVisibilityKey.self] = newValue }
    }
}

struct BrandFilm: View {
    @Environment(\.brandFilmVisible) private var visible
    let name: String
    @ObservedObject var playback: BrandPlayback
    var opening = false
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            BrandPoster(name: opening ? (reduceMotion ? "quiet" : "start") : name)
            if let video = playback.player, playback.started, !playback.overhead,
               (opening && !reduceMotion) || (!opening && !playback.ended) {
                FilmSurface(player: video).accessibilityHidden(true)
            }
            if playback.overhead {
                CueBrand.deep
                BrandPoster(name: "table", fit: true).padding(.vertical, 28)
            }
        }
        .clipped()
        .onAppear(perform: load)
        .onChange(of: name) { _, _ in load() }
        .onChange(of: visible) { _, showing in
            if showing { load() } else { playback.close() }
        }
        .onChange(of: phase) { _, value in playback.setActive(value == .active) }
        .onChange(of: reduceMotion) { _, reduced in
            if reduced { playback.close(); load() }
            else if opening { load() }
        }
        .onDisappear { playback.close() }
    }

    private func load() {
        guard visible, !opening || !reduceMotion else { return }
        playback.open(name, autoplay: !reduceMotion, active: phase == .active)
    }
}
