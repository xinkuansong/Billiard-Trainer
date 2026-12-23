import SwiftUI

/// 翻袋 — 2D 顶视图。把母球、目标球放到任意位置，点选要翻进的袋口，
/// 真实物理引擎反解目标球经 1/2/3 库翻库进袋的路线，并反推母球瞄准线 / 假想球 / 接触点。
///
/// 版面由 `SolverStageChrome` 装配（W5/C18）：顶行模式+库数 chip；右缘力度柱
/// （求解输入）；右下动作列（击球 / 上一杆 / 回放）；左下 Slot L1（下一解 / 恢复球形）；
/// 三点菜单（原理说明与页面显示设置）；底部球库带（障碍球）。
/// 本文件仅配置标题 / 原理文案 / 袋口点选注入。
struct BankShotView: View {
    @Environment(\.cueLanguage) private var language
    @StateObject private var vm = BankShotViewModel()

    var body: some View {
        SolverStageChrome(
            vm: vm,
            title: language.text(.proBenefitBankTool),
            coordinateSpaceName: "bankshot", preferencePage: .bankShot,
            onPocketTapped: { vm.selectPocket($0) },
            infoTitle: language.text(.solverBankInfo),
            infoBlocks: Self.infoBlocks
        )
        .trainingBackgroundMusic()
    }

    private static let infoBlocks: [PrincipleBlock] = [
        PrincipleBlock(
            title: .solverAbout,
            body: .solverBankAbout
        ),
        PrincipleBlock(
            title: .solverBankPath,
            body: .solverBankPathHelp
        ),
        PrincipleBlock(
            title: .solverAim,
            body: .solverAimHelp
        ),
        PrincipleBlock(
            title: .solverUse,
            body: .solverBankUse
        ),
        PrincipleBlock(
            title: .solverObstacles,
            body: .solverBankObstacles
        ),
        PrincipleBlock(
            title: .solverPhysics,
            body: .solverBankPhysics
        ),
        PrincipleBlock(
            title: .sequenceModeFree,
            body: .solverBankFree
        ),
        PrincipleBlock(
            title: .solverRanking,
            body: .solverBankRanking
        ),
    ]
}
