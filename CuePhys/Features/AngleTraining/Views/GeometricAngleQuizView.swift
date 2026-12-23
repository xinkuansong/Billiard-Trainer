import SwiftUI
import SwiftData

struct GeometricAngleQuizView: View {
    @Environment(\.cueLanguage) private var language
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @StateObject private var vm: GeometricAngleViewModel
    @State private var showSubscription = false
    /// 条 5：弃系统键盘（弹出遮输入框/确认键），改用 2D 瞄准训练同款数字键盘 HUD。
    @State private var isInputting = false
    /// F-AK-05：重置统计属破坏性清空，仅补确认闸。
    @State private var showResetConfirm = false
    @State private var layoutHeights: [String: CGFloat] = [:]

    init() {
        _vm = StateObject(wrappedValue: GeometricAngleViewModel(limiter: .shared))
    }

    // C2：宿主与读数跟随系统主题，桌面示意图保留深色材质。
    // C31：本页无可配显示项（无 SCN 台面网格）→ 不并三点；重置统计保留独立 trailing。
    var body: some View {
        GeometryReader { available in
        ZStack {
            ScrollView {
                VStack(spacing: Spacing.lg) {
                    angleCanvas
                        .frame(height: min(320, max(1, available.size.height
                            - (layoutHeights["stats"] ?? 0)
                            - (layoutHeights["actions"] ?? 0)
                            - (layoutHeights["keypad"] ?? 0)
                            - Spacing.lg * 2)))
                        .clipShape(RoundedRectangle(cornerRadius: BTRadius.lg))

                    actionChips
                        .background(heightReader("actions"))

                    if vm.showResult {
                        resultSection
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    } else if vm.limiter.isLimitReached {
                        limitReachedCard
                            .transition(.opacity)
                    }

                    // Preserve past answers, but never direct a locked player to a missing button.
                    if !vm.sessionResults.isEmpty || !vm.limiter.isLimitReached {
                        recentPerformance
                            // Reserve space while entering an answer to keep the question stationary.
                            .opacity(isInputting ? 0 : 1)
                            .accessibilityHidden(isInputting)
                            .allowsHitTesting(!isInputting)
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
            .safeAreaInset(edge: .top, spacing: 0) {
                statsCapsule.learnDocumentWidth().background(heightReader("stats"))
            }

            // C30：NumericKeypadHUD 与 SceneAiming 同构——全屏 ZStack 底浮层（不改内容高度）。
            if isInputting, !vm.showResult, !vm.limiter.isLimitReached {
                keypadOverlay
            } else {
                // Measure the real compact keypad before answering as well.
                // Reserving the same space in both states keeps the figure stable.
                keypadOverlay.hidden().accessibilityHidden(true).allowsHitTesting(false)
            }
        }
        .onPreferenceChange(AngleQuizHeightKey.self) { layoutHeights = $0 }
        }
        .background { DailyTableOrientation(landscape: false, allowsTabletRotation: true) }
        .animation(BTMotion.easeChrome, value: isInputting)
        .angleSaveErrorBanner(message: vm.saveErrorMessage) { vm.retryFailedSaves() }
        .trainingBackgroundMusic()
        .btAdaptiveToolChrome(language.text(.historyCognitivePrediction))
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(language.text(.historyCognitivePrediction)).font(.btHeadline).foregroundStyle(.btPrimary)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { showResetConfirm = true } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .foregroundStyle(.btText)
                }
                .accessibilityLabel(language.text(.quizStatsReset))
            }
        }
        .confirmationDialog(language.text(.quizStatsReset), isPresented: $showResetConfirm, titleVisibility: .visible) {
            Button(language.text(.layoutCancel), role: .cancel) {}
            Button(language.text(.layoutReset), role: .destructive) { vm.resetStatistics() }
        } message: {
            Text(language.text(.quizResetWarning))
        }
        .onAppear {
            vm.configure(context: modelContext)
            vm.generateRandomAngle()
            // UITest-only 确定性角度（含 0°）。launch 注入多为 String/NSNumber，不能只 as? Double。
            // 例：`-geometricQuiz.forcedAngle 90` / `45` / `0`。未注入时 object==nil，生产不变。
            if let obj = UserDefaults.standard.object(forKey: PracticeStorageKey.geometricQuizForcedAngle) {
                let forced: Double?
                if let d = obj as? Double { forced = d }
                else if let n = obj as? NSNumber { forced = n.doubleValue }
                else if let s = obj as? String { forced = Double(s) }
                else { forced = nil }
                if let forced {
                    vm.currentAngle = min(max(forced, 0), 90)
                    // 未注入 side 时钉右侧，保证截图/取证可复现。
                    vm.currentSide = .right
                }
            }
            if let raw = UserDefaults.standard.string(forKey: PracticeStorageKey.geometricQuizForcedSide)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased(),
               let side = AnglePredictionSide(rawValue: raw) {
                vm.currentSide = side
            }
        }
        .onReceive(subscriptionManager.$isPremium) { premium in
            vm.limiter.isPremium = premium
        }
        .sheet(isPresented: $showSubscription) {
            SubscriptionView()
                .environmentObject(subscriptionManager)
        }
    }

