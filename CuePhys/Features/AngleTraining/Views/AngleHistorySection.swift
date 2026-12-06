import SwiftUI
import SwiftData

/// 误差趋势图「角袋 / 中袋」筛选（F-AK-11：与时段 `BTSegmentedTab` 同形态）。
private enum PocketTrendFilter: String, CaseIterable {
    case corner = "角袋"
    case side = "中袋"
}

/// Embeddable content block (no outer ScrollView) that renders the
/// aggregate angle-training statistics: quiz-type filter + 2×2 stat grid
/// + time-range segmented tab + trend chart + range analysis.
struct AngleHistorySection: View {
    var ownerKey: String = DeviceGuestIdentity.ownerKey()
    var isActive = true
    @Environment(TrainingReadService.self) private var readService
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var reads = TrainingAnalyticsPageState()
    @State private var readClock = Date()
    @State private var readRefresh = 0
    private var visible: Bool { isActive && scenePhase == .active }
    private var scope: TrainingReadScope {
        .init(ownerKey:ownerKey,now:readClock,calendar:.current,contentVersion:"cognitive-statistics-v1")
    }
    private var readKey: String {
        "\(vm.readRequest(scope:scope))|\(readService.refreshKey)|\(visible)|\(readRefresh)"
    }
    private var usableRead: TrainingAnalyticsRead.Cached? {
        reads.visibleValue(service: readService, request: vm.readRequest(scope: scope))
    }
    private func retryReads() { readService.retry(); readRefresh += 1 }

    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var vm = AngleHistoryViewModel()
    @State private var selectedPocket: PocketTrendFilter = .corner

    var body: some View {
        ProAccessGate { authorizedContent }
            .accessibilityHidden(!visible)
    }

