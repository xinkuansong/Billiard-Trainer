import SwiftUI
import SceneKit

/// 浅谈凭感觉瞄准：保留厚薄参照与全宽视角对照，落到可核对的练习。
struct BallFeelView: View {
    @Environment(\.cueLanguage) private var language

    var body: some View {
        ScrollView {
            // P2.1（问题集合 v3）：水平边距由各分节自管——视角差异节全宽出血
            //（2D 图延伸至屏幕宽度），其余分节保持页级 lg 边距。
            VStack(spacing: Spacing.xxl) {
                whatIsBallFeelSection
                    .padding(.horizontal, Spacing.lg).learnDocumentWidth()
                visualAnchorsSection
                    .padding(.horizontal, Spacing.lg).learnDocumentWidth()
                correctionExperienceSection
                    .padding(.horizontal, Spacing.lg).learnDocumentWidth()
                perspectiveDifferenceSection
                trainingAdviceSection
                    .padding(.horizontal, Spacing.lg).learnDocumentWidth()
                // 学→练导流（T-P18-51）：厚度锚点学完 → 真台俯视练几何判断。大卡 1≤2。
                PracticeCTA(title: language.text(.sceneAngle),
                            destination: language.text(.feelPractice),
                            route: .sceneAiming2D)
                    .padding(.horizontal, Spacing.lg).learnDocumentWidth()
            }
            .padding(.bottom, Spacing.xxxxl)
        }
        .background(.btBG)
        .background { DailyTableOrientation(landscape: false, allowsTabletRotation: true) }
        .learnReadingNavigation(title: language.text(.practiceHomeFeel))
    }

    // MARK: - Section 1: What is Ball Feel

