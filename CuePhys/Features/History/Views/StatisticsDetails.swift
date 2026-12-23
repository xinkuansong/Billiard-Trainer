import SwiftUI
import Charts

// At accessibility sizes only the short secondary row shares its width with the chevron.
private struct LargeEnglishDisclosure<Label: View, Detail: View>: View {
    let id: String
    @Binding var opened: Set<String>
    @ViewBuilder let label: (Image) -> Label
    @ViewBuilder let detail: () -> Detail

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                if opened.contains(id) { opened.remove(id) } else { opened.insert(id) }
            } label: {
                label(Image(systemName: opened.contains(id) ? "chevron.up" : "chevron.down"))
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

struct StatisticsCategoryRatesCard: View {
    @Environment(\.cueLanguage) private var language
    @Environment(\.dynamicTypeSize) private var textSize
    private var largeEnglish: Bool { language == .english && textSize.isAccessibilitySize }
    let items: [CategorySuccessRate]
    let dateRangeLabel: String
    let hasScores: Bool
    let insights: StatisticsInsights
    @Binding var opened: Set<String>

    init(items: [CategorySuccessRate], dateRangeLabel: String, hasScores: Bool,
         insights: StatisticsInsights = .init(), opened: Binding<Set<String>> = .constant([])) {
        self.items = items; self.dateRangeLabel = dateRangeLabel; self.hasScores = hasScores
        self.insights = insights; _opened = opened
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ReportPair {
                Text(language.text(.statsRateTitle)).font(.headline)
            } trailing: {
                Text(language.reportText("较上期（百分点）","較上期（百分點）","Change in points"))
                    .font(.footnote).foregroundStyle(Color.btTextSecondary)
            }.padding(.bottom, Spacing.sm)
            if !hasScores { Text(language.text(.statsNoScores)).font(.subheadline) }
            ForEach(items) { item in
                if item.id != items.first?.id { Divider() }
                let group = insights.categories[item.id] ?? .init()
                if largeEnglish {
                    accessibleCategory(item, group)
                } else {
                    ReportDisclosure(id: "category." + item.id, opened: $opened) {
                        score(item, group)
                    } detail: {
                        breakdown(group)
                    }
                }
            }
        }.reportCard().accessibilityHint(dateRangeLabel)
    }

    // The category title needs the full card width. Keep the disclosure arrow on the sets row.
    private func accessibleCategory(_ item: CategorySuccessRate, _ group: StatisticsInsights.Category) -> some View {
        let id = "category." + item.id
        let category = DrillCategory(rawValue: item.id)
        let title = category.map { language.historyCategory($0) } ?? item.nameZh
        let percent = TrainingSuccessRate.percent(made: item.made, target: item.target) ?? 0
        let prior = group.previous.percent
        return LargeEnglishDisclosure(id: id, opened: $opened) { chevron in
            VStack(alignment: .leading, spacing: 3) {
                ReportPair {
                    Text(title == "Fundamentals" ? "Funda\u{00ad}mentals" : title)
                        .font(.subheadline.weight(.semibold)).accessibilityLabel(title)
                } trailing: {
                    HStack(spacing: 6) {
                        if let category { BTDrillCategoryIcon(category: category, size: 20, filled: true) }
                        Text(language.statsSets(item.totalSets)).font(.footnote).foregroundStyle(Color.btTextSecondary)
                        Spacer(minLength: 0)
                        chevron
                            .font(.caption.weight(.semibold)).foregroundStyle(Color.btTextSecondary)
                    }
                }
                readableScore(language.statsScore(item)).font(.footnote).foregroundStyle(Color.btTextSecondary)
                GeometryReader { box in
                    Capsule().fill(Color.btPrimary.opacity(0.17)).overlay(alignment: .leading) {
                        Capsule().fill(Color.btPrimary).frame(width: box.size.width * min(1, max(0, item.rate)))
                    }
                }.frame(height: 6).accessibilityHidden(true)
                ReportPair {
                    Text("\(percent)%").font(.title3.weight(.semibold)).fixedSize()
                } trailing: {
                    Group {
                        if let prior {
                            let delta = percent - prior
                            Text(delta == 0 ? language.text(.statsUnchanged) : (delta > 0 ? "↑ " : "↓ ") + String(abs(delta)))
                                .foregroundStyle(changeColor(percent, prior))
                        } else {
                            Text(language.text(.statsNew)).foregroundStyle(Color.btTextSecondary)
                        }
                    }.font(.footnote.weight(.medium))
                }.monospacedDigit()
            }
        } detail: {
            breakdown(group)
        }
    }

    private func readableScore(_ value: String) -> some View {
        Text(value.replacingOccurrences(of: "/", with: "/\u{200b}"))
            .fixedSize(horizontal: false, vertical: true).accessibilityLabel(value)
    }

    private func breakdown(_ group: StatisticsInsights.Category) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            if let previous = group.previous.percent {
                let old = group.previous
                ReportLine(language.reportText("上期","上期","Previous") + " · " + language.statsSets(old.sets),
                           "\(old.made.formatted()) / \(old.target.formatted())   \(previous)%")
            }
            if group.parts.count > 1 {
                ForEach(group.parts.keys.sorted(), id: \.self) { unit in
                    if let part = group.parts[unit], let percent = part.percent {
                        let units = unit.split(separator: "/").map(String.init)
                        let score = CueScoreText(language: language, includesNonBallScores: true)
                        let count = score.recordedScore(made: part.made, target: part.target, units: units)
                        if largeEnglish {
                            ReportPair {
                                Text(language.statsSets(part.sets)).foregroundStyle(Color.btTextSecondary)
                            } trailing: {
                                readableScore(count + "   \(percent)%").monospacedDigit()
                            }.font(.footnote).accessibilityElement(children: .combine)
                        } else {
                            ReportLine(language.statsSets(part.sets), count + "   \(percent)%")
                        }
                    }
                }
            }
            Divider()
            ReportLine(language.reportText("按动作查看","按動作查看","Drills"),
                       language.reportText("上期 → 本期","上期 → 本期","Previous → Current"))
            ForEach(group.moves, id: \.key) { move in
                let current = move.current
                let previous = move.previous.percent
                let score = CueScoreText(language: language, includesNonBallScores: true)
                let units = move.key.units.split(separator: "/").map(String.init)
                let value = score.recordedScore(made: current.made, target: current.target, units: units)
                VStack(alignment: .leading, spacing: 3) {
                    ReportPair {
                        Text(language.statsName(move)).font(.subheadline.weight(.medium))
                    } trailing: {
                        if largeEnglish {
                            ReportPair {
                                if let previous { Text("\(previous)% →").foregroundStyle(Color.btTextSecondary).fixedSize() }
                            } trailing: {
                                if let percent = current.percent {
                                    Text("\(percent)%").bold().foregroundStyle(changeColor(percent, previous)).fixedSize()
                                }
                            }.monospacedDigit()
                        } else {
                            HStack(spacing: 4) {
                                if let previous { Text("\(previous)% →").foregroundStyle(Color.btTextSecondary) }
                                if let percent = current.percent {
                                    Text("\(percent)%").bold().foregroundStyle(changeColor(percent, previous))
                                }
                            }.monospacedDigit()
                        }
                    }
                    if largeEnglish {
                        readableScore([language.statsDays(move.days), language.statsSets(current.sets), value].joined(separator: " · "))
                            .font(.footnote).foregroundStyle(Color.btTextSecondary)
                    } else {
                        Text([language.statsDays(move.days), language.statsSets(current.sets), value].joined(separator: " · "))
                            .font(.footnote).foregroundStyle(Color.btTextSecondary)
                    }
                }.accessibilityElement(children: .combine)
            }
        }.insetReport()
    }

    private func changeColor(_ n: Int, _ base: Int?) -> Color {
        guard let base, base != n else { return .btText }
        return n > base ? .btPrimary : .btWarning
    }

    private func score(_ item: CategorySuccessRate, _ group: StatisticsInsights.Category) -> some View {
        let percent = TrainingSuccessRate.percent(made: item.made, target: item.target) ?? 0
        let prior = group.previous.percent
        return VStack(alignment: .leading, spacing: 3) {
            ReportPair {
                HStack(spacing: 6) {
                    if let category = DrillCategory(rawValue: item.id) {
                        BTDrillCategoryIcon(category: category, size: 20, filled: true)
                        Text(language == .simplified ? category.nameZh : language.historyCategory(category))
                            .font(.subheadline.weight(.semibold))
                    } else { Text(item.nameZh) }
                    Text(language.statsSets(item.totalSets)).font(.footnote).foregroundStyle(Color.btTextSecondary)
                }
            } trailing: {
                Text(language.statsScore(item)).font(.footnote).foregroundStyle(Color.btTextSecondary)
            }
            HStack(spacing: Spacing.md) {
                GeometryReader { box in
                    Capsule().fill(Color.btPrimary.opacity(0.17)).overlay(alignment: .leading) {
                        Capsule().fill(Color.btPrimary).frame(width: box.size.width * min(1, max(0, item.rate)))
                    }
                }.frame(height: 6).accessibilityHidden(true)
                Text("\(percent)%").font(.title3.weight(.semibold))
                Group {
                    if let prior {
                        let delta = percent - prior
                        Text(delta == 0 ? language.text(.statsUnchanged) : (delta > 0 ? "↑ " : "↓ ") + String(abs(delta)))
                            .foregroundStyle(changeColor(percent, prior))
                    } else {
                        Text(language.text(.statsNew)).foregroundStyle(Color.btTextSecondary)
                    }
                }.font(.footnote.weight(.medium)).frame(minWidth: 36, alignment: .trailing)
            }.monospacedDigit()
        }
    }
}

