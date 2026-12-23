import Foundation

@main enum CheckNotices {
    static func main() throws {
        let keys: [CueLanguage.Key] = [.loginBenefits, .syncConsentBody, .syncMergeBody, .syncScope,
                                       .accountDeleteWarning, .proOtherOwner]
        #if DEBUG
        var errors: [String] = []
        let tables = CueLanguage.loadTranslations(read: {
            try Data(contentsOf: URL(fileURLWithPath: "CuePhys/Core/Localization/CueLanguagePilot.json"))
        }, report: { errors.append($0) })
        precondition(errors.isEmpty, errors.prefix(5).joined(separator: "\n"))
        #endif
        for language in CueLanguage.available.sorted(by: { $0.rawValue < $1.rawValue }) {
            for key in keys {
                #if DEBUG
                precondition(language.presentationLanguage(requiring: [key], in: tables) == language)
                let text = language.text(key, in: tables)
                #else
                let text = language.text(key)
                #endif
                let region = language == .english ? "mainland China" : language == .traditional ? "中國大陸" : "中国大陆"
                switch key {
                case .accountDeleteWarning:
                    precondition(text.contains(language == .english ? "lifetime membership" : language == .traditional ? "永久會員" : "永久会员"))
                    precondition(text.contains(language == .english ? "new account" : language == .traditional ? "新帳號" : "新账号"))
                case .proOtherOwner:
                    precondition(text.contains("CuePhys"))
                    #if DEBUG
                    let contact = language.text(.profileAbout, in: tables)
                    #else
                    let contact = language.text(.profileAbout)
                    #endif
                    precondition(text.contains(contact))
                default:
                    precondition(text.contains(region), "\(language) \(key)")
                }
                print(language.rawValue, key, text)
            }
        }
    }
}
