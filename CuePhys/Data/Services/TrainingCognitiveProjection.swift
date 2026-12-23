import Foundation

extension TrainingReadProjection {
    static func cognitive(_ answers: [TrainingCognitiveAnswer], ownerKey: String,
                          start: Date?, quizType: String?, cohort: String?,
                          hasResults: Bool? = nil, trendSampleLimit: Int? = nil) -> TrainingCognitiveReadSummary {
        typealias Summary = TrainingCognitiveReadSummary
        let eligible = answers.filter {
            $0.key.ownerKey == ownerKey && $0.firstAnswer
                && (start == nil || $0.date >= start!) && (quizType == nil || $0.quizType == quizType!)
        }
        let cohorts = Set(eligible.map(\.cohort))
        let selected = cohort.flatMap { cohorts.contains($0) ? $0 : nil }
            ?? eligible.sorted { $0.date > $1.date }.first?.cohort
        let values = eligible.filter { $0.cohort == selected }
        let measured = values.compactMap(\.measurementError)
        let trendValues = values.filter { $0.measurementError != nil }.sorted { $0.date < $1.date }
        func trend(_ list: [TrainingCognitiveAnswer]) -> [Summary.TrendPoint] {
            // Restrict the samples before batching so a partial group at the
            // end cannot displace the oldest measurements in a 50-answer window.
            let lower = list.count - min(list.count, max(0, trendSampleLimit ?? list.count))
            return stride(from: lower, to: list.count, by: 5).map { index in
                let batch = list[index..<min(index + 5, list.count)]
                return .init(groupIndex: (index - lower) / 5 + 1,
                             averageError: batch.compactMap(\.measurementError).reduce(0, +) / Double(batch.count))
            }
        }
        func stat(_ label: String, _ subset: [TrainingCognitiveAnswer]) -> Summary.RangeStat {
            let finite = subset.compactMap(\.measurementError).filter(\.isFinite).map(abs)
            let accurate = subset.filter { ($0.measurementError ?? .infinity) <= $0.measurementThreshold }.count
            return .init(label: label, sampleCount: subset.count,
                         accurateRate: subset.isEmpty ? 0 : Double(accurate) / Double(subset.count),
                         meanError: finite.isEmpty ? nil : finite.reduce(0, +) / Double(finite.count))
        }
        let ranges: [Summary.RangeStat]
        if values.first?.hasMetadata == true {
            ranges = SceneTrainingConfiguration.AngleRange.allCases.filter { $0 != .mixed }.map { range in
                let degrees = range == .thin ? 71...90 : range.degrees
                return stat(range == .thin ? "极薄球 · 71–90°" : range.label,
                            values.filter {
                                let rounded = $0.angle.rounded()
                                return rounded >= Double(degrees.lowerBound) && rounded <= Double(degrees.upperBound)
                            })
            }
        } else {
            ranges = stride(from: 0, to: 90, by: 15).map { lower in
                let upper = lower + 15
                return stat("\(lower)° - \(upper)°", values.filter {
                    $0.angle >= Double(lower) && ($0.angle < Double(upper) || (upper == 90 && $0.angle == 90))
                })
            }
        }
        return .init(hasResults: hasResults ?? answers.contains { $0.key.ownerKey == ownerKey },
            availableCohorts: cohorts.sorted(), selectedCohort: selected,
            unit: values.first?.measurementUnit ?? "°", totalQuestions: values.count,
            validSampleCount: measured.count,
            averageError: measured.isEmpty ? nil : measured.reduce(0, +) / Double(measured.count),
            bestError: measured.min(),
            accurateRate: values.isEmpty ? nil : Double(values.filter {
                ($0.measurementError ?? .infinity) <= $0.measurementThreshold
            }.count) / Double(values.count),
            overallTrend: trend(trendValues),
            cornerTrend: trend(trendValues.filter { $0.pocketType == PocketType.corner.rawValue }),
            sideTrend: trend(trendValues.filter { $0.pocketType == PocketType.side.rawValue }), rangeStats: ranges)
    }
}
