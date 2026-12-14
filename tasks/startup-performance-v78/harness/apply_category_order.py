"""Apply the explicitly approved v78.2 category tie rule to a stopped snapshot."""
from pathlib import Path
import argparse
p=argparse.ArgumentParser();p.add_argument('source',type=Path);args=p.parse_args();root=args.source

def replace(path, old, new):
 file=root/path;s=file.read_text()
 assert s.count(old)==1,(path,s.count(old))
 file.write_text(s.replace(old,new))

replace(Path('CuePhys/Data/Services/DrillContentService.swift'),
 '    var id: String { rawValue }\n\n    var nameZh: String {',
 '''    var id: String { rawValue }

    /// v78.2: preserve the existing category order when counts/days tie.
    /// Unknown future identifiers remain deterministic after known categories.
    static func precedesInReportingOrder(_ lhs: String, _ rhs: String) -> Bool {
        let left = DrillCategory(rawValue: lhs).flatMap { allCases.firstIndex(of: $0) } ?? allCases.count
        let right = DrillCategory(rawValue: rhs).flatMap { allCases.firstIndex(of: $0) } ?? allCases.count
        return left == right ? lhs < rhs : left < right
    }

    static func dominantCategory(in counts: [String: Int]) -> String {
        counts.max { lhs, rhs in
            lhs.value == rhs.value ? precedesInReportingOrder(rhs.key, lhs.key) : lhs.value < rhs.value
        }?.key ?? combined.rawValue
    }

    var nameZh: String {''')
for file in ['CuePhys/Data/Services/TrainingHistoryRead.swift',
             'CuePhys/Features/History/Views/TrainingDetailView.swift',
             'CuePhys/Features/History/ViewModels/HistoryViewModel.swift',
             'CuePhys/Features/History/ViewModels/StatisticsViewModel.swift']:
 replace(Path(file),'counts.max(by: { $0.value < $1.value })?.key ?? "combined"','DrillCategory.dominantCategory(in: counts)')
replace(Path('CuePhys/Data/Services/TrainingStatisticsProjection.swift'),
 'primaryCounts.max(by: { $0.value < $1.value })?.key ?? "combined"', 'DrillCategory.dominantCategory(in: primaryCounts)')
replace(Path('CuePhys/Data/Services/TrainingStatisticsProjection.swift'),
 '.sorted { $0.days > $1.days }.prefix(3)',
 '.sorted { $0.days == $1.days ? DrillCategory.precedesInReportingOrder($0.category, $1.category) : $0.days > $1.days }.prefix(3)')
replace(Path('CuePhys/Features/History/ViewModels/StatisticsViewModel.swift'),
 '''        let mapped: [(category: String, days: Int)] = catDays.map { key, value in
            let name = DrillCategory(rawValue: key)?.shortNameZh ?? key
            return (category: name, days: value.count)
        }
        return Array(mapped.sorted { $0.days > $1.days }.prefix(3))''',
 '''        let ranked = catDays.map { (category: $0.key, days: $0.value.count) }.sorted {
            $0.days == $1.days ? DrillCategory.precedesInReportingOrder($0.category, $1.category) : $0.days > $1.days
        }
        return ranked.prefix(3).map {
            (category: DrillCategory(rawValue: $0.category)?.shortNameZh ?? $0.category, days: $0.days)
        }''')
print('Applied v78.2 category order:',root)