    private var whatIsBallFeelSection: some View {
        LearnDocSectionCard(title: language.text(.feelWhat)) {
            HStack {
                Spacer()
                Image(systemName: "brain.head.profile.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(.btPrimary)
                Spacer()
            }

            LearnDocText.body(language.text(.feelAsk))
            LearnDocText.body(language.text(.feelRecall))
            LearnDocText.body(language.text(.feelBuild))
        }
    }

    private var correctionExperienceSection: some View {
        LearnDocSectionCard(title: language.text(.feelAdjust)) {
            LearnDocText.body(language.text(.feelEffects))
            LearnDocText.body(language.text(.feelSpeed))
            LearnDocText.body(language.text(.feelHow))
            LearnDocText.body(language.text(.feelConditions))
            LearnDocText.body(language.text(.feelRecognize))
        }
    }

    // MARK: - Section 2: Visual Anchors

    private var visualAnchorsSection: some View {
        LearnDocSectionCard(title: language.text(.feelAnchor)) {
            LearnDocText.body(language.text(.feelStart))
            LearnDocText.body(language.text(.feelCompare))
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())],
                      spacing: Spacing.lg) {
                ballOverlapCard(
                    name: language.text(.sceneFull),
                    angle: "0°",
                    overlapFraction: CGFloat(AngleSceneCalculator.fullBall.overlap)
                )
                ballOverlapCard(
                    name: language.text(.sceneHalf),
                    angle: "30°",
                    overlapFraction: CGFloat(AngleSceneCalculator.halfBall.overlap)
                )
                ballOverlapCard(
                    name: language.text(.sceneThreeQuarter),
                    angle: String(format: "%.1f°", AngleSceneCalculator.threeQuarterBall.cutAngleDegrees),
                    overlapFraction: CGFloat(AngleSceneCalculator.threeQuarterBall.overlap)
                )
                ballOverlapCard(name: language.text(.feelThin), angle: "75°", overlapFraction: CGFloat(1 - sin(75.0 * .pi / 180)))
            }
        }
    }

    private func ballOverlapCard(name: String, angle: String, overlapFraction: CGFloat) -> some View {
        VStack(spacing: Spacing.sm) {
            overlapCanvas(overlapFraction: overlapFraction)
                .frame(height: 90)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))

            Text(name)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .font(.btSubheadlineMedium)
                .foregroundStyle(.btText)
            Text(angle)
                .font(.btCaption)
                .foregroundStyle(.btText)
        }
        .accessibilityElement(children: .combine)
    }

    private func overlapCanvas(overlapFraction: CGFloat) -> some View {
        // 真台特写（T-P18-46）：从母球视角的两球重叠，真实台呢底 + 真球面。
        let r = CGFloat(AngleSceneCalculator.ballRadius)
        return BTTableFigure(orientation: .landscape,
                             closeup: (center: .zero, halfHeight: r * 1.6)) { proj in
            let d = proj.ballDiameter
            let sep = d * (1 - overlapFraction)
            BTFigureBall(number: 1, diameter: d, showsShadow: false)
                .position(x: proj.size.width / 2 + sep / 2, y: proj.size.height / 2)
            BTFigureBall(diameter: d, showsShadow: false)
                .position(x: proj.size.width / 2 - sep / 2, y: proj.size.height / 2)
        }
    }

    // MARK: - Section 3: Training Advice

    private var trainingAdviceSection: some View {
        LearnDocSectionCard(title: language.text(.feelRoutine)) {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                trainingStep(number: 1, title: language.text(.feelRepeat),
                            description: language.text(.feelRepeatBody))
                trainingStep(number: 2, title: language.text(.feelCheck),
                            description: language.text(.feelCheckBody))
                trainingStep(number: 3, title: language.text(.feelTrust),
                            description: language.text(.feelTrustBody))
                trainingStep(number: 4, title: language.text(.feelVary),
                            description: language.text(.feelVaryBody))
                trainingStep(number: 5, title: language.text(.feelMix),
                            description: language.text(.feelMixBody))
            }
            LearnDocText.body(language.text(.feelApp))
            LearnDocText.body(language.text(.feelClose))
        }
    }

    private func trainingStep(number: Int, title: String, description: String) -> some View {
        HStack(alignment: .top, spacing: Spacing.md) {
            Text("\(number)")
                .font(.btSubheadlineMedium)
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(Color.btPrimary)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(title)
                    .font(.btHeadline)
                    .foregroundStyle(.btText)
                LearnDocText.body(description)
            }
        }
    }

    // MARK: - Section 4: 2D vs 3D Perspective

    /// P2.1（问题集合 v3）+ v14 B3：全宽出血带保留——2D 图延伸至屏幕宽度；
    /// 标题/正文用与 `LearnDocSectionCard` 同级 token，**不**套节卡以免破坏出血。
    private var perspectiveDifferenceSection: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            Text(language.text(.feelViews))
                .font(.btTitle)
                .foregroundStyle(.btText)
                .padding(.horizontal, Spacing.lg)

            VStack(spacing: Spacing.md) {
                topDownCanvas
                    .aspectRatio(Self.tableOuterAspect, contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .overlay(alignment: .bottomLeading) {
                        Text(language.text(.feelAbove))
                            .font(.btCaption)
                            .foregroundStyle(.white)
                            .padding(.horizontal, Spacing.sm)
                            .padding(.vertical, 2)
                            .background(Color.black.opacity(0.5))
                            .clipShape(Capsule())
                            .padding(Spacing.sm)
                    }

                perspectiveCanvas
                    .frame(height: 130)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .overlay(alignment: .bottomLeading) {
                        Text(language.text(.feelStance))
                            .font(.btCaption)
                            .foregroundStyle(.white)
                            .padding(.horizontal, Spacing.sm)
                            .padding(.vertical, 2)
                            .background(Color.black.opacity(0.5))
                            .clipShape(Capsule())
                            .padding(Spacing.sm)
                    }
            }

            LearnDocText.body(language.text(.feelPerspective))
                .padding(.horizontal, Spacing.lg)
        }
        .padding(.vertical, Spacing.lg)
        .background(.btBGSecondary)
    }

    /// 球桌外框宽高比（横放，真源 = `CameraRig` 实测外框半幅）：全台取景下按此比例
    /// 设定视图宽高，球桌恰好横向占满图宽（仅留 `rotatedFitMargin` 安全余量）。
    private static let tableOuterAspect: CGFloat = 1.4055 / 0.7995

    private var topDownCanvas: some View {
        BallFeelTopDownFigure()
    }

    /// 站位视角（条 3.2 重做）：真实 SceneKit 场景从出杆高度渲染同一杆 30° 球——
    /// 与 2D 图同一世界布局、同一张桌、真实透视，替代旧简笔画。
    private var perspectiveCanvas: some View {
        Group {
            if let img = BallFeelPerspectiveRenderer.snapshot() {
                Image(uiImage: img)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                Color.black
            }
        }
    }
}

