import Foundation

enum AppMetadata {
    static let supportAddress = "contact@youbilliards.com"
    static let displayName = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "CuePhys"
    static var defaultUserName: String { "\(displayName) 用户" }

    static var versionDisplay: String { versionDisplay(in: .simplified) }

    static func versionDisplay(in language: CueLanguage) -> String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        return language.text(.profileVersion)
            .replacingOccurrences(of: "{version}", with: version)
            .replacingOccurrences(of: "{build}", with: build)
    }
}
