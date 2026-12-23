import SceneKit
import UIKit
import CoreImage

/// 学练教学插图「真台化」共享设施（T-P18-46，设计稿 §3.1 / §5-5）。
///
/// 把真实 USDZ 球桌（与 8 场景页、渲染管线同一张 `AngleTrainingScene` 桌）离屏渲染
/// 一次成**空台底图**并缓存；SwiftUI 教学图在其上按 §1.2 线语言叠加真球面
/// （`PoolBallFace`）与标注 —— 插图与场景页同一张桌、同一套线，风格同源。
///
/// 坐标契约（钉死，与 `CameraRig` 顶视相机一致）：
/// - 世界系：X = 台面长轴（innerLength 2.54m），Z = 短轴（innerWidth 1.27m），原点台心。
/// - landscape（`applyTopDown2D`，相机 eulerAngles(-π/2,0,0)）：屏幕右 = 世界 +X，屏幕上 = 世界 −Z。
/// - portrait（`applyTopDown2DRotated`，up = 世界 +X）：屏幕上 = 世界 +X，屏幕右 = 世界 +Z。
/// - 正交投影 ⇒ 世界 → 图像为线性映射：`orthographicScale` = 视口半高（世界米）。
///
/// ⚠️ 首渲需解析 USDZ（重），只在教学页首次出现时走一次，之后按 key 内存缓存。
@MainActor
enum TableFigureRenderer {

    // MARK: - Backdrop

    /// 空台底图 + 世界 ↔ 图像归一化坐标的确定性映射。
    struct Backdrop {
        enum Orientation: String {
            /// 长轴横放（配横宽插图卡）。
            case landscape
            /// 长轴竖放（配竖高题面）。
            case portrait
        }

        let image: UIImage
        let orientation: Orientation
        /// 相机正交半高（世界米）。
        let orthoScale: CGFloat
        /// 图像宽高比 W/H。
        let aspect: CGFloat
        /// 取景中心（世界 X/Z，米）。全台取景 = 台心 (0,0)；特写卡可偏移。
        let center: CGPoint

        /// 世界台面坐标（米）→ 归一化图像坐标（0–1，原点左上）。
        func imagePoint(x: CGFloat, z: CGFloat) -> CGPoint {
            let dx = x - center.x
            let dz = z - center.y
            switch orientation {
            case .landscape:
                return CGPoint(x: 0.5 + dx / (2 * orthoScale * aspect),
                               y: 0.5 + dz / (2 * orthoScale))
            case .portrait:
                return CGPoint(x: 0.5 + dz / (2 * orthoScale * aspect),
                               y: 0.5 - dx / (2 * orthoScale))
            }
        }

        /// 世界长度（米）→ 归一化图像**高度**比例（乘以视图高得点长）。
        func imageLength(_ meters: CGFloat) -> CGFloat {
            meters / (2 * orthoScale)
        }
    }

    private static var cache: [String: Backdrop] = [:]
    private static var recent: [String] = []
    static let cacheCapacity = 8
    static let cacheByteBudget = 24 * 1024 * 1024
    private static var costs: [String: Int] = [:]
    static func resetCache() {
        for task in pendingFelt.values { task.cancel() }
        cache.removeAll(); recent.removeAll(); costs.removeAll()
    }

    /// A fabric-only swatch at the loupe's physical scale. Sample away from the
    /// centre spot; this is a material backdrop, not a second view of the board.
    static func closeupFelt(clothColor: ClothColor, roomStyle: RoomStyle) -> UIImage? {
        backdrop(orientation: .portrait, aspect: 1,
                 closeup: (CGPoint(x: 0, y: CGFloat(AngleSceneCalculator.innerWidth) / 4),
                           CGFloat(AngleSceneCalculator.ballRadius) * AimCloseupBuilder.halfWorldMultiple),
                 heightPoints: BTAimCloseupHUD.defaultDiameter, scale: 3,
                 recipe: .liveReference, clothColor: clothColor, roomStyle: roomStyle)?.image
    }


    /// 渲染（或取缓存）空台底图。`aspect` = 目标视图宽高比（决定取景与图像比例）。
    ///
    /// 全台取景（`closeup == nil`）：球桌外框完整可见 + 双轴居中 + 少量安全余量
    /// （同 `CameraRig.rotatedFitMargin` 语义）。
    /// 特写取景（`closeup != nil`）：以指定世界点为中心、指定正交半高的台呢特写，
    /// 用于两球重叠/公式等近景教学卡——材质仍是同一张真台呢。
    static func backdrop(orientation: Backdrop.Orientation,
                         aspect: CGFloat,
                         closeup: (center: CGPoint, halfHeight: CGFloat)? = nil,
                         heightPoints: CGFloat = 360,
                         scale: CGFloat = 2,
                         recipe: TableRenderRecipe = .plainLegacy,
                         clothColor: ClothColor = .green,
                         roomStyle: RoomStyle = .selected) -> Backdrop? {
        let key = cacheKey(orientation: orientation, aspect: aspect, closeup: closeup,
                            heightPoints: heightPoints, scale: scale, recipe: recipe,
                            clothColor: clothColor, roomStyle: roomStyle)
        if let hit = cached(key) { return hit }
        guard let value = render(orientation: orientation, aspect: aspect, closeup: closeup,
                            heightPoints: heightPoints, scale: scale, recipe: recipe,
                            clothColor: clothColor, roomStyle: roomStyle, fabricOnly: false) else { return nil }
        return store(value, for: key)
    }

