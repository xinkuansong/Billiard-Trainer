import SwiftUI
import SwiftData

// MARK: - 瞄准点训练（问题集合 v3 批次 S3：G1 口径 + P8.1–P8.6）
//
// 出题型：给切角 θ 问瞄准点。目标球固定 1 号，用户拖动假想球（虚线圈，无球心红点）
// 绕目标球移动；白色瞄准线竖直穿假想球心随动。瞄准点按 G1 定义 = 瞄准线与
// 「过目标球心且垂直于瞄准线的直线」（图中水平线）的交点，用红色小点标注。
// 切向口径（P8.4）：「向左切」= 目标球向左移动 ⇒ 母球应打目标球右侧（瞄准点在右侧）。
// 提交后展示正确瞄准线（红色）；误差以 mm 计（偏大为正 = 瞄薄、偏小为负 = 瞄厚），
// 历史统计取绝对值平均，写入 `AngleTestResult`（quizType = "aimPoint"，errorMM 有符号）。

@MainActor
final class AimPointTrainingViewModel: ObservableObject {

    struct Question {
        let angleDegrees: Double
        /// true = 向右切：目标球向右移动 ⇒ 母球打目标球左侧（瞄准点在目标球左侧）。
        let cutsRight: Bool
    }

    struct RoundResult {
        let question: Question
        /// 有符号 mm 误差（偏大为正）。
        let errorMM: Double
    }

    // 中八球径 mm：派生自 SceneKit 真源，禁止页内硬编码（C16）。
    static var ballRadiusMM: Double { Double(AngleSceneCalculator.ballRadius) * 1000 }

    @Published private(set) var question: Question?
    /// 用户假想球方位角 φ（弧度）：0 = 正下方（θ=0），右偏为正，范围 ±90°。
    @Published var userPhi: Double = 0
    @Published private(set) var showResult = false
    @Published private(set) var sessionResults: [RoundResult] = []
    /// 历史绝对值平均（mm），含既往会话（条 8.5）。
    @Published private(set) var historicalMeanAbsMM: Double?
    /// 落库失败的可见错误态（nil = 无错误）。禁止静默丢题。
    @Published private(set) var saveErrorMessage: String?
    /// 落库失败但已保留的成绩，供重试；用户答案始终留在 `sessionResults`。
    @Published private(set) var unsavedResults: [AngleTestResult] = []

    let limiter: AngleUsageLimiter
    private var repository: AngleTestRepositoryProtocol?

    init(limiter: AngleUsageLimiter) {
        self.limiter = limiter
    }

    func configure(context: ModelContext) {
        repository = LocalAngleTestRepository(context: context)
        refreshHistoricalStats()
    }

    /// 直接注入仓储（测试用失败仓储覆盖保存失败路径）。
    func configure(repository: AngleTestRepositoryProtocol) {
        self.repository = repository
    }

    // MARK: - Lifecycle

    func nextQuestion() {
        guard !limiter.isLimitReached else { return }
        let angle = Double(Int.random(in: 2...12) * 5) // 10°–60°，5° 步进
        question = Question(angleDegrees: angle, cutsRight: Bool.random())
        userPhi = 0
        showResult = false
    }

    /// 测试注入（AimPointGeometryTests）：绕过随机出题直接设定题目。
    func setQuestionForTesting(_ q: Question) {
        question = q
        userPhi = 0
        showResult = false
    }

    func submit() {
        guard let q = question, !showResult, !limiter.isLimitReached else { return }

        let userMM = userOffsetMM
        let correctMM = correctOffsetMM(for: q)
        // 条 8.5：以「朝进球侧的偏移量」比较，偏大为正、偏小为负。
        let signedError = userMM - correctMM

        sessionResults.append(RoundResult(question: q, errorMM: signedError))
        limiter.recordQuestion()
        BTFeedback.quiz(errorMM: signedError)
        showResult = true

        Task {
            let result = AngleTestResult(
                actualAngle: correctMM,
                userAngle: userMM,
                pocketType: "none",
                quizType: "aimPoint",
                errorMM: signedError
            )
            await persist(result)
            refreshHistoricalStats()
        }
    }