    private var authorizedContent: some View {
        VStack(spacing: Spacing.xxl) {
            if let error = reads.errorMessage, usableRead == nil {
                BTEmptyState(icon:"exclamationmark.triangle",title:"加载失败",subtitle:error,actionTitle:"重试",action:retryReads)
            } else if usableRead == nil {
                TrainingReadStatus(isPending:true,failed:readService.preparationFailed,retry:retryReads)
            } else if !vm.hasReadResults {
                BTEmptyState(icon: "chart.line.uptrend.xyaxis",
                             title: "还没有训练记录",
                             subtitle: "完成训练后，分角度的均差将在这里显示")
            } else {
                quizTypeFilter
                Picker("成绩口径", selection: $vm.cohortSelection) {
                    Text("最近口径").tag(String?.none)
                    ForEach(vm.availableCohorts, id: \.self) { Text(cohortLabel($0)).tag(Optional($0)) }
                }
                .accessibilityIdentifier("history.trainingCohort")
                BTSegmentedTab(tabs: AngleTimeRange.allCases,
                               selected: $vm.timeRange) { $0.rawValue }

                if vm.totalQuestions == 0 {
                    BTEmptyState(icon: "chart.line.uptrend.xyaxis",
                                 title: "该类型暂无数据",
                                 subtitle: "尝试切换类型筛选或时间范围")
                } else {
                    rangeAnalysis
                }
            }
        }
        .accessibilityIdentifier(reads.isCurrent(vm.readRequest(scope:scope),revision:readService.generation,memory:readService.memoryRevision) ? "statistics.cognitive.ready" : "statistics.cognitive.updating")
        .overlay(alignment:.top) {
            if usableRead != nil {
                TrainingReadStatus(isPending:readService.isPreparing || reads.isLoading,
                                   failed:readService.preparationFailed || reads.errorMessage != nil,hasUsableContent:true,retry:retryReads)
            }
        }
        .task(id:readKey) {
            vm.enableSummaryReads()
            guard visible else { return }
            let request = vm.readRequest(scope:scope), revision = readService.generation, memory = readService.memoryRevision
            if case .cognitive(let value) = await reads.load(service:readService,request:request) {
                guard !Task.isCancelled, visible, vm.readRequest(scope:scope) == request else { return }
                do {
                    try readService.validateOverviewPublication(ownerKey:ownerKey,generation:revision,memoryRevision:memory)
                    vm.acceptReadSummary(value)
                } catch is CancellationError { return }
                catch { print("[AngleHistorySection] Publication rejected: \(error)") }
            }
        }
        .onChange(of:vm.timeRange) { _, _ in readClock = Date() }
        .onChange(of:vm.quizTypeFilter) { _, _ in readClock = Date() }
        .onChange(of:vm.cohortSelection) { _, _ in readClock = Date() }
        .onChange(of:scenePhase) { _, value in if value == .active { readClock = Date() } }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in readClock = Date() }
        .onReceive(NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange)) { _ in readClock = Date(); readRefresh += 1 }
    }

    private func cohortLabel(_ value: String) -> String {
        let parts = value.components(separatedBy: " · ").map {
            $0 == "混合视图" ? "2D+3D" : $0
        }
        guard parts.count == 3 else { return parts.joined(separator: " · ") }
        return AngleQuizType(rawValue: parts[0]).displayNameZh + " · "
            + (parts[1] == "legacy" ? "旧版" : "新版") + " · " + parts[2]
    }

    // MARK: - Quiz Type Filter

    private var quizTypeFilter: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.sm) {
                ForEach(AngleQuizTypeFilter.allCases, id: \.self) { filter in
                    Button {
                        vm.quizTypeFilter = filter
                    } label: {
                        Text(filter.title)
                            .font(.btCaption)
                            .fontWeight(vm.quizTypeFilter == filter ? .semibold : .regular)
                            .foregroundStyle(vm.quizTypeFilter == filter ? .white : .btTextSecondary)
                            .padding(.horizontal, Spacing.md)
                            .padding(.vertical, Spacing.sm)
                            .background(vm.quizTypeFilter == filter ? Color.btPrimary : Color.btBGSecondary)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(vm.quizTypeFilter == filter ? Color.clear : Color.btSeparator, lineWidth: 1)
                            )
                    }
                    // F-AK-06：筛选 chip 共享 press，对齐 segmentedPill 手感。
                    .buttonStyle(BTPressableStyle.capsule)
                    .accessibilityIdentifier("statistics.quizFilter." + filter.rawValue)
                    .accessibilityAddTraits(vm.quizTypeFilter == filter ? .isSelected : [])
                }
            }
        }
    }

    // MARK: - 2×2 Stats Grid

    private var statsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())],
                  spacing: Spacing.lg) {
            statCard(icon: "number", iconColor: .btPrimary,
                     label: "总测试次数", value: "\(vm.totalQuestions)")
            statCard(icon: "arrow.left.arrow.right", iconColor: .btAccent,
                     label: "平均误差", value: vm.validSampleCount == 0 ? "—" : String(format: "%.1f%@", vm.overallAverageError, vm.unit))
            statCard(icon: "trophy.fill", iconColor: .btPrimary,
                     label: "最佳成绩", value: vm.validSampleCount == 0 ? "—" : String(format: "%.1f%@", vm.bestScore, vm.unit))
            statCard(icon: "checkmark.circle.fill", iconColor: .btPrimary,
                     label: "正确率", value: String(format: "%.0f%%", vm.accurateRate * 100))
        }
    }

    private func statCard(icon: String, iconColor: Color, label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(spacing: Spacing.xs) {
                Image(systemName: icon)
                    .font(.btCallout)
                    .foregroundStyle(iconColor)
                Text(label)
                    .font(.btCaption2)
                    .foregroundStyle(.btTextSecondary)
                    .textCase(.uppercase)
            }
            Text(value)
                .font(.btStatNumber)
                .foregroundStyle(.btText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.lg)
        .background(.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        .shadow(color: colorScheme == .dark ? .clear : Color.black.opacity(0.02),
                radius: 4, x: 0, y: 1)
    }

    // MARK: - Trend Section

    private var trendSection: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text("误差趋势")
                    .font(.btHeadline)
                    .foregroundStyle(.btPrimary)
                BTSegmentedTab(
                    tabs: PocketTrendFilter.allCases,
                    selected: $selectedPocket
                ) { $0.rawValue }
            }

            if activeTrend.isEmpty {
                Text("数据不足")
                    .font(.btCallout)
                    .foregroundStyle(.btTextTertiary)
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else {
                TrendLineChart(cornerPoints: vm.cornerTrend,
                               sidePoints: vm.sideTrend,
                               selectedPocket: selectedPocket, unit: vm.unit)
                    .frame(height: 180)
            }

            HStack(spacing: Spacing.lg) {
                HStack(spacing: Spacing.xs) {
                    Circle().fill(Color.btPrimary).frame(width: 8, height: 8)
                    Text("角袋").font(.btCaption2).foregroundStyle(.btTextSecondary)
                }
                HStack(spacing: Spacing.xs) {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color.btAccent.opacity(0.7))
                        .frame(width: 10, height: 2)
                    Text("中袋").font(.btCaption2).foregroundStyle(.btTextSecondary)
                }
            }
        }
        .padding(Spacing.lg)
        .background(.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        .shadow(color: colorScheme == .dark ? .clear : Color.black.opacity(0.02),
                radius: 4, x: 0, y: 1)
    }

    private var activeTrend: [AngleHistoryViewModel.TrendPoint] {
        switch selectedPocket {
        case .corner: return vm.cornerTrend
        case .side: return vm.sideTrend
        }
    }

    // MARK: - Range Analysis

    private var rangeAnalysis: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("角度区间分析")
                    .font(.btHeadline)
                    .foregroundStyle(.btPrimary)
                Text("各角度范围均差")
                    .font(.btCaption)
                    .foregroundStyle(.btTextSecondary)
            }

            VStack(spacing: Spacing.lg) {
                ForEach(vm.rangeStats) { range in
                    rangeRow(range: range)
                }
            }
        }
        .padding(Spacing.lg)
        .background(.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        .shadow(color: colorScheme == .dark ? .clear : Color.black.opacity(0.02),
                radius: 4, x: 0, y: 1)
    }

    private func rangeRow(range: AngleHistoryViewModel.RangeStat) -> some View {
        HStack {
            Text(range.label).font(.btCaption).foregroundStyle(.btTextSecondary)
            Spacer()
            VStack(alignment: .trailing, spacing: Spacing.xs) {
                Text(range.meanError.map { String(format: "均差 %.1f%@", $0, vm.unit) } ?? "均差 —")
                    .font(.btCaption).fontWeight(.semibold)
                Text("\(range.sampleCount ?? 0)题")
                    .font(.btCaption2).foregroundStyle(.btTextSecondary)
            }
        }
    }

    private func barColor(for rate: Double) -> Color {
        if rate >= 0.75 { return .btPrimary }
        if rate >= 0.5 { return .btAccent }
        return .btDestructive
    }
}

