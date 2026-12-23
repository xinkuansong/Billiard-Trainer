import Foundation

/// In-memory, request-scoped results only. Never retain training sessions or payloads.
struct StatisticsInsights: Equatable, Sendable {
    struct Volume: Equatable, Sendable {
        var days = Set<Date>()
        var minutes = 0
        mutating func add(_ day: Date, _ value: Int) { days.insert(day); minutes += value }
    }

    struct Bucket: Equatable, Sendable {
        var table = Volume(), cognitive = Volume()
        var manual = 0, sets = 0, questions = 0
        var dayCount: Int { table.days.union(cognitive.days).count }
        mutating func add(_ row: TrainingStatisticsRecord, day: Date) {
            if row.kind == "drill" {
                table.add(day, row.durationMinutes)
                sets += row.drills.reduce(0) { $0 + $1.sets }
                if row.origin.sourceKind == "manualTraining" { manual += row.durationMinutes }
            } else if row.kind == "cognitive" { cognitive.add(day, row.durationMinutes) }
        }
    }

    struct Score: Equatable, Sendable {
        var made = 0, target = 0, sets = 0
        var percent: Int? { TrainingSuccessRate.percent(made: made, target: target) }
        mutating func add(_ d: TrainingStatisticsRecord.Drill) {
            made += d.made; target += d.target; sets += d.sets
        }
    }
    struct MoveKey: Hashable, Sendable {
        let category: String, drill: String, units: String
    }
    struct Move: Equatable, Sendable {
        let key: MoveKey
        var title: String
        var days = 0
        var current = Score(), previous = Score()
        var change: Int? {
            guard current.target >= 20, previous.target >= 20, !key.units.contains("/"),
                  let a = current.percent, let b = previous.percent else { return nil }
            return a - b
        }
    }
    struct Category: Equatable, Sendable {
        var previous = Score()
        var parts = [String: Score]()
        var moves = [Move]()
    }

    struct Quiz: Equatable, Sendable {
        let type: String, cohort: String, unit: String
        let total: Int, measured: Int, correct: Int
        let threshold: Double?
        var id: String { cohort + "|" + unit }
        let average: Double?, previous: Double?, best: Double?
        let ranges: [TrainingCognitiveReadSummary.RangeStat]
        let corner: [Double], side: [Double]
        let latest: Date
        var independent: Bool { cohort.hasSuffix(" · 独立") }
    }

    struct Simulation: Equatable, Sendable {
        enum Metric: String, Sendable {
            case accuracy, separation, trajectory, comfort, difficulty, threeBall, rate, defense, spatial
            var isRate: Bool { self == .accuracy || self == .rate || self == .spatial }
        }
        struct Result: Equatable, Sendable {
            var count = 0, valid = 0, skipped = 0
            var sum = 0.0
            var mean: Double? { valid > 0 ? sum / Double(valid) : nil }
            mutating func add(_ n: Int, _ scored: Int, _ value: Double?) {
                count += n
                if let value, scored > 0 { valid += scored; sum += value * Double(scored) }
            }
        }
        var volume = Volume(), previous = Volume()
        var results = [Metric: Result](), prior = [Metric: Result]()
        var missing = 0