    /// 重试此前失败的落库；失败仍会重新置错误态。
    func retryFailedSaves() {
        let pending = unsavedResults
        guard !pending.isEmpty else { return }
        unsavedResults = []
        saveErrorMessage = nil
        Task {
            for result in pending { await persist(result) }
            refreshHistoricalStats()
        }
    }

    private func persist(_ result: AngleTestResult) async {
        guard let repository else { return }
        do {
            try await repository.save(result)
        } catch {
            unsavedResults.append(result)
            saveErrorMessage = AngleResultSaveFailure.message(error)
        }
    }

    // MARK: - Derived

    /// 用户当前朝正确瞄准侧的偏移（mm，可为负 = 拖错侧）。
    /// P8.4 口径：向右切（目标球向右动）⇒ 瞄准侧 = 目标球左侧（φ < 0）。
    /// G1：垂足几何走 `AimPointGeometry` 单一真源（C16）；数值 = 2R·|sin φ|。
    var userOffsetMM: Double {
        guard let q = question else { return 0 }
        let layout = Self.trainingPlaneLayout(phi: userPhi)
        let positiveNormal = q.cutsRight
            ? CGPoint(x: -1, y: 0)   // 正确侧 = 目标球左侧
            : CGPoint(x: 1, y: 0)
        return Double(AimPointGeometry.signedOffset(
            lineOrigin: layout.cue, direction: layout.aimDir,
            targetCenter: layout.target, positiveNormal: positiveNormal)) * 1000
    }

    func correctOffsetMM(for q: Question) -> Double {
        let phi = q.angleDegrees * .pi / 180
        let signedPhi = q.cutsRight ? -phi : phi
        let layout = Self.trainingPlaneLayout(phi: signedPhi)
        return Double(AimPointGeometry.offsetDistance(
            lineOrigin: layout.cue, direction: layout.aimDir,
            targetCenter: layout.target)) * 1000
    }

    /// 正确 φ（带侧向符号，弧度）：向右切 ⇒ 假想球/瞄准点在目标球左侧（φ < 0）。
    var correctPhi: Double {
        guard let q = question else { return 0 }
        let phi = q.angleDegrees * .pi / 180
        return q.cutsRight ? -phi : phi
    }

    /// 2D 训练图平面布局（米）：目标球原点；竖直瞄准线过假想球心（φ=0 正下方）。
    /// 与 `AimPointDragFigure` 同构，供 `AimPointGeometry` 消费（C16）。
    private static func trainingPlaneLayout(phi: Double)
        -> (cue: CGPoint, aimDir: CGPoint, target: CGPoint) {
        let r = CGFloat(AngleSceneCalculator.ballRadius)
        let ghostX = CGFloat(sin(phi)) * 2 * r
        // 母球在瞄准线上、假想球下方；方向朝上（视图 y 下为正时 φ 定义仍用 sin/cos 同构）。
        let cue = CGPoint(x: ghostX, y: 2 * r)
        let aimDir = CGPoint(x: 0, y: -1)
        return (cue, aimDir, .zero)
    }

    var lastError: RoundResult? { sessionResults.last }

    var sessionMeanAbsMM: Double {
        guard !sessionResults.isEmpty else { return 0 }
        return sessionResults.map { abs($0.errorMM) }.reduce(0, +) / Double(sessionResults.count)
    }

    private func refreshHistoricalStats() {
        Task {
            guard let all = try? await repository?.fetchAll() else { return }
            let mine = all.filter { $0.quizType == "aimPoint" }
            guard !mine.isEmpty else { return }
            historicalMeanAbsMM = mine.map { abs($0.errorMM) }.reduce(0, +) / Double(mine.count)
        }
    }
}

// MARK: - View

