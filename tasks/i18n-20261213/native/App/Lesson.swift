import SwiftUI

enum Language: String, Codable, CaseIterable {
    case auto, hans = "zh-Hans", hant = "zh-Hant", en
    var resolved: Language {
        guard self == .auto else { return self }
        for tag in Locale.preferredLanguages {
            let code = Locale.Language(identifier: tag)
            switch code.languageCode?.identifier {
            case "zh": return code.script?.identifier == "Hant" ? .hant : .hans
            case "en": return .en
            default: continue
            }
        }
        return .en
    }
    var name: String {
        switch self {
        case .hans: return "简体中文"
        case .hant: return "繁體中文"
        case .en: return "English"
        case .auto: return resolved.name
        }
    }
    func text(_ key: String) -> String {
        guard let path = Bundle.main.path(forResource: resolved.rawValue, ofType: "lproj"),
              let language = Bundle(path: path) else { preconditionFailure("Missing language bundle") }
        return language.localizedString(forKey: key, value: nil, table: "Localizable")
    }
}

struct Reading: Decodable {
    struct Shot: Decodable { let spinY, velocity: Double }
    struct Part: Decodable {
        let title, content: String
        let image, caption: String?
        let params: Shot?
    }
    struct Chapter: Decodable { let sections: [Part] }
    let tutorial: Chapter
    static func resource<T: Decodable>(_ name: String) -> T {
        do {
            guard let url = Bundle.main.url(forResource: name, withExtension: "json") else {
                throw CocoaError(.fileNoSuchFile)
            }
            return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
        } catch { fatalError("Invalid lab resource \(name): \(error)") }
    }
    static let lesson: Reading = resource("drill_c010")
    static let translations: [String:[String]] = resource("Guide")
    static func part(_ n: Int, _ lang: Language) -> Part {
        let src = lesson.tutorial.sections[n]
        if lang == .hans { return src }
        func localized(_ key: String) -> String {
            guard let words = translations[key], words.count == 2 else { preconditionFailure(key) }
            return words[lang == .hant ? 0 : 1]
        }
        let title: String
        var caption: String?
        switch n {
        case 0: title = localized("principle")
        case 1: title = localized("setup"); caption = localized("intro")
        case 9: title = localized("trouble")
        case 10: title = localized("after")
        default:
            title = String(format: localized("shot"), n-1)
            let angle = src.caption!.split(separator: " ").last!.dropLast()
            caption = String(format: localized("aim"), String(angle))
        }
        return Part(title: title, content: localized("body\(n)"), image: src.image, caption: caption, params: src.params)
    }
}

struct Snapshot: Codable, Identifiable {
    let id: UUID
    let date: Date
    let title, goal: String
    let scores, targets: [Int]
    let seconds: Int
}

struct Lesson: Codable {
    enum Page: String, Codable { case home, train, review, done }
    static let targets = Array(repeating: 10, count: 5) + Array(repeating: 15, count: 7)
    var language = Language.auto
    var page = Page.home
    var scores = Array(repeating: 0, count: 12)
    var index = 0
    var editing = false
    var chapter: Int?
    var history: [Snapshot] = []
    var seconds = 0
    var started: Date?
    var isWarm: Bool { index < 5 }
    var total: Int { Self.targets[index] }
    var titleKey: String { isWarm ? "warm" : "lesson" }
    func elapsed(_ now: Date) -> Int {
        seconds + (started.map { max(0,Int(now.timeIntervalSince($0))) } ?? 0)
    }
    mutating func pause() {
        seconds = elapsed(Date())
        started = nil
    }
    mutating func start() {
        guard page == .home || page == .done else { return }
        page = .train
        index = 0
        scores = Array(repeating: 0, count: 12)
        editing = false
        seconds = 0
        started = Date()
    }
    mutating func advance() {
        guard page == .train else { return }
        if index == 11 || editing { editing = false; page = .review }
        else { index += 1 }
    }
    mutating func finish() {
        guard page == .review else { return }
        pause()
        history.insert(Snapshot(id: UUID(), date: Date(), title: language.text("lesson"),
                                goal: language.text("goal1"), scores: scores,
                                targets: Self.targets, seconds: seconds), at: 0)
        page = .done
    }
}

@MainActor final class Session: ObservableObject {
    @Published private(set) var lesson = Lesson()
    @Published var issue = false
    private let file: URL
    init() {
        let test = ProcessInfo.processInfo.arguments.contains("--labTest")
        file = URL.applicationSupportDirectory.appending(path: test ? "uitest-v1.json" : "lesson-v1.json")
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            guard FileManager.default.fileExists(atPath: file.path) else { return }
            if test && ProcessInfo.processInfo.arguments.contains("--fresh") {
                try FileManager.default.removeItem(at: file)
                return
            }
            let restored = try JSONDecoder().decode(Lesson.self, from: Data(contentsOf: file))
            guard restored.scores.count == 12, (0..<12).contains(restored.index),
                  (0...10).contains(restored.chapter ?? 0),
                  zip(restored.scores, Lesson.targets).allSatisfy({ (0...$0.1).contains($0.0) })
            else { throw CocoaError(.fileReadCorruptFile) }
            lesson = restored
        } catch { report(error) }
    }
    func update(_ change: (inout Lesson) -> Void) {
        guard !issue else { return }
        var next = lesson
        change(&next)
        do {
            try JSONEncoder().encode(next).write(to: file, options: .atomic)
            lesson = next
        } catch { report(error) }
    }
    private func report(_ error: Error) {
        issue = true
        print("Lab snapshot error: \(error)")
    }
}
