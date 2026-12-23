import Foundation

/// Read-only translations of recorded phrases (§6.5). This table is independent
/// of the current drill library, plan ordering, OTA content and scoring rules.
/// A renamed or unknown phrase without an exact entry keeps its recorded text.
enum CueRecordText {
    #if DEBUG
    private static let glossary: [String: [String: [String: String]]] = {
        do {
            guard let url = Bundle.main.url(forResource: "CueRecordText", withExtension: "json") else {
                throw CocoaError(.fileNoSuchFile)
            }
            return try JSONDecoder().decode([String: [String: [String: String]]].self,
                                            from: Data(contentsOf: url))
        } catch {
            NSLog("CueRecordText: recorded text fallback, %@", String(describing: error))
            return [:]
        }
    }()
    #endif

    static func display(_ original: String, id: String?, language: CueLanguage) -> String {
        #if DEBUG
        if language != .simplified, let id, let result = glossary[id]?[original]?[language.rawValue],
           !result.isEmpty { return result }
        #endif
        return original
    }

    static func layout(_ name: String?, drillID: String?, token: String?, language: CueLanguage) -> String? {
        guard let name, let drillID, let token, !token.isEmpty else { return name }
        return display(name, id: drillID + "/layout/" + token, language: language)
    }

    static func sourceTitle(_ session: TrainingSession, language: CueLanguage) -> String? {
        guard let original = session.sourceTitleSnapshot else { return nil }
        switch session.sourceKind {
        case TodayScheduleSourceKind.officialLesson:
            return display(original, id: session.lessonId ?? session.sourceId, language: language)
        case TodayScheduleSourceKind.libraryDrill:
            return display(original, id: session.sourceId, language: language)
        default:
            // Personal templates and manually entered sessions have no translatable title.
            return original
        }
    }

    static func sourceSubtitle(_ session: TrainingSession, language: CueLanguage) -> String? {
        guard let original = session.sourceSubtitleSnapshot, language != .simplified else {
            return session.sourceSubtitleSnapshot
        }
        switch session.sourceKind {
        case TodayScheduleSourceKind.officialLesson:
            guard let lesson = session.lessonId ?? session.sourceId,
                  let dot = lesson.lastIndex(of: "."),
                  let separator = original.range(of: " · 第 ", options: .backwards),
                  original.hasSuffix(" 课"),
                  let ordinal = Int(original[separator.upperBound...].dropLast(2)), ordinal > 0,
                  original.hasSuffix(" · 第 \(ordinal) 课") else { return original }
            let stage = display(String(original[..<separator.lowerBound]),
                                id: String(lesson[..<dot]), language: language)
            return stage + " · " + language.countText(.homeLesson, ordinal)
        case TodayScheduleSourceKind.template:
            if let count = Int(original.prefix(while: { $0.isNumber })),
               original == "\(count) 个动作" { return language.drillCount(count) }
            return original
        default:
            return original
        }
    }
}

extension DrillEntry {
    func recordedName(in language: CueLanguage) -> String {
        CueRecordText.display(drillNameZh, id: drillId, language: language)
    }
}
