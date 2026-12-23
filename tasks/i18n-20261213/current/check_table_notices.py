"""Exercise the production notice queue and free-table translations with a macOS UIAccessibility spy."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

from content import ROOT


def check(manifest=None, root=ROOT):
    files = json.loads(manifest.read_bytes())['files'] if manifest else None

    def source(relative):
        path = root / 'CuePhys' / relative
        if files is not None:
            key = str(path.relative_to(root))
            if sha256(path.read_bytes()).hexdigest() != files[key]['sha256']:
                raise ValueError(f'Changed file: {key}')
        return path

    def block(text, prefix):
        start = text.index(prefix)
        return text[start:text.index('\n}', start) + 2]

    language = source('Core/Localization/CueLanguage.swift')
    pilot = source('Core/Localization/CueLanguagePilot.json')
    toast = source('Core/Components/BTToast.swift').read_text()
    free = source('Features/PositionPlay/Views/FreePlayView.swift').read_text()
    daily = source('Features/PositionPlay/Views/DailyHUDPanel.swift').read_text()
    multi = source('Features/MultiBallPractice/MultiBallPracticeController.swift').read_text()
    # Extract only the extensions used here. The queue and its expiry logic run unchanged.
    position = free.index('private static let freeTableNotices:')
    free_extension = block(free[free.rindex('extension CueLanguage {', 0, position):], 'extension CueLanguage {')
    position = daily.index('    func dailyMessage(')
    daily_extension = block(daily[daily.rindex('extension CueLanguage {', 0, position):], 'extension CueLanguage {')
    multi_extension = 'extension CueLanguage {\n' + multi[
        multi.index('    private static let multiMessages:'):multi.index('    func multiAmount(')] + '}'
    main = '\n'.join([SPY, block(toast, 'enum BTToastTone:').split('    var color:')[0] + '}',
                      block(toast, 'struct BTToastMessage:'),
                      block(toast, '@MainActor\nfinal class BTRuleNoticeCenter:'),
                      free_extension, daily_extension, block(daily, 'private struct DailyRuleCopy {'),
                      multi_extension, CASES])
    with TemporaryDirectory() as tmp:
        work = Path(tmp)
        (work / pilot.name).write_bytes(pilot.read_bytes())
        (work / 'main.swift').write_text(main)
        subprocess.run(['swiftc', '-swift-version', '5', '-DDEBUG', language, work / 'main.swift',
                        '-o', work / 'queue'], check=True)
        subprocess.run([work / 'queue'], check=True)


SPY = r'''
import Foundation
import Combine

@MainActor enum UIAccessibility {
    enum Kind { case announcement }
    static var isVoiceOverRunning = true
    static var posted: [String] = []
    static func post(notification: Kind, argument: String) { posted.append(argument) }
}
'''

CASES = r'''
MainActor.assumeIsolated {
    let queue = BTRuleNoticeCenter()
    var count = 0
    for language in [CueLanguage.simplified, .traditional, .english] {
        @MainActor func verify(_ raw: String, _ expected: String) {
            queue.clear()
            UIAccessibility.posted.removeAll()
            for _ in 0..<2 {
                queue.show(raw, tone: .warning, priority: .ruling, localize: language.freeTableNotice)
            }
            queue.show("lower", tone: .info, priority: .mode)
            precondition(queue.message?.text == raw)
            precondition(UIAccessibility.posted.count == 1)
            let rendered = UIAccessibility.posted[0]
            precondition(rendered.utf8.elementsEqual(expected.utf8), "\(raw) -> \(rendered), expected \(expected)")
            UIAccessibility.isVoiceOverRunning = false
            queue.clear()
            queue.show(raw, tone: .warning, priority: .ruling, localize: language.freeTableNotice)
            precondition(UIAccessibility.posted.count == 1)
            UIAccessibility.isVoiceOverRunning = true
            count += 1
        }
        for (raw, reason) in [("母球落袋", CueLanguage.Key.multiScratch),
                              ("白球落袋", .multiScratch), ("白球离台", .dailyRuleCueOff)] {
            for (mode, key) in [("自由球", CueLanguage.Key.dailyRuleHand), ("线后自由球", .dailyRuleHeadHand)] {
                let event = "犯规：\(raw)。本次上手结束，\(mode)"
                let label = language.text(.dailyRuleFoul)
                    .replacingOccurrences(of: "{reason}", with: language.text(reason))
                    .replacingOccurrences(of: "{turn}", with: language.text(.dailyRuleVisitOver))
                    .replacingOccurrences(of: "{placement}", with: language.text(key))
                verify(event, language == .simplified ? event : label)
            }
        }
        for i in 1...9 {
            let raw = "犯规：应先碰\(i)号球。本次上手结束，自由球"
            let why = language.text(.dailyRuleShouldHit).replacingOccurrences(of: "{ball}", with: String(i))
            verify(raw, language.text(.dailyRuleFoul)
                .replacingOccurrences(of: "{reason}", with: why)
                .replacingOccurrences(of: "{turn}", with: language.text(.dailyRuleVisitOver))
                .replacingOccurrences(of: "{placement}", with: language.text(.dailyRuleHand)))
        }
        for balls in ["9", "1、9"] {
            let raw = "犯规：白球落袋，\(balls)号已重置。本次上手结束，自由球"
            let numbers = language == .english ? balls.replacingOccurrences(of: "、", with: ", ") : balls
            let label = language.text(.dailyRuleFoulRespot)
                .replacingOccurrences(of: "{reason}", with: language.text(.multiScratch))
                .replacingOccurrences(of: "{turn}", with: language.text(.dailyRuleVisitOver))
                .replacingOccurrences(of: "{balls}", with: numbers)
                .replacingOccurrences(of: "{placement}", with: language.text(.dailyRuleHand))
            verify(raw, language == .simplified ? raw : label)
        }
        for i in 1...15 {
            verify("按当前规则不能打 \(i) 号球",
                   language.text(.freeIllegalBall).replacingOccurrences(of: "{number}", with: String(i)))
            let reason = language.text(.dailyRuleLowest).replacingOccurrences(of: "{ball}", with: String(i))
            for (player, name) in [("A", CueLanguage.Key.dailyRulePlayerA), ("B", .dailyRulePlayerB)] {
                let message = "犯规（首触非最小号（应打 \(i) 号））：玩家 \(player) 自由球；自由球：可任意拖放母球"
                verify(message, language.text(.dailyRulePlayerHandMove)
                    .replacingOccurrences(of: "{player}", with: language.text(name))
                    .replacingOccurrences(of: "{reason}", with: reason))
            }
        }
        for key in [CueLanguage.Key.freeCueLocked, .sequenceNoPocket, .multiScratch, .multiChooseFirst] {
            verify(CueLanguage.simplified.text(key), language.text(key))
        }
        for raw in ["按当前规则不能打 0 号球", "按当前规则不能打 16 号球",
                    "按当前规则不能打 01 号球", "笔记 · 母球落袋  ", "犯规：未知原因。本次上手结束，自由球"] {
            verify(raw, raw)
        }
    }
    print(count, "events checked for language, identity, repeat, priority and VoiceOver off")
}
'''

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--manifest', type=Path)
    parser.add_argument('--source', type=Path, default=ROOT)
    args = parser.parse_args()
    check(args.manifest, args.source)