    private static func cacheKey(orientation: Backdrop.Orientation,
                         aspect: CGFloat,
                         closeup: (center: CGPoint, halfHeight: CGFloat)?,
                         heightPoints: CGFloat,
                         scale: CGFloat,
                         recipe: TableRenderRecipe,
                         clothColor: ClothColor,
                         roomStyle: RoomStyle) -> String {
        // aspect 量化进缓存键，避免同页多卡因浮点微差重复渲。
        var key = "\(orientation.rawValue)-\(String(format: "%.2f", aspect))"
        if let closeup {
            key += String(format: "-c%.3f,%.3f,%.3f",
                          closeup.center.x, closeup.center.y, closeup.halfHeight)
        }
        key += "-\(heightPoints)-\(scale)"
        key += "-\(recipe.rawValue)-\(clothColor.rawValue)-\(roomStyle.rawValue)"
        return key
    }

    private static func cached(_ key: String) -> Backdrop? {
        if let hit = cache[key] {
            recent.removeAll { $0 == key }; recent.append(key)
            return hit
        }

        return nil
    }

    private static var pendingFelt: [String: Task<UIImage?, Never>] = [:]

    static func prepareCloseupFelt(clothColor: ClothColor, roomStyle: RoomStyle) async -> UIImage? {
        let crop = (center: CGPoint(x: 0, y: CGFloat(AngleSceneCalculator.innerWidth) / 4),
                    halfHeight: CGFloat(AngleSceneCalculator.ballRadius) * AimCloseupBuilder.halfWorldMultiple)
        let diameter = BTAimCloseupHUD.defaultDiameter
        let key = cacheKey(orientation: .portrait, aspect: 1, closeup: crop,
                            heightPoints: diameter, scale: 3, recipe: .liveReference,
                            clothColor: clothColor, roomStyle: roomStyle)
        if let hit = cached(key) { return hit.image }
        if let pending = pendingFelt[key] { return await pending.value }

        // SwiftUI can replace the overlay during navigation. A cancelled
        // subscriber must not start another render or discard a valid swatch.
        let task = Task { @MainActor () -> UIImage? in
            defer { pendingFelt[key] = nil }
            guard !Task.isCancelled else { return nil }
            let image = await TableResourceCache.shared.sampleFelt {
                render(orientation: .portrait, aspect: 1, closeup: crop,
                       heightPoints: diameter, scale: 3, recipe: .liveReference,
                       clothColor: clothColor, roomStyle: roomStyle, fabricOnly: true)?.image
            }
            guard let image, !Task.isCancelled else { return nil }
            if let hit = cached(key) { return hit.image }
            return store(Backdrop(image: image, orientation: .portrait, orthoScale: crop.halfHeight,
                                  aspect: 1, center: crop.center), for: key).image
        }
        pendingFelt[key] = task
        return await task.value
    }

    nonisolated private static func render(orientation: Backdrop.Orientation,
                         aspect: CGFloat,
                         closeup: (center: CGPoint, halfHeight: CGFloat)?,
                         heightPoints: CGFloat,
                         scale: CGFloat,
                         recipe: TableRenderRecipe,
                         clothColor: ClothColor,
                         roomStyle: RoomStyle, fabricOnly: Bool) -> Backdrop? {
        guard let device = MTLCreateSystemDefaultDevice() else { return nil }

        let scene = AngleTrainingScene()
        // Existing teaching cards keep their historical default. The live loupe
        // explicitly opts into the same materials and exposure as playing pages.
        if fabricOnly { scene.setupFeltSample(room: roomStyle) }
        else { scene.setupScene(recipe: recipe, roomStyle: roomStyle) }
        guard scene.applyClothColor(clothColor) else { return nil }
        guard scene.cameraNode != nil, let rig = scene.cameraRig else { return nil }
        scene.background.contents = UIColor.black
        scene.hideAllBalls()
        scene.hideCueStick()

        // 取景解算：正交半高需同时满足竖轴（半高 ≥ 竖向半幅×余量）与
        // 横轴（半高×aspect ≥ 横向半幅×余量）两个约束；特写取景直接用指定半高。
        let margin = CameraRig.rotatedFitMargin
        let halfL = rig.tableOuterHalfLength * margin   // 世界 X 半幅
        let halfW = rig.tableOuterHalfWidth * margin    // 世界 Z 半幅
        let center = closeup?.center ?? .zero
        // `applyTopDown2D(Rotated)` 把 panOffset (x,y) 直接作相机世界 X/Z 位置。
        rig.topDownPanOffset = center
        switch orientation {
        case .landscape:
            // 竖轴对应世界 Z，横轴对应世界 X。
            rig.topDownOrthographicScale = closeup.map { Double($0.halfHeight) }
                ?? max(halfW, halfL / Double(aspect))
            rig.applyTopDown2D()
        case .portrait:
            // 竖轴对应世界 X，横轴对应世界 Z。
            rig.topDownOrthographicScale = closeup.map { Double($0.halfHeight) }
                ?? max(halfL, halfW / Double(aspect))
            rig.applyTopDown2DRotated()
        }

        let renderer = SCNRenderer(device: device, options: nil)
        renderer.scene = scene
        renderer.pointOfView = scene.cameraNode
        renderer.autoenablesDefaultLighting = false

        let pixel = CGSize(width: heightPoints * aspect * scale,
                           height: heightPoints * scale)
        let image = renderer.snapshot(atTime: 0, with: pixel,
                                      antialiasingMode: .multisampling4X)

        let backdrop = Backdrop(image: image, orientation: orientation,
                                orthoScale: CGFloat(rig.topDownOrthographicScale),
                                aspect: aspect, center: center)
        // These plain snapshots never run the live material finish. Keep the
        // original exposure and use the same projection as the diagram overlay.
        guard recipe == .plainLegacy, clothColor == .green, let cg = image.cgImage else { return backdrop }
        let x = CGFloat(AngleSceneCalculator.innerLength) / 2
        let z = CGFloat(AngleSceneCalculator.innerWidth) / 2
        let a = backdrop.imagePoint(x: -x, z: -z)
        let b = backdrop.imagePoint(x: x, z: z)
        let w = CGFloat(cg.width), h = CGFloat(cg.height)
        let bed = CGRect(x: min(a.x, b.x) * w, y: (1 - max(a.y, b.y)) * h,
                         width: abs(b.x - a.x) * w, height: abs(b.y - a.y) * h)
        return Backdrop(image: ClassicGreenIllustration.render(image, bed: bed),
                        orientation: orientation, orthoScale: backdrop.orthoScale, aspect: aspect, center: center)
    }