extension StatisticsDashboard {
    private var quizTypes: [String] {
        let order = ["scene3D","scene2D","geometric","table2D","aimPoint3D","aimPoint2D","aimPoint"]
        return info.quizzes.keys.sorted {
            (order.firstIndex(of: $0) ?? order.count, $0) < (order.firstIndex(of: $1) ?? order.count, $1)
        }
    }

    var quizCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            ReportPair {
                Text(lang.text(.statsCognitive)).font(.headline)
            } trailing: {
                Text(tr("首答 ","首答 ","First answers · ") + lang.statsQuestions(info.questions))
                    .font(.footnote).foregroundStyle(Color.btTextSecondary)
            }.padding(.bottom, Spacing.sm)
            ForEach(quizTypes, id: \.self) { type in
                if type != quizTypes.first { Divider() }
                if let groups = info.quizzes[type], let first = groups.first {
                    QuizReportRow(type: type, groups: groups, first: first, opened: $opened, chosenGroups: $chosenGroups)
                }
            }
        }.reportCard().accessibilityElement(children: .contain)
            .accessibilityIdentifier("statistics.cognitive.ready")
    }

    private var projects: [(kind: TrainingReadKind, project: TrainingProject)] {
        let items: [(TrainingReadKind, TrainingProject)] = [
            (.simulatedAccuracy,.accuracy), (.separationPractice,.separation), (.twoBallPractice,.twoBall),
            (.threeBallPractice,.threeBall), (.kBallPractice,.kBall), (.bankPractice,.bank), (.kickPractice,.kick),
            (.defensePractice,.defense), (.jumpPractice,.jump), (.massePractice,.masse)
        ]
        return items.filter { info.simulations[$0.0.rawValue] != nil }
    }

    var practiceCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !info.simulations.isEmpty {
                ReportPair {
                    Text(tr("模拟练习","模擬練習","Simulations")).font(.headline)
                } trailing: {
                    Text(lang.statsDays(info.simulated.days.count) + " · " + lang.statsMinutes(info.simulated.minutes))
                        .font(.footnote).foregroundStyle(Color.btTextSecondary)
                }
                Text(tr("单独统计，不计入训练时长和球台成绩。","單獨統計，不計入訓練時長和球台成績。",
                        "Excluded from training time and table scores."))
                    .font(.caption).foregroundStyle(Color.btTextSecondary).padding(.vertical, Spacing.sm)
                ForEach(projects, id: \.kind) { pair in
                    if let data = info.simulations[pair.kind.rawValue] {
                        Divider()
                        SimulationReportRow(id: pair.kind.rawValue, title: pair.project.displayTitle(language: lang),
                                            data: data, opened: $opened)
                    }
                }
            }
            if !info.tools.days.isEmpty {
                if !info.simulations.isEmpty { Divider() }
                ReportDisclosure(id: "tools", opened: $opened) {
                    ReportPair {
                        Text(lang.text(.historyToolUse)).font(.headline)
                    } trailing: {
                        Text(lang.statsDays(info.tools.days.count) + " · " + lang.statsMinutes(info.tools.minutes))
                            .font(.subheadline.weight(.medium))
                    }
                } detail: {
                    VStack(spacing: Spacing.sm) {
                        ReportLine(tr("使用日均","使用日均","Per active day"),
                                   lang.statsMinutes(Int((Double(info.tools.minutes) / Double(max(1,info.tools.days.count))).rounded())))
                        ReportLine(tr("单日最长","單日最長","Longest day"), lang.statsMinutes(info.peakToolMinutes))
                        ReportLine(tr("上期使用","上期使用","Previous"),
                                   lang.statsDays(info.priorTools.days.count) + " · " + lang.statsMinutes(info.priorTools.minutes))
                        Text(lang.text(.statsIncluded)).font(.caption).foregroundStyle(Color.btTextSecondary)
                    }.insetReport()
                }
            }
        }.reportCard()
    }
}