struct AimPointTrainingView: View {
    @Environment(\.cueLanguage) private var language
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @StateObject private var vm = AimPointTrainingViewModel(limiter: .shared)
    @State private var showSubscription = false

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.lg) {
                figureCard
                Text(language.ghostMillimeters(.ghostRadius, AimPointTrainingViewModel.ballRadiusMM))
                    .font(.btFootnote).foregroundStyle(.btText)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("aimPointDiagram.radius")
                if vm.showResult {
                    resultCard
                        .transition(.opacity)
                } else if vm.limiter.isLimitReached {
                    limitCard
                        .transition(.opacity)
                } else if vm.question != nil {
                    promptCard
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxl)
            .learnDocumentWidth()
            .animation(BTMotion.easeChrome, value: vm.showResult)
            .animation(BTMotion.easeChrome, value: vm.limiter.isLimitReached)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color.btBG.ignoresSafeArea())
        .safeAreaInset(edge: .top, spacing: 0) { statsCapsule.learnDocumentWidth() }
        .background { DailyTableOrientation(landscape: false, allowsTabletRotation: true) }
        .angleSaveErrorBanner(message: vm.saveErrorMessage) { vm.retryFailedSaves() }
        .trainingBackgroundMusic()
        .btAdaptiveToolChrome(language.text(.historyGhostBall))
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(language.text(.historyGhostBall)).font(.btHeadline).foregroundStyle(.btPrimary)
            }
            // C31 / G25：本页为 2D 特写图（无 AngleTrainingScene）→ 无可配台面网格，不并三点（留档）。
        }
        .onAppear {
            vm.configure(context: modelContext)
            if vm.question == nil { vm.nextQuestion() }
        }
        .onReceive(subscriptionManager.$isPremium) { premium in
            vm.limiter.isPremium = premium
        }
        .sheet(isPresented: $showSubscription) {
            SubscriptionView().environmentObject(subscriptionManager)
        }
    }

    // MARK: - Stats

    /// P8.6：统计恒单行（紧凑档 + 短标签 + lineLimit(1)，禁止折行）。
    private var statsCapsule: some View {
        ViewThatFits(in: .horizontal) {
            statsRow
            ScrollView(.horizontal) { statsRow }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Spacing.lg)
        .padding(.top, Spacing.xs)
        .padding(.bottom, Spacing.sm)
    }

    private var statsRow: some View {
        HStack(spacing: Spacing.sm) {
            BTAdaptiveToolReadout(label: language.text(.ghostQuestions), value: "\(vm.sessionResults.count)", size: .compact)
            divider
            BTAdaptiveToolReadout(label: language.text(.ghostMean),
                      value: vm.sessionResults.isEmpty
                          ? "—" : String(format: "%.1fmm", vm.sessionMeanAbsMM),
                      size: .compact)
            if let hist = vm.historicalMeanAbsMM {
                divider
                BTAdaptiveToolReadout(label: language.text(.historySegment), value: String(format: "%.1fmm", hist),
                          size: .compact)
            }
            if !vm.limiter.isPremium {
                divider
                BTAdaptiveToolReadout(label: language.text(.quizLeft), value: "\(vm.limiter.remainingToday)",
                          size: .compact)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .foregroundStyle(.btText)
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
        .background(Color.btSurface, in: Capsule())
        .fixedSize(horizontal: true, vertical: false)
    }

    private var divider: some View {
        Rectangle().fill(Color.btSeparator).frame(width: 1, height: 16)
    }

    // MARK: - Figure（拖假想球）

    private var figureCard: some View {
        AimPointDragFigure(vm: vm)
            .environment(\.colorScheme, .dark)
            .frame(height: 320)
            .accessibilityIdentifier("aimPointDiagram.figure")
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.lg))
    }

    // MARK: - Prompt / Result

    private var promptCard: some View {
        VStack(spacing: Spacing.md) {
            if let q = vm.question {
                Text(q.cutPrompt(in: language))
                    .multilineTextAlignment(.center)
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .foregroundStyle(.btText)
                Text(q.guide(in: language))
                    .font(.btFootnote)
                    .foregroundStyle(.btText)
                    .multilineTextAlignment(.center)

                Text(language.ghostMillimeters(.ghostCurrentOffset, vm.userOffsetMM))
                    .font(.system(size: 14, design: .monospaced))
                    .foregroundStyle(.btText)
                    .accessibilityIdentifier("aimPointDiagram.offset")

                Button(language.text(.ghostSubmit)) { vm.submit() }
                    .buttonStyle(BTAdaptiveToolActionStyle(isPrimary: true))
            }
        }
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity)
        .background(Color.btSurface)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.lg))
    }

    private var resultCard: some View {
        VStack(spacing: Spacing.md) {
            if let last = vm.lastError, let q = vm.question {
                Text(last.errorReadout(in: language))
                    .multilineTextAlignment(.center)
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(ratingColor(abs(last.errorMM)))

                Text(language.ghostComparison(correct: vm.correctOffsetMM(for: q), user: vm.userOffsetMM))
                    .multilineTextAlignment(.center)
                    .font(.btFootnote)
                    .foregroundStyle(.btText)

                Text(last.guidance(offset: vm.userOffsetMM, in: language))
                    .multilineTextAlignment(.center)
                    .font(.btCaption)
                    .foregroundStyle(.btText)
            }

            if vm.limiter.isLimitReached {
                BTAdaptiveToolLimitGate(compact: true) { showSubscription = true }
            } else {
                Button(language.text(.sceneQuizNext)) { vm.nextQuestion() }
                    .buttonStyle(BTAdaptiveToolActionStyle(isPrimary: true))
            }
        }
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity)
        .background(Color.btSurface)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.lg))
    }

    private var limitCard: some View {
        BTAdaptiveToolLimitGate { showSubscription = true }
    }

    private func ratingColor(_ absMM: Double) -> Color {
        if absMM <= 2 { return .btSuccess }
        if absMM <= 6 { return .btWarning }
        return .btDestructive
    }
}

