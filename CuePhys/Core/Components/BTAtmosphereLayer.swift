import SwiftUI
import UIKit

/// Bundle still-life. Tab bands keep a color wash; plan / practice / template
/// cards show the photo (v46 D-v46-1) plus an optional neutral scrim for type.
struct BTAtmosphereLayer: View {
    enum Crop: Equatable {
        case list
        case hero
    }

    let imageName: String
    let pair: CoverPalette.Pair
    var crop: Crop = .list
    var showsBottomScrim: Bool = false
    var showsColorWash: Bool = true
    var showsNeutralScrim: Bool = false
    @Environment(\.colorScheme) private var colorScheme

    init(
        imageName: String,
        pair: CoverPalette.Pair,
        crop: Crop = .list,
        showsBottomScrim: Bool = false,
        showsColorWash: Bool = true,
        showsNeutralScrim: Bool = false
    ) {
        self.imageName = imageName
        self.pair = pair
        self.crop = crop
        self.showsBottomScrim = showsBottomScrim
        self.showsColorWash = showsColorWash
        self.showsNeutralScrim = showsNeutralScrim
    }

    init(
        image: AtmosphereImage,
        pair: CoverPalette.Pair,
        crop: Crop = .list,
        showsBottomScrim: Bool = false,
        showsColorWash: Bool = true,
        showsNeutralScrim: Bool = false
    ) {
        self.init(
            imageName: image.imageName,
            pair: pair,
            crop: crop,
            showsBottomScrim: showsBottomScrim,
            showsColorWash: showsColorWash,
            showsNeutralScrim: showsNeutralScrim
        )
    }

    init(
        key: AtmosphereKey,
        pair: CoverPalette.Pair,
        crop: Crop = .list,
        showsBottomScrim: Bool = false
    ) {
        self.init(
            imageName: key.imageName,
            pair: pair,
            crop: crop,
            showsBottomScrim: showsBottomScrim,
            showsColorWash: true,
            showsNeutralScrim: false
        )
    }

    init(
        key: AtmosphereKey,
        style: CoverPalette.PlanStyle,
        crop: Crop = .list,
        showsBottomScrim: Bool = false
    ) {
        self.init(
            key: key,
            pair: CoverPalette.Pair(top: style.top, bottom: style.bottom),
            crop: crop,
            showsBottomScrim: showsBottomScrim
        )
    }

    var body: some View {
        ZStack {
            if let photo = UIImage(named: imageName) {
                photoLayer(photo)
                if showsColorWash {
                    colorWash
                }
                if showsNeutralScrim {
                    Color.black.opacity(neutralScrimOpacity)
                }
            } else {
                fallbackGradient
            }

            if showsBottomScrim {
                LinearGradient(
                    colors: [.clear, .black.opacity(0.45)],
                    startPoint: .center,
                    endPoint: .bottom
                )
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }

    private var fallbackGradient: some View {
        LinearGradient(
            colors: [pair.top, pair.bottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var colorWash: some View {
        LinearGradient(
            colors: [pair.top, pair.bottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .opacity(0.58)
    }

    /// Native poster covers use a calibrated light veil; Dark Mode retains its
    /// existing two-point increment. No hue wash is added to the photography.
    private var neutralScrimOpacity: Double {
        let base = BTAtmosphereToneProfile.scrimOpacity(for: imageName)
        return min(base + (colorScheme == .dark ? 0.02 : 0), 0.30)
    }

    private func photoLayer(_ image: UIImage) -> some View {
        GeometryReader { geo in
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(
                    width: geo.size.width,
                    height: geo.size.height,
                    alignment: cropAlignment
                )
                .clipped()
        }
    }

    private var cropAlignment: Alignment {
        switch crop {
        case .list: return .center
        case .hero:
            // 横版海报将球组留在中心安全区，宽屏裁去上下边缘。
            return AtmosphereCatalog.planHeroImageNames.contains(imageName) ? .center : .top
        }
    }
}

enum BTAtmosphereToneProfile {
    // The native poster collection shares one exposure/lighting recipe.
    // A light neutral scrim preserves the cloth brightness and badge contrast.
    // Tab motifs and unknown-image fallbacks retain their existing treatment.
    static func scrimOpacity(for imageName: String) -> Double {
        if CoverArtKey(rawValue: imageName) != nil || AtmosphereCatalog.planHeroImageNames.contains(imageName) {
            return 0.08
        }
        return 0.12
    }
}