        mutating func add(_ row: TrainingStatisticsRecord, day: Date, current: Bool) {
            if current { volume.add(day, row.durationMinutes) }
            else { previous.add(day, row.durationMinutes) }
            guard let snapshot = row.simulation,
                  let facts = snapshot.facts?.validated(against: snapshot.detail, kind: row.kind) else {
                if current { missing += 1 }
                return
            }
            let metric: Metric
            var result = Result()
            switch facts {
            case .accuracy(let n, let wins), .rate(let n, let wins), .spatial(let n, let wins):
                switch facts {
                case .accuracy: metric = .accuracy
                case .spatial: metric = .spatial
                default: metric = .rate
                }
                result.count = n; result.valid = n; result.sum = Double(wins)
            case .separation(let n, let valid, let mean):
                metric = .separation; result.add(n, valid, mean)
            case .trajectory(let n, let skipped, let mean):
                metric = .trajectory; result.add(n, snapshot.scoredCount ?? n, mean); result.skipped = skipped
            case .comfort(let n, let mean):
                metric = .comfort; result.add(n, n, mean)
            case .difficulty(let n, let valid, let mean):
                metric = .difficulty; result.add(n, valid, mean)
            case .threeBall(let n, let mean):
                metric = .threeBall; result.add(n, snapshot.scoredCount ?? n, mean)
            case .defense(let n, let mean):
                metric = .defense; result.add(n, snapshot.scoredCount ?? n, mean)
            }
            var total = (current ? results : prior)[metric] ?? Result()
            total.count += result.count; total.valid += result.valid
            total.sum += result.sum; total.skipped += result.skipped
            if current { results[metric] = total } else { prior[metric] = total }
        }
    }

    var buckets = [Bucket]()
    var manual = Volume(), tools = Volume(), priorTools = Volume(), simulated = Volume()
    var longest = 0, peakToolMinutes = 0, peakMinutes = 0
    var peakDay: Date?
    var categories = [String: Category]()
    var gain: Move?, loss: Move?
    var quizzes = [String: [Quiz]]()
    var simulations = [String: Simulation]()
    var unreadable = 0
    var questions: Int { buckets.reduce(0) { $0 + $1.questions } }
    var cacheCost: Int {
        let moves = categories.values.reduce(0) { $0 + $1.moves.count }
        let groups = quizzes.values.reduce(0) { $0 + $1.count }
        return moves * 768 + groups * 4096 + (simulations.count + buckets.count) * 4096 + 32768
    }
}

/// Collect the compact inputs per page. Never combine percentages from different
/// drills, quiz measurement units, assistance cohorts or simulation modes.
struct StatisticsInsightsBuilder: Sendable {
    typealias Report = StatisticsInsights
    var buckets = [Report.Bucket]()
    private var details = Report()
    mutating func markUnreadable() { details.unreadable += 1 }
    private var daily = [Date: Int](), toolDaily = [Date: Int]()
    private var moves = [Report.MoveKey: Report.Move]()
    private var moveDays = [Report.MoveKey: Set<Date>]()
    private var titleDates = [Report.MoveKey: Date]()

    mutating func add(_ row: TrainingStatisticsRecord, day: Date, current: Bool, mapping: [String:String]) {
        guard let kind = TrainingReadKind(rawValue: row.kind) else { return }
        if current && kind.countsTowardGoal { daily[day, default: 0] += row.durationMinutes }
        if kind == .tool {
            if current {
                details.tools.add(day, row.durationMinutes)
                toolDaily[day, default: 0] += row.durationMinutes
            } else { details.priorTools.add(day, row.durationMinutes) }
        } else if kind.requiresPayloadValidation {
            if current { details.simulated.add(day, row.durationMinutes) }
            details.simulations[row.kind, default: .init()].add(row, day: day, current: current)
        } else if kind == .drill {
            if current && row.origin.sourceKind == "manualTraining" { details.manual.add(day, row.durationMinutes) }
            for d in row.drills {
                let category = mapping[d.drillID] ?? "combined"
                let units = d.units.sorted().joined(separator: "/")
                let key = Report.MoveKey(category: category, drill: d.drillID, units: units)
                var move = moves[key] ?? Report.Move(key: key, title: d.title)
                if current {
                    details.categories[category, default: .init()].parts[units, default: .init()].add(d)
                    move.current.add(d)
                    moveDays[key, default: []].insert(day)
                    if day > (titleDates[key] ?? .distantPast) || (day == titleDates[key] && d.title < move.title) {
                        titleDates[key] = day; move.title = d.title
                    }
                } else {
                    details.categories[category, default: .init()].previous.add(d)
                    move.previous.add(d)
                }
                moves[key] = move
            }
        }
    }

