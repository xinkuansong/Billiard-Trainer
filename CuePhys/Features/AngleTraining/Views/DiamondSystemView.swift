import SwiftUI

/// 颗星解球 — 2D top-down kick-shot solver.
/// Place the cue & target balls anywhere; the app solves cushion-first kick routes
/// (cue off 1–3 rails into the target) with the real physics engine.
///
/// 版面由 `SolverStageChrome` 装配（与翻袋同构，无袋口点选）：顶行模式+库数 chip；
/// 右缘力度柱（求解输入）；右下动作列（击球 / 上一杆 / 回放）；左下 Slot L1
/// （下一解 / 恢复球形）；三点菜单（原理说明与页面显示设置）；底部球库带。
/// 本文件仅配置标题 / 原理文案注入。
struct DiamondSystemView: View {
    @Environment(\.cueLanguage) private var language
    @StateObject private var vm = DiamondSystemViewModel()

    var body: some View {
        SolverStageChrome(
            vm: vm,
            title: language.text(.proBenefitDiamondTool),
            coordinateSpaceName: "reflection", preferencePage: .diamondSystem,
            onPocketTapped: nil,
            infoTitle: language.text(.solverKickInfo),
            infoBlocks: Self.infoBlocks
        )
        .trainingBackgroundMusic()
    }

    private static let infoBlocks: [PrincipleBlock] = [
        PrincipleBlock(
            title: .solverAbout,
            body: .solverKickAbout
        ),
        PrincipleBlock(
            title: .solverMirror,
            body: .solverMirrorHelp
        ),
        PrincipleBlock(
            title: .solverUse,
            body: .solverKickUse
        ),
        PrincipleBlock(
            title: .solverObstacles,
            body: .solverKickObstacles
        ),
        PrincipleBlock(
            title: .sequenceModeFree,
            body: .solverKickFree
        ),
        PrincipleBlock(
            title: .solverPhysicsSpeed,
            body: .solverKickPhysics
        ),
        PrincipleBlock(
            title: .solverRanking,
            body: .solverKickRanking
        ),
    ]
}
