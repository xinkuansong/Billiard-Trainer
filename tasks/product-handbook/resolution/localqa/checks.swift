func check(_ value: Bool, _ line: Int = #line) {
    if !value { print("FAIL checks.swift line", line); exit(1) }
}
let stage = CommandLine.arguments[1]
let seed = stage == "seed"
let west = stage == "west"
var cal = Calendar(identifier: .gregorian)
cal.timeZone = TimeZone(identifier: west ? "America/Los_Angeles" : "Asia/Shanghai")!
let before = ISO8601DateFormatter().date(from: "2026-12-31T23:59:00+08:00")!
let after = before.addingTimeInterval(120)
let now = seed ? before : after
let defaults = UserDefaults(suiteName: "localqa." + UUID().uuidString)!
let projects = TrainingProject.allCases
check(projects.count == 13)
for p in projects {
    let limit = p == .multiBall ? 1 : 5
    check(p.freeDailyLimit == limit && p.roundCount == (p == .multiBall ? 5 : 15))
    let file = URL(fileURLWithPath: p.rawValue + ".json")
    let saved = URL(fileURLWithPath: p.rawValue + ".views")
    let book = TrainingQuotaLedger(namespace: p.rawValue, defaults: defaults, now: { now }, calendar: { cal }, fileURL: file)
    if seed {
        var presentation = TrainingPresentation(is3D: false)
        for n in 0..<limit {
            let id = UUID()
            check(try book.reserve(id, limit: limit, premium: false))
            presentation.observe(.twoD, questionID: id)
            presentation.current = .threeD
            check(try book.reserve(id, limit: limit, premium: false))
            presentation.accept(questionID: id, at: now, premium: false)
            check(presentation.label(for: id) == "2D+3D")
            try book.accept(presentation.receipts[id]!)
            check(try book.used() == n + 1)
        }
        check(try !book.reserve(UUID(), limit: limit, premium: false))
        let pro = UUID()
        check(try book.reserve(pro, limit: limit, premium: true))
        presentation.accept(questionID: pro, at: now, premium: true)
        try book.accept(presentation.receipts[pro]!)
        check(try book.used() == limit)
        try JSONEncoder().encode(presentation).write(to: saved)
    } else {
        let presentation = try JSONDecoder().decode(TrainingPresentation.self, from: Data(contentsOf: saved))
        check(presentation.receipts.count == limit + 1)
        let expected = west ? limit : (stage == "east" ? 0 : 1)
        check(try book.used() == expected)
        for receipt in presentation.receipts.values { try book.accept(receipt) }
        check(try book.used() == expected)
        let next = UUID()
        check(try book.reserve(next, limit: limit, premium: false) == (expected < limit))
        if stage == "east" {
            try book.accept(.init(questionID: next, acceptedAt: now, charged: true))
            check(try book.used() == 1)
        }
    }
}
print(stage, cal.timeZone.identifier, "PASS ledger 13 projects")
if seed {
    let warmup = TrainingDrillReadSummary(id: UUID(), drillID: "warmup", title: "", orderIndex: 0, sets: 5, made: 0, target: 50, units: ["ball"], hasPositiveTarget: true, uniformTarget: 10, firstUnit: "ball")
    let drill = TrainingDrillReadSummary(id: UUID(), drillID: "fixture", title: "", orderIndex: 1, sets: 7, made: 4, target: 105, units: ["ball"], hasPositiveTarget: true, uniformTarget: 15, firstUnit: "ball")
    func row(_ kind: String, _ date: Date, _ minutes: Int, owner: String = "test") -> TrainingRecordSummary {
        .init(key: .init(ownerKey: owner, id: UUID()), sourceRevision: UUID(), kind: kind, state: .recorded, sourceDate: date, reportingDate: .instant(date), historyDayDate: .instant(date), historySortDate: .instant(date), durationMinutes: minutes, title: "", measurement: nil, simulation: nil, origin: .init(), drills: kind == "drill" ? [warmup, drill] : [])
    }
    let rows = [row("drill", before, 7), row("cognitive", after, 3), row("tool", after, 5), row("simulatedAccuracy", after, 11), row("drill", after, 100, owner: "other")]
    try JSONEncoder().encode(rows).write(to: URL(fileURLWithPath: "rows"))
    exit(0)
}
let rows = try JSONDecoder().decode([TrainingRecordSummary].self, from: Data(contentsOf: URL(fileURLWithPath: "rows")))
check(TrainingReadProjection.library(rows + rows, ownerKey: "test").practiceCounts == ["fixture": 1, "warmup": 1])
let start = cal.startOfDay(for: before)
let old = cal.date(byAdding: .day, value: -7, to: start)!
let manual = TrainingReportingDate.manual(year: 2027, month: 1, day: 1, fallback: before).resolved(timeZone: cal.timeZone)
check(cal.component(.year, from: manual) == 2027 && cal.component(.hour, from: manual) == 12)
for range in [TrainingStatisticsRange.week, .month, .year] {
    let s = TrainingReadProjection.statistics(rows, ownerKey: "test", start: start, previousStart: old, now: after, range: range, calendar: cal, categoryMapping: ["warmup": "accuracy", "fixture": "fundamentals"])
    check(s.trainingDays == (west ? 1 : 2) && s.totalDurationMinutes == 10 && s.minutesByKind.tool == 5)
    check(s.durationBars.map(\.minutes) == (west || range == .month ? [10] : [7, 3]))
    check(s.categoryScores.count == 2 && s.categoryScores[0].made == 4 && s.categoryScores[0].target == 105 && s.categoryScores[0].sets == 7)
    check(s.categoryScores[1].made == 0 && s.categoryScores[1].target == 50 && s.totalSets == 12)
    check(s.categoryScores.reduce(0) { $0 + $1.target } == 155)
}
for (month, expected) in [(before, west ? 26 : 7), (manual, west ? 0 : 19)] {
    let result = TrainingReadProjection.monthly(rows, ownerKey: "test", interval: cal.dateInterval(of: .month, for: month)!, calendar: cal, revision: 1)
    check(result.value.durationMinutes == expected && result.value.activityDays == (expected == 0 ? 0 : 1))
}
print(stage, "PASS library ID, 4/105, 7 sets, overall 4/155, training 10, all 26, local days", west ? 1 : 2)
for (zone, anchor, cutoff) in [
    ("Asia/Shanghai", "2027-01-01T00:01:00+08:00", "2026-11-03T00:00:00+08:00"),
    ("America/Los_Angeles", "2026-04-01T12:00:00-07:00", "2026-02-01T00:00:00-08:00"),
    ("America/Los_Angeles", "2026-12-01T12:00:00-08:00", "2026-10-03T00:00:00-07:00")
] {
    var c = cal
    c.timeZone = TimeZone(identifier: zone)!
    let at = ISO8601DateFormatter().date(from: anchor)!
    let edge = ISO8601DateFormatter().date(from: cutoff)!
    check(HistoryAccessController.cutoffDate(now: at, calendar: c) == edge)
    for premium in [false, true] {
        for seconds in [-1.0, 0, 1] {
            check(HistoryAccessController.isAccessible(date: edge.addingTimeInterval(seconds), isPremium: premium, now: at, calendar: c) == (premium || seconds >= 0))
        }
    }
}
print(stage, "PASS history cutoff including DST")