    private struct Group: Hashable, Sendable {
        let type: String, cohort: String, unit: String
    }
    private var answers = [Group: [TrainingCognitiveAnswer]]()
    private var previousErrors = [Group: (sum: Double, count: Int)]()

    mutating func add(_ answer: TrainingCognitiveAnswer, current: Bool) {
        let group = Group(type: answer.quizType, cohort: answer.cohort, unit: answer.measurementUnit)
        if current { answers[group, default: []].append(answer) }
        else if let e = answer.measurementError, e.isFinite {
            previousErrors[group, default: (0,0)].sum += abs(e)
            previousErrors[group, default: (0,0)].count += 1
        }
    }

    func result(owner: String, calendar: Calendar) -> Report {
        var r = details
        r.buckets = buckets
        var last: Date?, streak = 0
        for day in daily.keys.sorted() {
            let next = last.flatMap { calendar.date(byAdding: .day, value: 1, to: $0) }
            streak = next == day ? streak + 1 : 1
            last = day
            r.longest = max(streak, r.longest)
            let value = daily[day] ?? 0
            if r.peakDay == nil || value > r.peakMinutes { r.peakDay = day; r.peakMinutes = value }
        }
        r.peakToolMinutes = toolDaily.values.max() ?? 0
        for var move in moves.values.sorted(by: {
            if $0.current.sets != $1.current.sets { return $0.current.sets > $1.current.sets }
            return ($0.key.drill, $0.key.units) < ($1.key.drill, $1.key.units)
        }) where move.current.target > 0 {
            move.days = moveDays[move.key]?.count ?? 0
            r.categories[move.key.category, default: .init()].moves.append(move)
            if let delta = move.change {
                if delta > (r.gain?.change ?? 0) { r.gain = move }
                if delta < (r.loss?.change ?? 0) { r.loss = move }
            }
        }
        r.simulations = r.simulations.filter { !$0.value.volume.days.isEmpty }
        for (key, items) in answers {
            let stats = TrainingReadProjection.cognitive(items, ownerKey: owner, start: nil, quizType: key.type, cohort: key.cohort, trendSampleLimit: 50)
            let prior = previousErrors[key].map { $0.sum / Double($0.count) }
            let quiz = Report.Quiz(type: key.type, cohort: key.cohort, unit: key.unit,
                total: stats.totalQuestions, measured: stats.validSampleCount,
                correct: items.filter { ($0.measurementError ?? .infinity) <= $0.measurementThreshold }.count,
                threshold: Set(items.map(\.measurementThreshold)).count == 1 ? items.first?.measurementThreshold : nil,
                average: stats.averageError, previous: prior, best: stats.bestError, ranges: stats.rangeStats,
                corner: stats.cornerTrend.map(\.averageError), side: stats.sideTrend.map(\.averageError),
                latest: items.map(\.date).max() ?? .distantPast)
            r.quizzes[key.type, default: []].append(quiz)
        }
        for key in Array(r.quizzes.keys) {
            r.quizzes[key]?.sort {
                if $0.independent != $1.independent { return $0.independent }
                if $0.latest != $1.latest { return $0.latest > $1.latest }
                return $0.cohort < $1.cohort
            }
        }
        return r
    }
}

/// Whole percentage for a training score. Aggregate counts before rounding.
/// Keep the raw ratio for sorting, thresholds and progress bars.
enum TrainingSuccessRate {
    static func percent(made: Int, target: Int) -> Int? {
        guard made >= 0, target > 0 else { return nil }
        // Use the exact fraction even at a half point (23/40 = 57.5%).
        // Full-width multiplication also handles large imported counts.
        let divisor = UInt(target)
        let scaled = UInt(made).multipliedFullWidth(by: 100)
        guard scaled.high < divisor else { return nil }
        let (whole, remainder) = divisor.dividingFullWidth(scaled)
        guard whole <= UInt(Int.max) else { return nil }
        return Int(exactly: whole + (remainder * 2 >= divisor ? 1 : 0))
    }
}
