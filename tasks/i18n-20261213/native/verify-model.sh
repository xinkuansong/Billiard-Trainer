#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
O=../../../output/i18n-20261213/native
R="$O/CuePhysLab/Resources"
D=$(mktemp -d "$O/model-XXXXXX")
cp App/Lesson.swift "$D/Lesson.swift"
cp "$R/"*.json "$D/"
xcrun xcstringstool compile --output-directory "$D" "$R/Localizable.xcstrings"
cat > "$D/main.swift" <<'EOF'
import Foundation
let code = CommandLine.arguments[1]
precondition(Language.auto.resolved.rawValue == code, "Unexpected preference: \(Locale.preferredLanguages) -> \(Language.auto.resolved)")
for lang in [Language.hans, .hant, .en] {
    var lesson=Lesson()
    lesson.language=lang
    lesson.start()
    let stamp=Date(timeIntervalSince1970:20000)
    lesson.started=stamp
    precondition(lesson.elapsed(stamp.addingTimeInterval(60.3))==60)
    lesson.started=nil
    lesson.seconds=37
    for i in 0...11 {
        precondition(lesson.index==i && lesson.total==(i<5 ? 10:15))
        lesson.scores[i]=i
        let decoded=try JSONDecoder().decode(Lesson.self, from: JSONEncoder().encode(lesson))
        precondition(decoded.scores==lesson.scores && decoded.index==i && decoded.seconds==37 && decoded.language==lang)
        lesson.advance()
    }
    precondition(lesson.page == .review)
    lesson.finish()
    lesson.finish()
    precondition(lesson.history.count==1 && lesson.history[0].scores==Array(0...11))
    let title=lesson.history[0].title
    precondition(title==[Language.hans:"定杆停点", .hant:"定桿停點", .en:"Stop Shots"][lang])
    lesson.language=lang == .en ? .hans:.en
    lesson.start()
    precondition(lesson.scores.allSatisfy{$0==0} && lesson.history[0].title==title)
    for i in 0...10 {
        let a = Reading.part(i,lang)
        let original=Reading.part(i,.hans)
        precondition(a.image==original.image && a.params?.spinY==original.params?.spinY && a.params?.velocity==original.params?.velocity)
        precondition(!a.title.isEmpty && !a.content.isEmpty)
        if lang == .en {
            for value in [a.title,a.content,a.caption ?? ""] { precondition(value.range(of:"[一-鿿]",options:.regularExpression)==nil) }
        }
    }
}
print("PASS",Locale.preferredLanguages,code,"3 languages, score restoration, timer, idempotent save, snapshots, 11 sections")
EOF
xcrun swiftc "$D/main.swift" "$D/Lesson.swift" -o "$D/probe"
for spec in 'zh-Hans zh-CN' 'zh-Hant zh-TW' 'zh-Hant zh-HK' 'zh-Hant zh-MO' 'zh-Hans zh-SG' 'en en-US' 'en ja-JP' 'zh-Hans ja-JP,zh-CN' 'zh-Hant zh-Hant-CN' 'zh-Hans zh-Hans-HK'; do
    "$D/probe" "${spec%% *}" -AppleLanguages "(${spec#* })"
done