// MARK: - 站位视角真台渲染（条 3.2）

/// 离屏渲染「30° 切球」的第一人称站位视角：同 `BallFeelTopDownFigure` 的世界布局，
/// 相机放在母球后方出杆高度、看向目标球。首渲后内存缓存。
@MainActor
enum BallFeelPerspectiveRenderer {
    static let shotLayout: (cue: CGPoint, target: CGPoint) = {
        let r = CGFloat(AngleSceneCalculator.ballRadius)
        let targetW = CGPoint(x: 0.35, y: -0.10)
        let pocketW3 = AngleSceneCalculator.pocketMarkerPositions(surfaceY: 0)[1]
        let pocketW = CGPoint(x: CGFloat(pocketW3.x), y: CGFloat(pocketW3.z))
        let len = hypot(pocketW.x - targetW.x, pocketW.y - targetW.y)
        let potDir = CGPoint(x: (pocketW.x - targetW.x) / len,
                             y: (pocketW.y - targetW.y) / len)
        let ghostW = CGPoint(x: targetW.x - 2 * r * potDir.x,
                             y: targetW.y - 2 * r * potDir.y)
        let a: CGFloat = 30 * .pi / 180
        let aimDir = CGPoint(x: potDir.x * cos(a) - potDir.y * sin(a),
                             y: potDir.x * sin(a) + potDir.y * cos(a))
        let cueW = CGPoint(x: ghostW.x - aimDir.x * 0.5, y: ghostW.y - aimDir.y * 0.5)
        return (cueW, targetW)
    }()

    private static var cached: UIImage?
    static func resetCache() { cached = nil }

    static func snapshot() -> UIImage? {
        if let cached { return cached }
        guard let device = MTLCreateSystemDefaultDevice() else { return nil }

        let scene = AngleTrainingScene()
        // Offline still with its own camera; keep the plain pipeline (ADR-P5-01).
        scene.setupScene(recipe: .plainLegacy)
        scene.background.contents = UIColor.black
        scene.hideCueStick()

        let (cueW, targetW) = shotLayout
        let sY = scene.surfaceY
        scene.applyBallLayout(
            cueBallPosition: SCNVector3(Float(cueW.x), sY, Float(cueW.y)),
            targetBallNumber: 1,
            targetPosition: SCNVector3(Float(targetW.x), sY, Float(targetW.y)))

        // 相机：母球后方 0.45m、台面上方 0.30m（≈ 俯身出杆的眼位），看向目标球。
        let dir = CGPoint(x: targetW.x - cueW.x, y: targetW.y - cueW.y)
        let dLen = max(hypot(dir.x, dir.y), 0.001)
        let u = CGPoint(x: dir.x / dLen, y: dir.y / dLen)
        let camera = SCNCamera()
        camera.fieldOfView = 50
        camera.zNear = 0.01
        let camNode = SCNNode()
        camNode.camera = camera
        camNode.position = SCNVector3(Float(cueW.x - u.x * 0.45),
                                      sY + 0.30,
                                      Float(cueW.y - u.y * 0.45))
        scene.rootNode.addChildNode(camNode)
        camNode.look(at: SCNVector3(Float(targetW.x), sY + AngleSceneCalculator.ballRadius,
                                    Float(targetW.y)))

        let renderer = SCNRenderer(device: device, options: nil)
        renderer.scene = scene
        renderer.pointOfView = camNode
        renderer.autoenablesDefaultLighting = false
        let size = CGSize(width: 1200, height: 400)
        let image = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
        camNode.removeFromParentNode()

        // Project just the playing area with the same camera. A rectangular crop
        // in screen space would also recolor the green cushions in this view.
        let maskScene = SCNScene()
        maskScene.background.contents = UIColor.black
        let bed = SCNPlane(width: CGFloat(AngleSceneCalculator.innerLength),
                           height: CGFloat(AngleSceneCalculator.innerWidth))
        bed.firstMaterial?.lightingModel = .constant
        bed.firstMaterial?.diffuse.contents = UIColor.white
        let plane = SCNNode(geometry: bed)
        plane.eulerAngles.x = -.pi / 2
        plane.position.y = sY
        maskScene.rootNode.addChildNode(plane)
        maskScene.rootNode.addChildNode(camNode)
        renderer.scene = maskScene
        renderer.pointOfView = camNode
        let mask = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
        let result = ClassicGreenIllustration.render(image, bed: CGRect(origin: .zero, size: size),
                                                     projectedBed: mask)
        cached = result
        return result
    }
}