// MARK: - 拖动假想球的真台特写图

private struct AimPointDragFigure: View {
    @ObservedObject var vm: AimPointTrainingViewModel

    var body: some View {
        let r = CGFloat(AngleSceneCalculator.ballRadius)
        // P8.5：特写取景收紧（4.3R → 2.7R 半高），目标球占比放大约 60%。
        GeometryReader { geometry in
        let halfHeight = max(r * 2.7, 3 * r * geometry.size.height / max(1, geometry.size.width - 16))
        BTTableFigure(orientation: .landscape,
                      closeup: (center: .zero, halfHeight: halfHeight)) { proj in
            let d = proj.ballDiameter
            let target = CGPoint(x: proj.size.width / 2, y: proj.size.height * 0.34)
            let ghost = ghostCenter(target: target, d: d, phi: vm.userPhi)
            // G1 瞄准点 = 竖直瞄准线与过目标球心水平线的交点（垂足）。
            let userAimPoint = CGPoint(x: ghost.x, y: target.y)
            // Equal-radius tangent circles meet halfway between their centers.
            let contactPoint = CGPoint(x: (target.x + ghost.x) / 2,
                                       y: (target.y + ghost.y) / 2)
            // Q6（问题集合 v5 V4）：白瞄准线/红 ground truth 线与红瞄准点在本页收窄，
            // 仅本页传参，不改全局 `lineMainWidth`/dot 系数真源。此特写 d≈118pt、
            // lineMainWidth 恒被钳到上限 3.2pt，收到 ~1.8pt 仍清晰可辨。
            let aimLineW = max(1.2, proj.lineMainWidth * 0.55)

            ZStack {
                // P8.1：过目标球心的水平线（= G1 定义中垂直于瞄准线的直线）。
                Path { p in
                    p.move(to: CGPoint(x: 6, y: target.y))
                    p.addLine(to: CGPoint(x: proj.size.width - 6, y: target.y))
                }
                .stroke(FigureLine.hint.opacity(0.7),
                        style: StrokeStyle(lineWidth: proj.lineHintWidth, dash: [5, 4]))

                // Thickness reference through contact, parallel to the vertical aim line.
                Path { p in
                    p.move(to: CGPoint(x: contactPoint.x, y: proj.size.height - 6))
                    p.addLine(to: CGPoint(x: contactPoint.x, y: target.y - d * 0.9))
                }
                .stroke(FigureLine.hint.opacity(0.7),
                        style: StrokeStyle(lineWidth: proj.lineHintWidth, dash: [5, 4]))

                // 用户瞄准线：白实线，竖直穿假想球心，延伸过水平线（G1 交点可见）。
                Path { p in
                    p.move(to: CGPoint(x: ghost.x, y: proj.size.height - 6))
                    p.addLine(to: CGPoint(x: ghost.x, y: target.y - d * 0.9))
                }
                .stroke(FigureLine.aim, lineWidth: aimLineW)

                // 提交后：正确瞄准线（红色）+ 正确瞄准点（水平线上的交点，条 8.3/8.4）。
                if vm.showResult {
                    let correct = ghostCenter(target: target, d: d, phi: vm.correctPhi)
                    Path { p in
                        p.move(to: CGPoint(x: correct.x, y: proj.size.height - 6))
                        p.addLine(to: CGPoint(x: correct.x, y: target.y - d * 0.9))
                    }
                    .stroke(Color(uiColor: TrajectoryStyle.aimPointColor),
                            lineWidth: aimLineW)
                    BTAimPointDot(diameter: max(5, d * 0.075))
                        .position(CGPoint(x: correct.x, y: target.y))
                }

                BTFigureBall(number: 1, diameter: d).position(target)
                // P8.2：假想球不再带球心红点。
                BTGhostCircle(diameter: d, showsAimPoint: false).position(ghost)
                BTAimPointDot(diameter: max(4, d * 0.06))
                    .position(contactPoint)
                    .opacity(vm.showResult ? 0.55 : 1)
                // P8.3：G1 瞄准点用红色小点标注（提交后与正确点同屏对照）。
                BTAimPointDot(diameter: max(4, d * 0.06))
                    .position(userAimPoint)
                    .opacity(vm.showResult ? 0.55 : 1)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 2)
                    .onChanged { value in
                        guard !vm.showResult else { return }
                        let vx = value.location.x - target.x
                        let vy = value.location.y - target.y
                        guard abs(vx) + abs(vy) > 0.001 else { return }
                        // φ：0 = 正下方，右偏为正；钳在 ±90° 内（母球始终从下方来）。
                        let phi = atan2(Double(vx), Double(max(vy, 0.0001)))
                        vm.userPhi = min(max(phi, -.pi / 2), .pi / 2)
                    }
            )
            // F-SA-04：拖动跟手 1:1，去掉 value: userPhi 的隐式动画。
        }
        }
    }

    /// 假想球心：目标球心 + 2R×(sin φ, cos φ)（φ=0 正下方）。
    private func ghostCenter(target: CGPoint, d: CGFloat, phi: Double) -> CGPoint {
        CGPoint(x: target.x + d * CGFloat(Foundation.sin(phi)),
                y: target.y + d * CGFloat(Foundation.cos(phi)))
    }
}

