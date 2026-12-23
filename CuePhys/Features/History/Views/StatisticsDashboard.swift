import SwiftUI

extension CueLanguage {
    func reportText(_ zh: String, _ hant: String, _ en: String) -> String {
        switch self { case .simplified: zh; case .traditional: hant; case .english: en }
    }
    func statsMinutes(_ n: Int) -> String {
        let h = n / 60, m = n % 60
        var parts = [String]()
        if h > 0 { parts.append(h.formatted() + reportText(" 小时", " 小時", " h")) }
        if h == 0 || m != 0 { parts.append(String(m) + reportText(" 分钟", " 分鐘", " min")) }
        return parts.joined(separator: " ")
    }
    func statsDays(_ n: Int) -> String { historyNumber(n == 1 ? .homeDaysOne : .homeDaysOther, n) }
    func statsSets(_ n: Int) -> String { historyNumber(n == 1 ? .setsOne : .setsOther, n) }
    func statsQuestions(_ n: Int) -> String { n.formatted() + reportText(" 题", " 題", n == 1 ? " question" : " questions") }
    func statsName(_ item: StatisticsInsights.Move) -> String {
        CueRecordText.display(item.title, id: item.key.drill, language: self)
    }
    func statsDate(_ date: Date, _ format: String) -> String {
        let f = DateFormatter()
        f.locale = historyLocale
        f.calendar = Calendar.current
        f.dateFormat = format
        return f.string(from: date)
    }
}

extension View {
    func reportCard() -> some View {
        self.padding(Spacing.lg)
            .background(Color.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.lg))
    }
    func insetReport() -> some View {
        self.font(.subheadline).padding(Spacing.md)
            .background(Color.btBG.opacity(0.6), in: RoundedRectangle(cornerRadius: BTRadius.md))
    }
}

/// Measure both labels at their ideal width before choosing the compact layout.
struct ReportPair<Leading: View, Trailing: View>: View {
    @ViewBuilder let leading: () -> Leading
    @ViewBuilder let trailing: () -> Trailing
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.sm) {
                leading().fixedSize(); Spacer(minLength: 0); trailing().fixedSize()
            }
            VStack(alignment: .leading, spacing: 4) { leading(); trailing() }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ReportLine: View {
    let label: String, value: String
    init(_ label: String, _ value: String) { self.label = label; self.value = value }
    var body: some View {
        ReportPair {
            Text(label).foregroundStyle(Color.btTextSecondary)
        } trailing: {
            Text(value).monospacedDigit()
        }.font(.footnote).accessibilityElement(children: .combine)
    }
}

struct ReportDisclosure<Label: View, Detail: View>: View {
    let id: String
    @Binding var opened: Set<String>
    @ViewBuilder let label: () -> Label
    @ViewBuilder let detail: () -> Detail
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                if opened.contains(id) { opened.remove(id) } else { opened.insert(id) }
            } label: {
                HStack(spacing: Spacing.sm) {
                    label().frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: opened.contains(id) ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold)).foregroundStyle(Color.btTextSecondary)
                }
                .padding(.vertical, Spacing.sm)
                .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("statistics." + id)
            .accessibilityAddTraits(opened.contains(id) ? .isSelected : [])
            if opened.contains(id) { detail().padding(.bottom, Spacing.sm) }
        }.id(id)
    }
}