// MARK: - Top-down real-table figure

/// 真台俯视对比图（T-P18-46）：真实 USDZ 台底图 + §1.2 线语言
/// （瞄准线白实线 / 进球线绑球色 / 假想球白色虚线圈），几何按真实球径与 30° 切角解算。
private struct BallFeelTopDownFigure: View {
    private struct Layout {
        let target: CGPoint
        let pocket: CGPoint
        let ghost: CGPoint
        let cue: CGPoint
        let d: CGFloat
    }

    var body: some View {
        BTTableFigure(orientation: .landscape) { proj in
            let l = layout(proj)
            ZStack {
                Path { p in p.move(to: l.target); p.addLine(to: l.pocket) }
                    .stroke(FigureLine.pot(number: 1),
                            style: StrokeStyle(lineWidth: proj.lineMainWidth, dash: [6, 4]))
                Path { p in p.move(to: l.cue); p.addLine(to: l.ghost) }
                    .stroke(FigureLine.aim, lineWidth: proj.lineMainWidth)

                BTGhostCircle(diameter: l.d).position(l.ghost)
                BTFigureBall(number: 1, diameter: l.d).position(l.target)
                BTFigureBall(diameter: l.d).position(l.cue)

                BTFigureTag(text: "30°")
                    .position(x: l.ghost.x + l.d * 1.3, y: l.ghost.y - l.d * 0.9)
            }
        }
    }

    private func layout(_ proj: TableFigureProjection) -> Layout {
        let r = CGFloat(AngleSceneCalculator.ballRadius)
        let targetW = CGPoint(x: 0.35, y: -0.10)
        let pocketW3 = AngleSceneCalculator.pocketMarkerPositions(surfaceY: 0)[1]
        let pocketW = CGPoint(x: CGFloat(pocketW3.x), y: CGFloat(pocketW3.z))
        let len = hypot(pocketW.x - targetW.x, pocketW.y - targetW.y)
        let potDir = CGPoint(x: (pocketW.x - targetW.x) / len,
                             y: (pocketW.y - targetW.y) / len)
        let ghostW = CGPoint(x: targetW.x - 2 * r * potDir.x,
                             y: targetW.y - 2 * r * potDir.y)
        // 30° 切角的母球位（进球方向绕假想球旋 30°）。
        let a: CGFloat = 30 * .pi / 180
        let cosA: CGFloat = cos(a)
        let sinA: CGFloat = sin(a)
        let aimDir = CGPoint(x: potDir.x * cosA - potDir.y * sinA,
                             y: potDir.x * sinA + potDir.y * cosA)
        let cueW = CGPoint(x: ghostW.x - aimDir.x * 0.5, y: ghostW.y - aimDir.y * 0.5)

        return Layout(target: proj.point(x: targetW.x, z: targetW.y),
                      pocket: proj.point(x: pocketW.x, z: pocketW.y),
                      ghost: proj.point(x: ghostW.x, z: ghostW.y),
                      cue: proj.point(x: cueW.x, z: cueW.y),
                      d: proj.ballDiameter)
    }
}

#Preview("Light") {
    NavigationStack { BallFeelView() }
}

#Preview("Dark") {
    NavigationStack { BallFeelView() }
        .preferredColorScheme(.dark)
}
