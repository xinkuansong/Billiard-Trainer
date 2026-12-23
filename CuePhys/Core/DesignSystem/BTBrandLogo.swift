import SwiftUI

/// CuePhys F5 掠风贯通版。与 AppIcon 共用 CP、球杆和圆环球的矢量轮廓。
/// 母稿见 `docs/design/cuephys-brand/F5-icon.svg`。
/// `BrandLogoMark` 采用透明底，浅色模式为 #1A6B3C，深色模式为 #25A25A。
struct BTBrandLogo: View {
    enum Style {
        /// 仅图形，透明背景。用于角标、最小尺寸。
        case markOnly
        /// 图形嵌入 22.37% squircle 圆角方块底。用于 hero 大尺寸。
        case onTile
        /// 图形嵌入圆形底。用于头像类场景。
        case onDisc
    }

    var size: CGFloat = 80
    var style: Style = .onTile

    private var mark: some View {
        Image("BrandLogoMark")
            .resizable()
            .scaledToFit()
    }

    var body: some View {
        Group {
            switch style {
            case .markOnly:
                mark
            case .onTile:
                tile(RoundedRectangle(cornerRadius: size * 0.2237, style: .continuous), inset: 0.10)
            case .onDisc:
                // 保留圆形头像的原有留白。
                tile(Circle(), inset: 0.16)
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel(AppMetadata.displayName)
    }

    private func tile<S: Shape>(_ shape: S, inset: CGFloat) -> some View {
        shape
            .fill(Color.btBGTertiary)
            .overlay {
                mark.padding(size * inset)
            }
    }
}

#Preview("Brand Logo") {
    VStack(spacing: 24) {
        HStack(spacing: 24) {
            BTBrandLogo(size: 96, style: .markOnly)
            BTBrandLogo(size: 96, style: .onTile)
            BTBrandLogo(size: 96, style: .onDisc)
        }
        HStack(spacing: 16) {
            BTBrandLogo(size: 24, style: .onTile)
            BTBrandLogo(size: 40, style: .onTile)
            BTBrandLogo(size: 64, style: .onTile)
        }
    }
    .padding()
    .background(.btBG)
}