struct StatisticsDashboard: View {
    let report: TrainingStatisticsReadSummary
    @Binding var period: StatisticsTimeRange
    let ready: Bool
    let ownerKey: String
    let isActive: Bool
    @State var chosenGroups: [String:String] = [:]
    @State private var showHistory = false
    @Environment(\.cueLanguage) var lang
    @Environment(AppRouter.self) private var router
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var textSize
    @State var opened: Set<String> = []
    @State private var selected: Int?
    var info: StatisticsInsights { report.insights }
    var tr: (String,String,String) -> String { lang.reportText }
    private var cognitiveColor: Color {
        if #available(iOS 18, *) {
            return .btPrimary.mix(with: scheme == .dark ? .btText : .btBGSecondary, by: scheme == .dark ? 0.53 : 0.42)
        }
        return .btAccent
    }
    private var disclosureIDs: Set<String> {
        var result = Set(report.categoryScores.map { "category." + $0.category })
        for type in info.quizzes.keys { result.insert("quiz." + type) }
        for kind in info.simulations.keys { result.insert("simulation." + kind) }
        if report.trainingDays > 0 { result.insert("frequency") }
        if report.daysByKind.tool > 0 { result.insert("tools") }
        return result
    }
    private var span: String {
        let format = report.range == .year ? "yyyy.MM.dd" : tr("M月d日","M月d日","MMM d")
        return lang.statsDate(report.start, format) + " – " + lang.statsDate(report.now, format)
    }
    private var largeEnglish: Bool { lang == .english && textSize.isAccessibilitySize }

    private var periods: some View {
        ForEach(StatisticsTimeRange.allCases, id: \.self) { value in
            Button { period = value } label: {
                Text(lang.statsRange(value)).font(.subheadline.weight(.semibold))
                    .padding(.horizontal, lang == .english ? Spacing.sm : 0)
                    .frame(minWidth: 44, maxWidth: largeEnglish ? .infinity : nil, minHeight: 36)
                    .background(period == value ? Color.btText.opacity(0.19) : .clear,
                                in: RoundedRectangle(cornerRadius: BTRadius.sm))
                    .frame(minHeight: 44).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityAddTraits(period == value ? .isSelected : [])
        }
    }

    private var filter: some View {
        ReportPair {
            Group {
                if largeEnglish {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 0) { periods }.fixedSize()
                        VStack(spacing: 4) { periods }
                    }
                } else {
                    HStack(spacing: 0) { periods }
                }
            }.padding(.horizontal, 4).background(Color.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.md))
        } trailing: {
            Group {
                if largeEnglish {
                    ViewThatFits(in: .horizontal) {
                        Text(span).fixedSize()
                        Text(span.replacingOccurrences(of: " – ", with: " –\n"))
                    }.accessibilityLabel(span)
                } else {
                    Text(span)
                }
            }.font(.subheadline.weight(.medium)).foregroundStyle(Color.btTextSecondary)
                .accessibilityIdentifier(ready ? "statistics.ready" : "statistics.range")
        }
    }
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    filter
                    if report.trainingDays > 0 { duration }
                    if disclosureIDs.isEmpty {
                        if report.hasTrainingSessions {
                            Text(tr("这段时间没有训练记录","這段時間沒有訓練記錄","No training in this period."))
                                .foregroundStyle(Color.btTextSecondary).padding(.vertical, Spacing.xl)
                        } else {
                            BTEmptyState(icon: "chart.bar", title: lang.text(.statsNoData),
                                         subtitle: lang.text(.statsNoDataHint), actionTitle: lang.text(.startTraining)) {
                                router.switchTab(.training)
                            }
                        }
                    } else {
                        highlights(proxy)
                        if !report.categoryScores.isEmpty {
                            StatisticsCategoryRatesCard(items: report.categoryScores.map {
                                .init(id: $0.category, nameZh: DrillCategory(rawValue: $0.category)?.nameZh ?? $0.category,
                                      rate: $0.rate, totalSets: $0.sets, made: $0.made, target: $0.target, units: $0.units)
                            }, dateRangeLabel: span, hasScores: report.hasDrillScores, insights: info, opened: $opened)
                        } else if report.daysByKind.drill > 0 {
                            Text(lang.text(.statsNoScores)).font(.subheadline).foregroundStyle(Color.btTextSecondary)
                        }
                        if !info.quizzes.isEmpty { quizCard }
                        if !info.simulations.isEmpty || report.daysByKind.tool > 0 { practiceCard }
                    }
                    Button { showHistory = true } label: {
                        HStack {
                            Text(tr("全部认知练习记录","全部認知練習記錄","All cognitive results"))
                            Spacer()
                            Image(systemName: "chevron.right")
                        }.font(.subheadline.weight(.medium)).frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain).foregroundStyle(Color.btPrimary)
                        .accessibilityIdentifier("statistics.allCognitive")
                    if info.unreadable > 0 {
                        Text(tr("有记录无法读取，未计入统计。","有記錄無法讀取，未計入統計。","Unreadable records are excluded."))
                            .font(.footnote).foregroundStyle(Color.btTextSecondary)
                    }
                }
                .frame(maxWidth: 680).padding(.horizontal, Spacing.lg).padding(.bottom, Spacing.xxxxl)
                .frame(maxWidth: .infinity)
            }
            .foregroundStyle(Color.btText)
        }
        .sheet(isPresented: $showHistory) {
            NavigationStack {
                ScrollView {
                    AngleHistorySection(ownerKey: ownerKey, isActive: isActive)
                        .frame(maxWidth: 680).padding(Spacing.lg)
                }
                .navigationTitle(lang.text(.statsCognitive))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(tr("完成","完成","Done")) { showHistory = false }
                            .accessibilityIdentifier("statistics.closeCognitive")
                    }
                }
            }
        }
    }

    private func link(_ proxy: ScrollViewProxy, _ id: String, _ label: String, _ title: String,
                      _ result: String, _ color: Color) -> some View {
        Button {
            if id == "quiz.scene3D" { chosenGroups["scene3D"] = nil }
            opened.insert(id)
            Task { @MainActor in
                await Task.yield()
                proxy.scrollTo(id, anchor: .top)
            }
        } label: {
            if largeEnglish {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    HStack(spacing: Spacing.sm) {
                        Text(label).font(.footnote.weight(.medium)).foregroundStyle(color)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(Color.btTextSecondary)
                    }
                    Text(title).font(.subheadline.weight(.medium))
                    Text(result).font(.footnote).monospacedDigit().foregroundStyle(Color.btTextSecondary)
                }.frame(minHeight: 44).contentShape(Rectangle())
            } else {
                HStack(spacing: Spacing.sm) {
                    ReportPair {
                        HStack {
                            Text(label).font(.footnote.weight(.medium)).foregroundStyle(color)
                            Text(title).font(.subheadline.weight(.medium))
                        }
                    } trailing: { Text(result).font(.footnote).monospacedDigit().foregroundStyle(Color.btTextSecondary) }
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(Color.btTextSecondary)
                }.frame(minHeight: 44).contentShape(Rectangle())
            }
        }.buttonStyle(.plain).accessibilityIdentifier("statistics.focus." + id)
    }

    @ViewBuilder private func highlights(_ proxy: ScrollViewProxy) -> some View {
        let ids = disclosureIDs
        let full = ids.isSubset(of: opened)
        let angle = info.quizzes["scene3D"]?.first(where: \.independent)
        let worst = angle?.ranges.filter { $0.meanError != nil }.max { ($0.meanError ?? 0) < ($1.meanError ?? 0) }
        let focusTitle = switch period {
        case .week: tr("近一周重点","近一週重點","Weekly highlights")
        case .month: tr("近一个月重点","近一個月重點","Monthly highlights")
        case .year: tr("近一年重点","近一年重點","Yearly highlights")
        }
        let hasFocus = info.gain != nil || info.loss != nil || worst != nil
        VStack(alignment: .leading, spacing: 0) {
            ReportPair {
                Text(hasFocus ? focusTitle : tr("训练明细","訓練明細","Details")).font(.headline)
            } trailing: {
                Button {
                    opened = full ? [] : ids
                } label: {
                    Text(full ? tr("全部收起","全部收起","Collapse all") : tr("全部展开","全部展開","Expand all"))
                        .font(.subheadline.weight(.medium)).frame(minHeight: 44).contentShape(Rectangle())
                }.foregroundStyle(Color.btPrimary).accessibilityIdentifier("statistics.expandAll")
            }
            ForEach([info.gain, info.loss].compactMap { $0 }, id: \.key) { move in
                let up = (move.change ?? 0) > 0
                Divider()
                link(proxy, "category." + move.key.category, up ? tr("提升","提升","Up") : tr("回落","回落","Down"),
                     lang.statsName(move), "\(move.previous.percent ?? 0)% → \(move.current.percent ?? 0)%",
                     up ? .btPrimary : .btWarning)
            }
            if let worst, let mean = worst.meanError {
                Divider()
                link(proxy, "quiz.scene3D", tr("误差最大","誤差最大","Highest error"), lang.angleBand(worst.label),
                     String(format: "%.1f° · ", mean) + lang.statsQuestions(worst.sampleCount), .btPrimary)
            }
            if hasFocus {
                Text(tr("动作对比要求两期目标数均达 20。角度取 3D 独立首答。","動作對比要求兩期目標數均達 20。角度取 3D 獨立首答。",
                        "Drill changes require 20 targets per period. Angles use independent 3D first answers."))
                    .font(.caption).foregroundStyle(Color.btTextSecondary).padding(.top, 4)
            }
        }.reportCard()
    }

    @ViewBuilder private var duration: some View {
        let index = selected.flatMap { info.buckets.indices.contains($0) && report.durationBars.indices.contains($0) ? $0 : nil }
        let b = index.map { info.buckets[$0] }
        let table = b?.table.minutes ?? report.minutesByKind.drill
        let cognitive = b?.cognitive.minutes ?? report.minutesByKind.cognitive
        let total = table + cognitive
        let summary = lang.statsDays(b?.dayCount ?? report.trainingDays) + " · " + lang.statsSets(b?.sets ?? report.totalSets)
        VStack(alignment: .leading, spacing: Spacing.sm) {
            ReportPair {
                Text(index.map { barTitle($0) } ?? lang.text(.summaryDuration)).font(.headline)
            } trailing: {
                if b != nil {
                    Button { selected = nil } label: {
                        Text(tr("返回概览","返回概覽","Overview")).font(.subheadline)
                            .frame(minHeight: 44).contentShape(Rectangle())
                    }.foregroundStyle(Color.btPrimary).accessibilityIdentifier("statistics.reset")
                } else { Text(summary).font(.subheadline).foregroundStyle(Color.btTextSecondary) }
            }
            ViewThatFits(in: .horizontal) {
                durationText(total).fixedSize()
                Text(lang.statsMinutes(total)).font(.title2.bold()).fixedSize(horizontal: false, vertical: true)
            }.monospacedDigit().accessibilityElement(children: .combine)
                .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                .onTapGesture { selected = nil }
            if b != nil {
                Text(summary).font(.subheadline).foregroundStyle(Color.btTextSecondary)
            } else if report.previousDurationMinutes > 0 {
                let delta = total - report.previousDurationMinutes
                let prefix = switch period {
                case .week: tr("比前一周","比前一週","vs. prior week ")
                case .month: tr("比前一个月","比前一個月","vs. prior month ")
                case .year: tr("比前一年","比前一年","vs. prior year ")
                }
                let change = (delta > 0 ? tr("多 ","多 ","+") : tr("少 ","少 ","−")) + lang.statsMinutes(abs(delta))
                Text(delta == 0 ? lang.text(.statsUnchanged) : prefix + change + String(format: " (%+.1f%%)", Double(delta) * 100 / Double(report.previousDurationMinutes)))
                    .font(.subheadline.weight(.medium)).foregroundStyle(delta < 0 ? Color.btWarning : Color.btPrimary)
            }
            if report.durationBars.count > 1 && report.durationBars.count == info.buckets.count { chart }
            Divider()
            ReportPair {
                kindVolume(.statsTable, b?.table.days.count ?? report.daysByKind.drill, table, .btPrimary)
            } trailing: {
                kindVolume(.statsCognitive, b?.cognitive.days.count ?? report.daysByKind.cognitive, cognitive, cognitiveColor)
            }.contentShape(Rectangle()).onTapGesture { selected = nil }
            ReportLine(tr("认知首答 ","認知首答 ","First answers ") + lang.statsQuestions(b?.questions ?? info.questions),
                       tr("含补记 ","含補記 ","Manual ") + lang.statsMinutes(b?.manual ?? info.manual.minutes))
            Divider()
            ReportDisclosure(id: "frequency", opened: $opened) {
                ReportLine(tr("训练频率与补记","訓練頻率與補記","Frequency & manual entries"),
                           tr("训练日均 ","訓練日均 ","Per active day ") + lang.statsMinutes(Int((Double(report.totalDurationMinutes) / Double(max(1, report.trainingDays))).rounded())))
            } detail: { frequency }
        }.reportCard()
    }

    private func durationText(_ total: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            if total >= 60 {
                Text((total / 60).formatted()).font(.largeTitle.bold())
                Text(tr("小时","小時","h")).font(.headline)
            }
            if total % 60 > 0 || total == 0 {
                Text(String(total % 60)).font(.largeTitle.bold())
                Text(tr("分钟","分鐘","min")).font(.headline)
            }
        }
    }

    private func kindVolume(_ key: CueLanguage.Key, _ days: Int, _ minutes: Int, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 9, height: 9)
                if largeEnglish {
                    let count = lang.statsDays(days).replacingOccurrences(of: " ", with: "\u{00a0}")
                    Text(lang.text(key) + " ·\u{00a0}" + count)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(lang.text(key))
                    Text("· " + lang.statsDays(days))
                }
            }.font(.footnote).foregroundStyle(Color.btTextSecondary)
            Text(lang.statsMinutes(minutes)).font(.subheadline.bold()).monospacedDigit()
        }
    }

    private var frequency: some View {
        VStack(spacing: Spacing.sm) {
            ReportLine(lang.text(.statsDateRange), span)
            let first = Calendar.current.startOfDay(for: report.start)
            let last = Calendar.current.startOfDay(for: report.now)
            let days = (Calendar.current.dateComponents([.day], from: first, to: last).day ?? 0) + 1
            ReportLine(lang.text(.statsTrainingDays), "\(report.trainingDays) / " + lang.statsDays(days))
            ReportLine(tr("最长连续训练","最長連續訓練","Longest streak"), lang.statsDays(info.longest))
            if let peak = info.peakDay {
                ReportLine(tr("单日最长","單日最長","Longest day") + " · " + lang.statsDate(peak,"M/d"), lang.statsMinutes(info.peakMinutes))
            }
            ReportLine(tr("上期时长","上期時長","Previous time"), lang.statsMinutes(report.previousDurationMinutes))
            ReportLine(tr("球台实记","球檯實記","Table · timed"), lang.statsMinutes(report.minutesByKind.drill - info.manual.minutes))
            ReportLine(tr("球台补记","球檯補記","Table · manual"), lang.statsDays(info.manual.days.count) + " · " + lang.statsMinutes(info.manual.minutes))
            ReportLine(lang.text(.statsCognitive), lang.statsMinutes(report.minutesByKind.cognitive))
            HStack {
                Text(lang.text(.statsMeanTraining)); Spacer()
                Text(String(format: "%.1f", Double(report.totalDurationMinutes) / Double(max(1, report.durationBars.count))))
                Text(lang.text(period == .week ? .statsDailyMinutes : period == .month ? .statsWeeklyMinutes : .statsMonthlyMinutes))
            }.font(.footnote)
            Text(lang.text(.statsIncluded)).font(.caption).foregroundStyle(Color.btTextSecondary)
        }.insetReport()
    }

    private func barTitle(_ i: Int) -> String {
        let bar = report.durationBars[i]
        let day = Calendar.current.date(byAdding: .day, value: -1, to: bar.end) ?? bar.start
        let from = lang.statsDate(bar.start, period == .year ? "yyyy.M.d" : "M/d")
        return period == .week ? from : from + " – " + lang.statsDate(day,"M/d")
    }
    private func tick(_ i: Int) -> String {
        let start = report.durationBars[i].start
        switch period {
        case .week: return lang.statsDate(start, "EEE")
        case .month: return lang.statsDate(start, "M/d")
        case .year:
            if i == 0 || i == report.durationBars.count - 1 { return lang.statsDate(start,"yy/MM") }
            return i % 3 == 0 ? lang.statsDate(start, "MMM") : ""
        }
    }
    private func barValue(_ value: Int) -> String {
        if period == .week { return "\(value)" }
        return value < 60 ? lang.statsMinutes(value)
            : String(format: "%.1f", Double(value) / 60) + tr(" 小时"," 小時"," h")
    }

    private var chart: some View {
        let bars = report.durationBars
        let peak = max(1, bars.map(\.minutes).max() ?? 0)
        let maxIndex = bars.firstIndex { $0.minutes == peak }
        let plot = GeometryReader { geo in
            let width = geo.size.width / CGFloat(max(1,bars.count))
            ZStack(alignment: .topLeading) {
                ForEach(bars.indices, id: \.self) { i in
                    let value = bars[i].minutes
                    let c = info.buckets[i].cognitive.minutes
                    let height = CGFloat(value) * 81 / CGFloat(peak)
                    let x = (CGFloat(i) + 0.5) * width
                    VStack(spacing: 0) {
                        Rectangle().fill(cognitiveColor).frame(height: CGFloat(c) * 81 / CGFloat(peak))
                        Rectangle().fill(Color.btPrimary).frame(height: CGFloat(max(0, value - c)) * 81 / CGFloat(peak))
                    }
                    .frame(width: min(26,width * 0.62), height: value > 0 ? max(2,height) : 0, alignment: .bottom)
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4))
                    .opacity(selected == nil || selected == i ? 1 : 0.32)
                    .position(x: x, y: 104 - height / 2)
                    if selected == i {
                        Image(systemName: "arrowtriangle.down.fill").font(.caption2)
                            .foregroundStyle(Color.btPrimary).position(x: x, y: 92 - height)
                            .accessibilityHidden(true)
                    } else if !largeEnglish && selected == nil && (period == .week || maxIndex == i) && value > 0 {
                        Text(barValue(value)).font(.caption2.bold()).monospacedDigit().lineLimit(1)
                            .frame(width: period == .week ? width : 78)
                            .position(x: period == .week ? x : max(39, min(geo.size.width - 39,x)), y: 92 - height)
                    }
                    let axis = largeEnglish ? "" : tick(i)
                    if !axis.isEmpty {
                        Text(axis).font(.caption2).lineLimit(1)
                            .foregroundStyle(selected == i ? Color.btPrimary : Color.btTextSecondary)
                            .position(x: max(20,min(geo.size.width - 20,x)), y: 121)
                    }
                }
                Divider().offset(y: 104)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            .contentShape(Rectangle())
            .onTapGesture { point in
                let i = min(bars.count-1, max(0, Int(point.x / max(1,width))))
                selected = selected == i ? nil : i
            }
            .simultaneousGesture(DragGesture(minimumDistance: 12).onChanged { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                selected = min(bars.count-1, max(0, Int(value.location.x / max(1,width))))
            })
        }
        .frame(height: 136)
        return Group {
            if largeEnglish {
                VStack(spacing: 0) {
                    EnglishChartLabels {
                        ForEach(bars.indices, id: \.self) { i in
                            let value = bars[i].minutes
                            Text((period == .week || maxIndex == i) && value > 0 ? barValue(value) : "")
                                .font(.caption2.bold()).monospacedDigit()
                        }
                    }
                    .opacity(selected == nil ? 1 : 0)
                    // The 136 pt plot reserves 23 pt above the bars and 32 pt below its divider.
                    .padding(.bottom, -16)
                    plot
                    EnglishChartLabels {
                        ForEach(bars.indices, id: \.self) { i in
                            Text(tick(i)).font(.caption2)
                                .foregroundStyle(selected == i ? Color.btPrimary : Color.btTextSecondary)
                        }
                    }.padding(.top, -24)
                }
            } else {
                plot
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("statistics.chart")
        .accessibilityLabel(lang.text(.summaryDuration))
        .accessibilityValue(selected.flatMap { bars.indices.contains($0) ? barTitle($0) + " " + lang.statsMinutes(bars[$0].minutes) : nil } ?? span)
        .accessibilityAdjustableAction { direction in
            if direction == .increment { selected = min((selected ?? -1) + 1, bars.count-1) }
            else { selected = max(0, (selected ?? bars.count) - 1) }
        }
    }
}