    private static func store(_ backdrop: Backdrop, for key: String) -> Backdrop {
        let image = backdrop.image
        let bytes = image.cgImage.map { $0.bytesPerRow * $0.height } ?? 0
        if bytes <= cacheByteBudget {
            cache[key] = backdrop; costs[key] = bytes; recent.append(key)
            while recent.count > cacheCapacity || costs.values.reduce(0, +) > cacheByteBudget {
                let oldest = recent.removeFirst(); cache.removeValue(forKey: oldest); costs.removeValue(forKey: oldest)
            }
        }
        return backdrop
    }
}

/// Shared by fixed tutorial plates and empty teaching backdrops. The caller
/// supplies the bed in Core Image coordinates, before overlaying marks and balls.
enum ClassicGreenIllustration {
    private static let space = CGColorSpace(name: CGColorSpace.linearSRGB)!
    private static let context = CIContext(options: [.workingColorSpace: space, .cacheIntermediates: false])
    private static let dimension = 32

    // Restrict the gain to the original felt gamut. In particular, the six ball
    // is much bluer than the cloth. Interpolation feathers the edge of the key.
    private static let transform: Data = {
        var values = [SIMD4<Float>]()
        values.reserveCapacity(dimension * dimension * dimension)
        let gain = MobileReferenceLighting.classicGreenBedGain
        for b in 0..<dimension {
            for g in 0..<dimension {
                for r in 0..<dimension {
                    var rgb = SIMD3<Float>(Float(r), Float(g), Float(b)) / Float(dimension - 1)
                    if (4...12).contains(g), r <= 1, b <= 1 {
                        rgb *= gain
                    }
                    values.append(SIMD4(rgb, 1))
                }
            }
        }
        return values.withUnsafeBytes { Data($0) }
    }()

    static func render(_ image: UIImage) -> UIImage {
        guard let cg = image.cgImage, image.imageOrientation == .up,
              cg.width == 1440, cg.height == 2560 || cg.height == 2720 else { return image }
        // Bed in the 1440 × 2560 scene, excluding cushions, pockets and footer.
        let bed = CGRect(x: 176, y: cg.height - 2352, width: 1088, height: 2144)
        return render(image, bed: bed)
    }

    static func render(_ image: UIImage, bed: CGRect, projectedBed: UIImage? = nil) -> UIImage {
        guard let cg = image.cgImage else { return image }
        let source = CIImage(cgImage: cg)
        let crop = bed.intersection(source.extent)
        guard !crop.isEmpty else { return image }
        let felt = source.cropped(to: crop).applyingFilter("CIColorCube", parameters: [
            "inputCubeDimension": dimension, "inputCubeData": transform
        ])
        var output = felt.composited(over: source)
        if let projectedBed {
            guard let mask = projectedBed.cgImage, mask.width == cg.width, mask.height == cg.height else { return image }
            output = output.applyingFilter("CIBlendWithMask", parameters: [
                kCIInputBackgroundImageKey: source, kCIInputMaskImageKey: CIImage(cgImage: mask)
            ])
        }
        guard let result = context.createCGImage(output, from: source.extent,
                                                  format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                                  deferred: true) else { return image }
        return UIImage(cgImage: result, scale: image.scale, orientation: image.imageOrientation)
    }
}
