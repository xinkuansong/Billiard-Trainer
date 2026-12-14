import ActivityKit
import Foundation

struct RestTimerAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var endDate: Date
        var totalSeconds: Int
        // Optional for activities already running when this version is installed.
        var languageCode: String?
        var displayDrillName: String?

        var language: CueLanguage {
            guard let languageCode, let language = CueLanguage(rawValue: languageCode),
                  CueLanguage.available.contains(language) else { return .simplified }
            #if DEBUG
            return language.presentationLanguage(requiring: [.restBetweenSets, .restEnded, .restRemainingProgress])
            #else
            return language
            #endif
        }

        func title(expired: Bool) -> String {
            language.text(expired ? .restEnded : .restBetweenSets)
        }

        func drillName(original: String) -> String {
            guard languageCode == language.rawValue, let displayDrillName,
                  !displayDrillName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return original }
            return displayDrillName
        }
    }

    var drillName: String
}