private struct QuizReportRow: View {
    typealias Quiz = StatisticsInsights.Quiz
    let type: String, groups: [Quiz], first: Quiz
    @Binding var opened: Set<String>
    @Environment(\.cueLanguage) private var lang
    @Environment(\.dynamicTypeSize) private var textSize
    @Binding var chosenGroups: [String:String]
    @State private var pocket = PocketType.corner
    private var tr: (String,String,String) -> String { lang.reportText }
    private var current: Quiz { groups.first { $0.id == chosenGroups[type] } ?? first }
    private var title: String {
        let (key, suffix) = lang.angleQuiz(type)
        return lang.text(key) + suffix
    }
    private func error(_ x: Double?) -> String {
        x.map { String(format: "%.1f", $0) + current.unit } ?? "—"
    }
    private func mode(_ item: Quiz) -> String {
        if item.independent { return lang.text(.historyIndependent) }
        if item.cohort.hasSuffix(" · 辅助") { return lang.text(.historyAssisted) }
        return lang.text(.historyAidUnknown)
    }
    var body: some View {
        if lang == .english && textSize.isAccessibilitySize {
            LargeEnglishDisclosure(id: "quiz." + type, opened: $opened) { chevron in
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.subheadline.weight(.semibold))
                    Text(lang.statsQuestions(groups.reduce(0) { $0 + $1.total }) + " · " + mode(current))
                        .font(.footnote).foregroundStyle(Color.btTextSecondary)
                    let mean = tr("平均误差","平均誤差","Mean error")
                    let measurement = error(current.average)
                    ReportPair {
                        Text(mean).font(.headline)
                    } trailing: {
                        HStack(spacing: Spacing.sm) {
                            Text(measurement).font(.headline).monospacedDigit()
                            Spacer(minLength: 0)
                            chevron.font(.caption.weight(.semibold)).foregroundStyle(Color.btTextSecondary)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(mean + " " + measurement)
                }
            } detail: {
                details
            }
        } else {
            ReportDisclosure(id: "quiz." + type, opened: $opened) {
                ReportPair {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title).font(.subheadline.weight(.semibold))
                        Text(lang.statsQuestions(groups.reduce(0) { $0 + $1.total }) + " · " + mode(current) + tr("均差","均差",""))
                            .font(.footnote).foregroundStyle(Color.btTextSecondary)
                    }
                } trailing: {
                    Text((lang == .english ? "Mean error " : "") + error(current.average))
                        .font(.headline).monospacedDigit()
                        .accessibilityLabel(tr("平均误差","平均誤差","Mean error") + " " + error(current.average))
                }
            } detail: {
                details
            }
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Divider()
            selection
            metrics
            Divider()
            ReportPair {
                Text(tr("角度分布","角度分佈","Angle distribution")).font(.subheadline.bold())
            } trailing: {
                Text(tr("题数 / 平均误差","題數 / 平均誤差","Count / mean error"))
                    .font(.caption).foregroundStyle(Color.btTextSecondary)
            }
            ForEach(current.ranges, id: \.label) { band in
                ReportLine(lang.angleBand(band.label), lang.statsQuestions(band.sampleCount) + "   " + error(band.meanError))
            }
            Divider()
            trend
        }
    }

    @ViewBuilder private var selection: some View {
        if groups.count == 2 && Set(groups.map(mode)).count == 2 {
            ReportPair {
                Text(tr("误差分析","誤差分析","Error analysis")).font(.subheadline.bold())
            } trailing: {
                Picker(lang.text(.statsAngleGroup), selection: Binding(get: { current.id }, set: { chosenGroups[type] = $0 })) {
                    ForEach(groups, id: \.id) { item in Text(mode(item)).tag(item.id) }
                }.pickerStyle(.segmented).frame(idealWidth: 164, maxWidth: 240)
            }
        } else if groups.count > 1 {
            Menu {
                ForEach(groups, id: \.id) { item in
                    Button(lang.angleCohort(item.cohort)) { chosenGroups[type] = item.id }
                }
            } label: {
                Label(lang.angleCohort(current.cohort), systemImage: "chevron.up.chevron.down")
                    .font(.subheadline).foregroundStyle(Color.btPrimary)
            }.accessibilityIdentifier("statistics.cohort." + type)
        } else {
            Text(lang.angleCohort(current.cohort)).font(.footnote).foregroundStyle(Color.btTextSecondary)
        }
    }

    private var metrics: some View {
        let v = current
        let accuracy = v.measured > 0 ? "\(Int((100 * Double(v.correct) / Double(v.total)).rounded()))%" : "—"
        let items = [(tr("首答题数","首答題數","First answers"), v.total.formatted()),
                     (tr("平均误差","平均誤差","Mean error"), error(v.average)),
                     (tr("正确率","正確率","Correct"), accuracy)]
        return VStack(alignment: .leading, spacing: Spacing.sm) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Spacing.md) {
                    ForEach(items, id: \.0) { label, value in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(label).font(.caption).foregroundStyle(Color.btTextSecondary)
                            Text(value).font(.title3.bold()).monospacedDigit()
                        }.fixedSize().frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                VStack { ForEach(items, id: \.0) { label, value in ReportLine(label, value) } }
            }
            if let threshold = v.threshold {
                ReportLine(tr("正确标准","正確標準","Correct if"), tr("误差 ≤ ","誤差 ≤ ","Error ≤ ") + error(threshold))
            }
            ReportLine(tr("上期平均误差","上期平均誤差","Previous mean error"), error(v.previous))
            ReportLine(tr("最小误差","最小誤差","Best error"), error(v.best))
            if v.measured < v.total {
                ReportLine(tr("有效测量","有效測量","Measured"), "\(v.measured) / \(v.total)")
            }
        }
    }

    private var trend: some View {
        let points = pocket == .corner ? current.corner : current.side
        return VStack(alignment: .leading, spacing: Spacing.sm) {
            ReportPair {
                Text(tr("误差趋势","誤差趨勢","Error trend")).font(.subheadline.bold())
            } trailing: {
                Picker(tr("袋口","袋口","Pocket"), selection: $pocket) {
                    Text(tr("角袋","角袋","Corner")).tag(PocketType.corner)
                    Text(tr("中袋","中袋","Side")).tag(PocketType.side)
                }.pickerStyle(.segmented).frame(idealWidth: 158, maxWidth: 220)
            }
            if let start = points.first, let end = points.last {
                Text(tr("最近 50 题，每 5 题一组，越低越好。","最近 50 題，每 5 題一組，越低越好。",
                        "Latest 50 measurements, grouped by five. Lower is better."))
                    .font(.caption).foregroundStyle(Color.btTextSecondary)
                Chart(points.indices, id: \.self) { index in
                    LineMark(x: .value("Group", index + 1), y: .value("Error", points[index]))
                        .foregroundStyle(Color.btPrimary).symbol(.circle)
                }.chartXAxis(.hidden).chartYAxis(.hidden).frame(height: 88)
                ReportLine(tr("首组 ","首組 ","First ") + error(start), tr("末组 ","末組 ","Last ") + error(end))
            } else {
                Text(tr("暂无该袋口的数据","暫無該袋口的數據","No measurements for this pocket."))
                    .font(.footnote).foregroundStyle(Color.btTextSecondary)
            }
        }
    }
}