#Preview {
    NavigationStack {
        AimPointTrainingView()
            .modelContainer(ModelContainerFactory.makeInMemoryContainer())
            .environmentObject(SubscriptionManager.shared)
    }
    .preferredColorScheme(.dark)
}

extension AimPointTrainingViewModel.Question {
    func cutPrompt(in language: CueLanguage) -> String {
        language.text(cutsRight ? .ghostRightCut : .ghostLeftCut)
            .replacingOccurrences(of: "{value}", with: String(Int(angleDegrees)))
    }

    func guide(in language: CueLanguage) -> String {
        language.text(cutsRight ? .ghostRightGuide : .ghostLeftGuide)
    }
}

extension AimPointTrainingViewModel.RoundResult {
    func errorReadout(in language: CueLanguage) -> String {
        language.ghostMillimeters(.ghostError, errorMM, signed: true)
    }

    func guidance(offset: Double, in language: CueLanguage) -> String {
        if offset < 0 { return language.text(.historyAimWrongSide) }
        if errorMM == 0 { return language.text(.quizExact) }
        return language.text(errorMM > 0 ? .ghostTooThin : .ghostTooFull)
    }
}

extension CueLanguage {
    func ghostMillimeters(_ key: Key, _ value: Double, signed: Bool = false) -> String {
        let prefix = signed && value >= 0 ? "+" : ""
        return text(key).replacingOccurrences(of: "{value}", with: prefix + String(format: "%.1f", value))
    }

    func ghostComparison(correct: Double, user: Double) -> String {
        text(.ghostCompare)
            .replacingOccurrences(of: "{correct}", with: String(format: "%.1f", correct))
            .replacingOccurrences(of: "{user}", with: String(format: "%.1f", user))
    }
}