    // MARK: - Canvas

    private func heightReader(_ name: String) -> some View {
        GeometryReader { proxy in
            Color.clear.preference(key: AngleQuizHeightKey.self, value: [name: proxy.size.height])
        }
    }

    private var angleCanvas: some View {
        AnglePredictionFigure(
            angle: vm.currentAngle,
            side: vm.currentSide,
            showReference: vm.showReferenceGrid,
            showResult: vm.showResult
        )
        .environment(\.colorScheme, .dark)
        .accessibilityIdentifier("geometric.figure")
    }

    // MARK: - Top stats capsule（统一指标条）

    /// 统一左对齐（ADR-P11-08）：与其他暗色场景页的顶部信息胶囊同一基线。
    private var statsCapsule: some View {
        HStack {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Spacing.sm) {
                    attemptMetrics
                    divider
                    errorMetrics
                }
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.sm)
                .background(Color.btSurface, in: Capsule())
                .fixedSize()
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    HStack(spacing: Spacing.sm) { attemptMetrics }
                    HStack(spacing: Spacing.sm) { errorMetrics }
                }
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.sm)
                .background(Color.btSurface, in: RoundedRectangle(cornerRadius: BTRadius.lg))
            }
            .foregroundStyle(.btText)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.top, Spacing.xs)
        .padding(.bottom, Spacing.sm)
    }

    @ViewBuilder private var attemptMetrics: some View {
        BTAdaptiveToolReadout(label: language.text(.quizAttempts), value: "\(vm.practiceCount)")
        divider
        BTAdaptiveToolReadout(label: language.text(.quizPercent), value: String(format: "%.0f%%", vm.accuracyRate))
    }

    @ViewBuilder private var errorMetrics: some View {
        BTAdaptiveToolReadout(label: language.text(.quizAverage), value: String(format: "%.1f°", vm.averageError))
        if !vm.limiter.isPremium {
            divider
            BTAdaptiveToolReadout(label: language.text(.quizLeft), value: "\(vm.limiter.remainingToday)", size: .compact)
        }
    }

    private var divider: some View {
        Rectangle().fill(Color.btSeparator).frame(width: 1, height: 16)
    }

    // MARK: - 操作胶囊行（统一胶囊语言；置于画布下方避免遮挡表单）

    private var actionChips: some View {
        HStack(spacing: Spacing.sm) {
            actionChip(icon: "die.face.5.fill", title: language.text(.quizShuffle), filled: false) {
                withAnimation(BTMotion.easeChrome) {
                    isInputting = false
                }
                vm.generateRandomAngle()
            }
            .disabled(vm.limiter.isLimitReached)
            .opacity(vm.limiter.isLimitReached ? 0.4 : 1)

            actionChip(icon: vm.showReferenceGrid ? "eye.slash.fill" : "scope",
                       title: vm.showReferenceGrid ? language.text(.quizHideGuide) : language.text(.quizShowGuide),
                       filled: false) {
                vm.showReferenceGrid.toggle()
            }

            Spacer()

            // 答题（条 5：交互对齐 2D 瞄准训练——主操作弹数字键盘 HUD）。
            if vm.currentAngle > 0, !vm.showResult, !vm.limiter.isLimitReached, !isInputting {
                actionChip(icon: "pencil.and.list.clipboard", title: language.text(.layoutAnswer), filled: true) {
                    vm.userInput = ""
                    withAnimation(BTMotion.easeChrome) {
                        isInputting = true
                    }
                }
            }
        }
    }

    // MARK: - 数字键盘 HUD（C30：与 SceneAiming 同构 ZStack 底浮层）

    private var keypadOverlay: some View {
        NumericKeypadHUD(
            input: $vm.userInput,
            title: language.text(.quizEstimate),
            subtitle: language.text(.quizRange),
            compact: true,   // P5.1：紧凑键盘，不遮挡「换题 / 显示参考」
            onSubmit: {
                vm.submitAnswer()
                guard vm.showResult else { return }
                withAnimation(BTMotion.easeChrome) {
                    isInputting = false
                }
            },
            onCancel: {
                vm.userInput = ""
                withAnimation(BTMotion.easeChrome) {
                    isInputting = false
                }
            }
        )
        .frame(maxWidth: 720)
        .background(heightReader("keypad"))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private func actionChip(icon: String, title: String, filled: Bool,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ViewThatFits(in: .horizontal) {
                Label(title, systemImage: icon).fixedSize()
                Text(title).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityLabel(title)
            .buttonStyle(BTAdaptiveToolActionStyle(isPrimary: filled))
    }

    // MARK: - Freemium Gate

    private var recentPerformance: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack(alignment: .firstTextBaseline) {
                Text(language.text(.quizRound))
                    .font(.btSubheadlineSemibold)
                    .foregroundStyle(.btText)
                Spacer()
                if !vm.sessionResults.isEmpty {
                    let count = min(vm.sessionResults.count, 5)
                    Text(language.countText(count == 1 ? .quizRecentOne : .quizRecentMany, count))
                        .font(.btCaption)
                        .foregroundStyle(.btText)
                }
            }

            if vm.sessionResults.isEmpty {
                Text(language.text(.quizFirstStep))
                    .font(.btFootnote)
                    .foregroundStyle(.btText)
                    .accessibilityIdentifier("geometric.recent.empty")
                Text(language.text(.quizReviewHint))
                    .font(.btCaption)
                    .foregroundStyle(.btText)
            } else {
                HStack {
                    Text(language.text(.quizCompare))
                    Spacer()
                    Text(language.text(.quizDifference))
                }
                .font(.btCaption)
                .foregroundStyle(.btText)

                VStack(spacing: 0) {
                    ForEach(Array(vm.sessionResults.indices.suffix(5).reversed()), id: \.self) { index in
                        let record = vm.sessionResults[index]
                        let latest = index == vm.sessionResults.count - 1
                        HStack(spacing: Spacing.sm) {
                            Text("\(index + 1)")
                                .font(.btCaption)
                                .foregroundStyle(.btText)
                                .frame(minWidth: Spacing.xl, alignment: .leading)
                            Text("\(Int(record.userAngle))°")
                                .foregroundStyle(.btText)
                            Image(systemName: "arrow.right")
                                .font(.btCaption)
                                .foregroundStyle(.btText)
                                .accessibilityHidden(true)
                            Text(String(format: "%.1f°", record.actualAngle))
                                .foregroundStyle(.btText)
                            Spacer(minLength: Spacing.xs)
                            Text(language.quizDeviation(record))
                                .foregroundStyle(record.rating.color)
                        }
                        .font(latest ? .btFootnote.weight(.semibold) : .btFootnote)
                        .monospacedDigit()
                        .padding(.vertical, Spacing.sm)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(language.quizReviewText(record, number: index + 1))
                        .accessibilityIdentifier("geometric.recent.row.\(index + 1)")

                        if index != max(0, vm.sessionResults.count - 5) {
                            Rectangle()
                                .fill(Color.btSeparator)
                                .frame(height: 0.5)
                                .accessibilityHidden(true)
                        }
                    }
                }
            }
        }
        .padding(.top, Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var limitReachedCard: some View {
        BTAdaptiveToolLimitGate { showSubscription = true }
    }

    // MARK: - Result

    private var resultSection: some View {
        VStack(spacing: Spacing.lg) {
            if let last = vm.sessionResults.last {
                HStack {
                    Text(language.quizRating(vm.lastErrorRating))
                        .font(.btSubheadlineMedium)
                        .foregroundStyle(.white)
                        .padding(.horizontal, Spacing.md)
                        .padding(.vertical, Spacing.xs)
                        .background(vm.lastErrorRating.color)
                        .clipShape(Capsule())
                    Spacer()
                }

                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(language.quizResultText(last))
                        .monospacedDigit()
                        .accessibilityIdentifier("geometric.answer")
                    Text(language.text(.quizError).replacingOccurrences(of: "{value}", with: String(Int(round(last.error)))))
                        .font(.btTitle)
                        .monospacedDigit()
                        .foregroundStyle(vm.lastErrorRating.color)
                }
                .font(.btBody)
                .foregroundStyle(.btText)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if vm.limiter.isLimitReached {
                BTAdaptiveToolLimitGate(compact: true) { showSubscription = true }
            } else {
                Button(language.text(.layoutNextQuestion)) { vm.nextQuestion() }
                    .buttonStyle(BTAdaptiveToolActionStyle(isPrimary: true))
            }

            // 学↔练闭环（T-P18-51）：偏差较大 → 回看原理补课；随时可去真台把估角落地。
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Spacing.lg) { resultLinks }
                    .fixedSize(horizontal: true, vertical: false)
                VStack(spacing: Spacing.sm) { resultLinks }
            }
        }
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity)
        .background(Color.btSurface)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.lg))
    }

    @ViewBuilder private var resultLinks: some View {
        if vm.lastErrorRating == .off {
            resultLink(.aimingPrinciple, title: language.text(.practiceHomeAiming),
                       icon: "book", id: "geometric.reviewAiming")
        }
        resultLink(.sceneAiming2D, title: TrainingProject.angle.displayTitle(language: language),
                   icon: "target", id: "geometric.anglePractice")
    }

    private func resultLink(_ route: AngleRoute, title: String, icon: String, id: String) -> some View {
        NavigationLink(value: route) {
            Label(title, systemImage: icon)
                .font(.system(.footnote, design: .rounded, weight: .semibold))
                .foregroundStyle(.btText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, 7)
                .background(Capsule().fill(Color.btBGTertiary))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(BTPressableStyle.capsule)
        .accessibilityIdentifier(id)
    }
}