// MARK: - Canvas line chart (dual line)

private struct TrendLineChart: View {
    let cornerPoints: [AngleHistoryViewModel.TrendPoint]
    let sidePoints: [AngleHistoryViewModel.TrendPoint]
    let selectedPocket: PocketTrendFilter
    let unit: String

    var body: some View {
        Canvas { ctx, size in
            let primary = cornerPoints
            let secondary = sidePoints
            guard !primary.isEmpty || !secondary.isEmpty else { return }

            let allErrors = (primary + secondary).map(\.averageError)
            let maxErr = max(allErrors.max() ?? 1, 5)
            let padX: CGFloat = unit == "mm" ? 46 : 30
            let padTop: CGFloat = 8
            let padBot: CGFloat = 24
            let chartW = size.width - padX
            let chartH = size.height - padTop - padBot

            for step in stride(from: 0, through: maxErr, by: max(1, (maxErr / 4).rounded(.up))) {
                let y = padTop + chartH * (1 - step / maxErr)
                ctx.draw(Text("\(Int(step))\(unit)").font(.btCaption2).foregroundColor(.btTextTertiary),
                         at: CGPoint(x: padX / 2, y: y), anchor: .center)
                var gridLine = Path()
                gridLine.move(to: CGPoint(x: padX, y: y))
                gridLine.addLine(to: CGPoint(x: size.width, y: y))
                ctx.stroke(gridLine, with: .color(Color.btSeparator.opacity(0.3)),
                           style: StrokeStyle(lineWidth: 0.5, dash: [4, 4]))
            }

            let sideSelected = selectedPocket == .side
            let mainPts = sideSelected ? secondary : primary
            let altPts = sideSelected ? primary : secondary

            if altPts.count >= 2 {
                drawLine(ctx: ctx, points: altPts, maxErr: maxErr,
                         padX: padX, padTop: padTop, chartW: chartW, chartH: chartH,
                         color: sideSelected ? .btPrimary : .btAccent,
                         dashed: true, showDots: false)
            }

            if mainPts.count >= 2 {
                drawLine(ctx: ctx, points: mainPts, maxErr: maxErr,
                         padX: padX, padTop: padTop, chartW: chartW, chartH: chartH,
                         color: sideSelected ? .btAccent : .btPrimary,
                         dashed: false, showDots: true)
            }

            let labelPts = mainPts.isEmpty ? altPts : mainPts
            let labelStep = max(1, labelPts.count / 6)
            for i in stride(from: 0, to: labelPts.count, by: labelStep) {
                let x = padX + chartW * CGFloat(i) / CGFloat(max(labelPts.count - 1, 1))
                ctx.draw(Text("\(labelPts[i].groupIndex)").font(.btCaption2).foregroundColor(.btTextTertiary),
                         at: CGPoint(x: x, y: size.height - 4), anchor: .bottom)
            }
        }
    }

