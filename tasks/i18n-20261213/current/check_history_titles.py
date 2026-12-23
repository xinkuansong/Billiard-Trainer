"""Compile the pure presentation logic with the app's actual pilot tables on macOS.

This is not an app build or a test of SwiftUI layout, SwiftData, or ActivityKit.
"""
from pathlib import Path
import json
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[3] / "CuePhys"


def fragment(file, start, end):
    source = (ROOT / file).read_text()
    begin = source.index(start)
    return source[begin:source.index(end, begin)]


def run():
    project = 'Core/Training/TrainingProject.swift'
    grid = 'Core/Components/BTSetInputGrid.swift'
    row = "Features/History/Views/HistorySummaryRow.swift"
    record = 'Data/Services/CueRecordText.swift'
    service = 'Data/Services/TrainingReadContract.swift'
    pieces = [
        'import Foundation',
        fragment(service, 'enum TrainingReadKind:', '/// Missing work'),
        fragment(project, 'enum TrainingProject:', '    func historyTitle(') + '}',
        fragment(project, 'extension TrainingProject {\n    func displayTitle', '    func quantity(') + '}',
        fragment('Features/History/ViewModels/HistoryViewModel.swift', 'enum AngleQuizType {', 'enum AngleSessionInference'),
        fragment(row, 'extension CueLanguage {\n    func angleQuiz', 'extension TrainingRecordSummary'),
        fragment(record, 'enum CueRecordText {', '    static func sourceTitle') + '}',
        fragment(grid, 'struct DrillFormationOption:', '// MARK: - Score grid'),
        fragment('Features/History/Views/TrainingDataEditorView.swift', '    struct SetDraft:', '    struct EntryDraft:'),
    ]
    main = r"""
let input = try Data(contentsOf: Bundle.main.url(forResource: "CueRecordText", withExtension: "json")!)
let table = try JSONDecoder().decode([String:[String:[String:String]]].self, from: input)
var checked = 0, layouts = 0
for (id, phrases) in table {
    for (name, translations) in phrases {
        for language in CueLanguage.allCases {
            let output = language == .simplified ? name : translations[language.rawValue]!
            precondition(CueRecordText.display(name, id: id, language: language) == output)
            precondition(CueRecordText.display(name + " ②", id: id, language: language) == name + " ②")
            precondition(CueRecordText.display(name, id: nil, language: language) == name)
            checked += 1
            let fields = id.components(separatedBy: "/layout/")
            if fields.count == 2 {
                let token = fields[1], drill = fields[0]
                precondition(CueRecordText.layout(name, drillID: drill, token: token, language: language) == output)
                precondition(CueRecordText.layout(name, drillID: drill, token: nil, language: language) == name)
                let current = DrillFormationOption(token: token, name: "Renamed", displayName: "球形99")
                let set = SetDraft(id: UUID(), setNumber: 1, unitLabel: "球", madeText: "2", targetText: "10",
                    durationText: "", formationToken: token, formationName: name, recordedToken: token, recordedName: name)
                let item = set.correctionOptions([current], drillID: drill, language: language).first!
                precondition(item.name == name && item.token == token)
                if language != .simplified { precondition(item.displayLabel(in: language) == output) }
                layouts += 1
            }
        }
    }
}
print("records", checked, "including layouts", layouts)
let cases: [(TrainingReadKind, TrainingProject, String?)] = [
    (.simulatedAccuracy, .accuracy, nil), (.separationPractice, .separation, nil),
    (.twoBallPractice, .twoBall, nil), (.threeBallPractice, .threeBall, nil), (.kBallPractice, .kBall, nil),
    (.kickPractice, .kick, nil), (.bankPractice, .bank, nil), (.defensePractice, .defense, nil),
    (.massePractice, .masse, nil), (.jumpPractice, .jump, nil),
    (.cognitive, .angle, "scene2D"), (.cognitive, .aimPoint, "aimPoint3D")
]
var titles = 0
for language in CueLanguage.allCases {
    for (kind, project, quiz) in cases {
        for view in ["", " · 2D", " · 3D", " · 2D+3D", " · 混合视图"] {
            let name = project.title + view
            let label = language.practiceRecordTitle(name, kind: kind, quiz: quiz)
            let suffix = view == " · 混合视图" ? " · 2D+3D" : view
            precondition(label == (language == .simplified ? project.title : project.displayTitle(language: language)) + suffix)
            if language == .english { precondition(!label.unicodeScalars.contains { (0x3400...0x9fff).contains($0.value) }) }
            precondition(language.practiceRecordTitle(name, kind: .tool) == name)
            let personal = name + " ②"
            precondition(language.practiceRecordTitle(personal, kind: kind, quiz: quiz) == personal)
            titles += 1
        }
    }
    for quiz in ["geometric", "table2D", "aimPoint"] {
        let name = AngleQuizType(rawValue: quiz).displayNameZh
        let label = language.practiceRecordTitle(name, kind: .cognitive, quiz: quiz)
        if language == .english { precondition(label != name) }
        precondition(language.practiceRecordTitle(name, kind: .cognitive, quiz: "unknown") == name)
        titles += 1
    }
}
print("practice titles", titles, "UI keys", CueLanguage.Key.allCases.count)
"""
    with tempfile.TemporaryDirectory() as folder:
        path = Path(folder)
        localization = ROOT/'Core/Localization'
        shutil.copy(localization/'CueLanguagePilot.json', path)
        shutil.copy(ROOT/'Resources/LanguagePilot/CueRecordText.json', path)
        entry = path/'main.swift'
        entry.write_text('\n'.join(pieces) + main)
        exe = path/'titles'
        subprocess.run(['xcrun', '--sdk', 'macosx', 'swiftc', '-DDEBUG', '-swift-version', '5',
                        str(localization/'CueLanguage.swift'), str(entry), '-o', str(exe)], check=True)
        subprocess.run([exe], check=True)


if __name__ == "__main__":
    run()