// MARK: - Angle Prediction Figure

extension CueLanguage {
    func quizRating(_ rating: GeometricAngleViewModel.ErrorRating) -> String {
        switch rating {
        case .accurate: text(.quizAccurate)
        case .close: text(.quizClose)
        case .off: text(.quizOff)
        }
    }

    func quizDeviation(_ record: GeometricAngleViewModel.AnswerRecord) -> String {
        if record.error == 0 { return text(.quizExact) }
        if record.error < 0.1 { return text(.quizTiny) }
        return text(record.userAngle > record.actualAngle ? .quizHigh : .quizLow)
            .replacingOccurrences(of: "{value}", with: String(format: "%.1f", record.error))
    }

    func quizReviewText(_ record: GeometricAngleViewModel.AnswerRecord, number: Int) -> String {
        text(.quizReview)
            .replacingOccurrences(of: "{index}", with: String(number))
            .replacingOccurrences(of: "{guess}", with: String(Int(record.userAngle)))
            .replacingOccurrences(of: "{actual}", with: String(format: "%.1f", record.actualAngle))
            .replacingOccurrences(of: "{difference}", with: quizDeviation(record))
    }

    // The result card rounds to full degrees. The recent answers retain tenths.
    func quizResultText(_ record: GeometricAngleViewModel.AnswerRecord) -> AttributedString {
        var result = AttributedString(text(.quizResult))
        for (slot, value) in [("{guess}°", Int(record.userAngle)), ("{actual}°", Int(round(record.actualAngle)))] {
            guard let range = result.range(of: slot) else { continue }
            var reading = AttributedString("\(value)°")
            reading.inlinePresentationIntent = .stronglyEmphasized
            result.replaceSubrange(range, with: reading)
        }
        return result
    }
}