    private func drawLine(ctx: GraphicsContext, points: [AngleHistoryViewModel.TrendPoint],
                          maxErr: Double, padX: CGFloat, padTop: CGFloat,
                          chartW: CGFloat, chartH: CGFloat, color: Color,
                          dashed: Bool, showDots: Bool) {
        func xPos(_ i: Int) -> CGFloat {
            padX + chartW * CGFloat(i) / CGFloat(max(points.count - 1, 1))
        }
        func yPos(_ v: Double) -> CGFloat {
            padTop + chartH * (1 - min(v / maxErr, 1))
        }

        var line = Path()
        for (i, p) in points.enumerated() {
            let pt = CGPoint(x: xPos(i), y: yPos(p.averageError))
            if i == 0 { line.move(to: pt) } else { line.addLine(to: pt) }
        }

        let style = dashed
            ? StrokeStyle(lineWidth: 1.5, dash: [4, 2])
            : StrokeStyle(lineWidth: 2)
        ctx.stroke(line, with: .color(dashed ? color.opacity(0.7) : color), style: style)

        if showDots {
            for (i, p) in points.enumerated() {
                let pt = CGPoint(x: xPos(i), y: yPos(p.averageError))
                let r: CGFloat = 4
                ctx.fill(Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r,
                                                width: 2 * r, height: 2 * r)),
                         with: .color(color))
            }
        }
    }
}

// MARK: - Preview

#if DEBUG
#Preview("Light") {
    NavigationStack {
        ScrollView { AngleHistorySection().padding(Spacing.lg) }
            .background(.btBG)
    }
    .trainingReadPreview()
}

#Preview("Dark") {
    NavigationStack {
        ScrollView { AngleHistorySection().padding(Spacing.lg) }
            .background(.btBG)
    }
    .trainingReadPreview()
    .preferredColorScheme(.dark)
}
#endif