private struct SimulationReportRow: View {
    typealias Metric = StatisticsInsights.Simulation.Metric
    typealias Result = StatisticsInsights.Simulation.Result
    let id: String, title: String
    let data: StatisticsInsights.Simulation
    @Binding var opened: Set<String>
    @Environment(\.cueLanguage) private var lang
    private var tr: (String,String,String) -> String { lang.reportText }
    private var metrics: [Metric] { data.results.keys.sorted { $0.rawValue < $1.rawValue } }
    private func name(_ metric: Metric) -> String {
        switch metric {
        case .accuracy: tr("进球率","進球率","Pot rate")
        case .separation: tr("首杆均分","首桿均分","First-shot mean")
        case .trajectory: tr("轨迹首答均分","軌跡首答均分","Path mean")
        case .comfort: tr("自由走位均分","自由走位均分","Free position mean")
        case .difficulty: tr("旧版难度（越低越好）","舊版難度（越低越好）","Legacy difficulty · lower is better")
        case .threeBall: tr("首答均分","首答均分","First-answer mean")
        case .defense: tr("防守均分","防守均分","Defense mean")
        case .rate: tr("成功率","成功率","Success rate")
        case .spatial: tr("首答成功率","首答成功率","First-answer success")
        }
    }
    private func formatted(_ result: Result?, _ metric: Metric) -> String {
        guard let mean = result?.mean else { return "—" }
        if metric.isRate { return "\(Int((100 * mean).rounded()))%" }
        return String(format: metric == .difficulty ? "%.3f" : "%.1f", mean)
    }
    var body: some View {
        ReportDisclosure(id: "simulation." + id, opened: $opened) {
            ReportPair {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.subheadline.weight(.semibold))
                    let count = data.results.values.reduce(0) { $0 + $1.count }
                    Text(lang.statsMinutes(data.volume.minutes) + (count > 0 ? " · " + lang.statsQuestions(count) : ""))
                        .font(.footnote).foregroundStyle(Color.btTextSecondary)
                }
            } trailing: {
                if let first = metrics.first, metrics.count == 1 {
                    VStack(alignment: .trailing, spacing: 3) {
                        Text(formatted(data.results[first], first)).font(.headline)
                        Text(name(first)).font(.caption).foregroundStyle(Color.btTextSecondary)
                    }
                } else {
                    Text(lang.statsDays(data.volume.days.count)).font(.subheadline)
                }
            }
        } detail: {
            VStack(spacing: Spacing.sm) {
                ReportLine(tr("本期练习","本期練習","Current"), volume(data.volume))
                ForEach(metrics, id: \.self) { key in
                    if let value = data.results[key] {
                        Divider()
                        ReportLine(name(key), formatted(value,key))
                        if key.isRate {
                            ReportLine(tr("成功 / 有效题数","成功 / 有效題數","Successful / valid"), "\(Int(value.sum)) / \(value.valid)")
                        } else {
                            ReportLine(tr("已评分 / 总题数","已評分 / 總題數","Scored / total"), "\(value.valid) / \(value.count)")
                        }
                        if value.skipped > 0 { ReportLine(tr("跳过","跳過","Skipped"), String(value.skipped)) }
                        if let prior = data.prior[key] {
                            ReportLine(tr("上期","上期","Previous"), formatted(prior,key) + " · " + lang.statsQuestions(prior.valid))
                        }
                    }
                }
                if !data.previous.days.isEmpty { ReportLine(tr("上期时长","上期時長","Previous duration"), volume(data.previous)) }
                if data.missing > 0 {
                    Text(tr("部分记录没有可用的分数，仅计时长。","部分記錄沒有可用的分數，僅計時長。","Records without scores contribute time only."))
                        .font(.caption).foregroundStyle(Color.btTextSecondary)
                }
            }.insetReport()
        }
    }
    private func volume(_ v: StatisticsInsights.Volume) -> String {
        lang.statsDays(v.days.count) + " · " + lang.statsMinutes(v.minutes)
    }
}