private struct AngleQuizHeightKey: PreferenceKey {
    static let defaultValue: [String: CGFloat] = [:]
    static func reduce(value: inout [String: CGFloat], nextValue: () -> [String: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { _, latest in latest })
    }
}

/// 角度预测题面（真台化，T-P18-46 / 竖直 0°）：真实台呢特写上，以母球为顶点画出
/// 「竖直 0° 进球线参考 + 左右摆动的瞄准线」夹角。
/// 角度线 = 瞄准线语义（白实线，§1.2）；量角弧 = 品牌绿 + 白读数；
/// 参考线双侧镜像含 90°；答题无符号（左右同一 θ）。
/// 几何真源：`AnglePredictionGeometry`（SwiftUI：x 右 y 下；0°=(0,−1)）。
private struct AnglePredictionFigure: View {
    let angle: Double
    let side: AnglePredictionSide
    let showReference: Bool
    let showResult: Bool

    private let referenceDegrees = [15, 30, 45, 60, 75, 90]

    var body: some View {
        // 台呢特写：竖向覆盖约 0.62m 台面 → 球按真实球径成像（约 30pt），射线比例真实。
        BTTableFigure(orientation: .landscape,
                      closeup: (center: .zero, halfHeight: 0.31)) { proj in
            let d = proj.ballDiameter
            let ballR = d / 2
            let (vertex, rayLen) = AnglePredictionGeometry.layout(
                canvasSize: proj.size, ballRadius: ballR)
            let refEnd = AnglePredictionGeometry.zeroEnd(from: vertex, length: rayLen)
            let angEnd = AnglePredictionGeometry.point(
                from: vertex, length: rayLen, angleDegrees: angle, side: side)
            let arcR = rayLen * 0.28
            // K2：参考虚线单独缩短至球缘前，避免后绘制的 1 号球遮住刻度。
            let refRayLen = max(rayLen - ballR, rayLen * 0.72)

            ZStack {
                if showReference {
                    ForEach(AnglePredictionSide.allCases, id: \.self) { refSide in
                        ForEach(referenceDegrees, id: \.self) { a in
                            let tip = AnglePredictionGeometry.point(
                                from: vertex, length: refRayLen,
                                angleDegrees: Double(a), side: refSide)
                            let label = AnglePredictionGeometry.point(
                                from: vertex, length: refRayLen + 12,
                                angleDegrees: Double(a), side: refSide)
                            Path { p in
                                p.move(to: vertex)
                                p.addLine(to: tip)
                            }
                            .stroke(FigureLine.hint.opacity(0.3),
                                    style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                            Text("\(a)°")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(.white.opacity(0.55))
                                .position(clamped(label, in: proj.size))
                        }
                    }
                }

                // 角度扇形高亮（夹角；品牌绿弱底）。弧段按几何采样，避免 SwiftUI 弧角约定歧义。
                if angle > 0 {
                    Path { p in
                        p.move(to: vertex)
                        p.addLine(to: AnglePredictionGeometry.zeroEnd(from: vertex, length: arcR))
                        appendArcSamples(&p, vertex: vertex, radius: arcR,
                                         angleDegrees: angle, side: side)
                        p.closeSubpath()
                    }
                    .fill(FigureLine.contact.opacity(0.13))
                }

                // 0° 参考线（竖直进球线语义）：对照线，白细线。
                Path { p in p.move(to: vertex); p.addLine(to: refEnd) }
                    .stroke(FigureLine.hint, lineWidth: proj.lineHintWidth)

                // 角度线：瞄准线语义（白实线 lineMain）。
                Path { p in p.move(to: vertex); p.addLine(to: angEnd) }
                    .stroke(FigureLine.aim, lineWidth: proj.lineMainWidth)

                // 量角弧：品牌绿。
                if angle > 0 {
                    Path { p in
                        p.move(to: AnglePredictionGeometry.zeroEnd(from: vertex, length: arcR))
                        appendArcSamples(&p, vertex: vertex, radius: arcR,
                                         angleDegrees: angle, side: side)
                    }
                    .stroke(FigureLine.contact, lineWidth: proj.lineHintWidth)
                }

                BTFigureBall(number: 1, diameter: d).position(angEnd)
                BTFigureBall(diameter: d).position(vertex)

                Text("0°")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.75))
                    .position(clamped(
                        CGPoint(x: refEnd.x + 16, y: refEnd.y + 2),
                        in: proj.size))

                if showResult {
                    let labelPt = AnglePredictionGeometry.point(
                        from: vertex, length: arcR + 22,
                        angleDegrees: angle / 2, side: side)
                    Text("\(Int(round(angle)))°")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Color.black.opacity(0.45), in: Capsule())
                        .position(clamped(labelPt, in: proj.size))
                }
            }
        }
    }

    /// 从 0° 沿 `side` 扫到 `angleDegrees` 的折线弧（不含起点，调用方先 move）。
    private func appendArcSamples(_ path: inout Path,
                                  vertex: CGPoint,
                                  radius: CGFloat,
                                  angleDegrees: Double,
                                  side: AnglePredictionSide) {
        let steps = max(8, Int(ceil(angleDegrees)))
        for i in 1...steps {
            let t = angleDegrees * Double(i) / Double(steps)
            path.addLine(to: AnglePredictionGeometry.point(
                from: vertex, length: radius, angleDegrees: t, side: side))
        }
    }

    /// 把标签位置钳入画布内（治贴边被裁）。
    private func clamped(_ p: CGPoint, in size: CGSize) -> CGPoint {
        CGPoint(x: min(max(p.x, 12), size.width - 12),
                y: min(max(p.y, 10), size.height - 10))
    }
}

#Preview("Light") {
    NavigationStack {
        GeometricAngleQuizView()
            .modelContainer(ModelContainerFactory.makeInMemoryContainer())
            .environmentObject(SubscriptionManager.shared)
    }
}

#Preview("Dark") {
    NavigationStack {
        GeometricAngleQuizView()
            .modelContainer(ModelContainerFactory.makeInMemoryContainer())
            .environmentObject(SubscriptionManager.shared)
    }
    .preferredColorScheme(.dark)
}