/// Preserve the bar centers and move colliding labels to the next available row.
private struct EnglishChartLabels: Layout {
    private func frames(_ width: CGFloat, _ views: Subviews) -> [CGRect] {
        let sizes = views.map { $0.sizeThatFits(.unspecified) }
        let step = width / CGFloat(max(1, sizes.count))
        let line = (sizes.map(\.height).max() ?? 0) + 2
        var ends: [CGFloat] = []
        return sizes.enumerated().map { index, size in
            guard size.width > 0 else { return .zero }
            let center = step * (CGFloat(index) + 0.5)
            let x = max(0, min(center - size.width / 2, width - size.width))
            let row = ends.firstIndex { $0 + 4 <= x } ?? ends.count
            if row == ends.count { ends.append(0) }
            ends[row] = x + size.width
            return CGRect(origin: CGPoint(x: x, y: CGFloat(row) * line), size: size)
        }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let proposed = proposal.replacingUnspecifiedDimensions().width
        let width = proposed.isFinite ? proposed : subviews.reduce(0) { $0 + $1.sizeThatFits(.unspecified).width + 4 }
        return CGSize(width: width, height: frames(width, subviews).map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, rect) in zip(subviews, frames(bounds.width, subviews)) {
            view.place(at: CGPoint(x: bounds.minX + rect.minX, y: bounds.minY + rect.minY),
                       anchor: .topLeading, proposal: .unspecified)
        }
    }
}
