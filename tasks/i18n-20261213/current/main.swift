import Foundation
let all = Set(CueLanguage.allCases)
let vectors: [(String, [String], CueLanguage)] = [
    ("system", ["zh-Hans-TW"], .simplified), ("system", ["zh-Hant-CN"], .traditional),
    ("system", ["zh_HK"], .traditional), ("system", ["zh-MO"], .traditional),
    ("system", ["zh-TW"], .traditional), ("system", ["zh-SG"], .simplified),
    ("system", ["fr", "en-GB", "zh"], .english), ("system", ["ja", "zh-CN"], .simplified),
    ("system", ["de"], .english), ("system", [], .english),
    ("zh-Hant", ["en"], .traditional), ("en", ["zh-Hans"], .english),
    ("zh-Hans", ["en"], .simplified), ("invalid", ["zh-HK"], .traditional)
]
for (stored, prefs, expected) in vectors {
    precondition(CueLanguage.resolve(stored, preferred: prefs, enabled: all) == expected)
}
precondition(CueLanguage.resolve("en", preferred: ["en","zh-TW"], enabled:[.traditional,.simplified]) == .traditional)
precondition(CueLanguage.resolve("zh-Hant", preferred: ["en"], enabled: [.simplified]) == .simplified)
#if DEBUG
for language in [CueLanguage.english,.traditional] {
    let table = CueLanguage.translations[language.rawValue]!
    precondition(Set(table.keys) == Set(CueLanguage.Key.allCases.map(\.rawValue)))
    for key in CueLanguage.Key.allCases {
        precondition(language.text(key) == table[key.rawValue])
    }
}
precondition(CueLanguage.english.sets(1) == "1 set" && CueLanguage.english.sets(2) == "2 sets")
precondition(CueLanguage.traditional.sets(2) == "2 組")
precondition(CueLanguage.english.trainingDay(formattedDate: "Dec 13, 2026") == "Training day is Dec 13, 2026")
#else
precondition(CueLanguage.available == [.simplified])
precondition(CueLanguage.resolve("en", preferred: ["en"]) == .simplified)
#endif
print("PASS 16 language resolution cases and build-specific table checks")
