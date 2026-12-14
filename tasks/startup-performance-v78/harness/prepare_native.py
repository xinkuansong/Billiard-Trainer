#!/usr/bin/env python3
"""Isolated native-page host. Fixture gate is not an application launch benchmark."""
import pathlib,json,shutil,subprocess,sys,hashlib
ROOT=pathlib.Path(__file__).resolve().parents[3]
run=json.loads((ROOT/'tasks/startup-performance-v78/run.json').read_text())
work=pathlib.Path(run['work']); source=work/'native-source'; evidence=pathlib.Path(run['evidence'])/'w3-native-prepare'
assert not source.exists(); evidence.mkdir(exist_ok=False)
subprocess.run(['/bin/cp','-cR',run['source'],str(source)],check=True)
fixture=ROOT/'tasks/tab-performance-v76/fixture'
for p in fixture.glob('TabPerformance*Fixture*.swift'): shutil.copy2(p,source/'CuePhys/App'/p.name)
audit=source/'CuePhys/App/TabPerformanceAuditFixture.swift'
audit.write_text(audit.read_text().replace('to:Calendar.current.startOfDay(for:Date())', 'to:Calendar.current.startOfDay(for:baseDate)'))
app=source/'CuePhys/App/CuePhysApp.swift' 
s=(ROOT/'CuePhys/App/CuePhysApp.swift').read_text()
def replace(old,new):
 global s
 assert s.count(old)==1,(old,s.count(old))
 s=s.replace(old,new,1)
replace('let modelContainer = ProcessInfo.processInfo.arguments.contains("-v50.inMemoryStore")\n        ? ModelContainerFactory.makeInMemoryContainer()\n        : ModelContainerFactory.makeContainer()',
 'let modelContainer = TabPerformanceFixture.container()\n    @State private var v76Ready = false\n    @State private var v76Error: String?\n    @State private var expectedJSON = ""')
replace('RootView()\n', '''Group { if ProcessInfo.processInfo.environment["V76_PREPARE"] == "1" || !v76Ready { Text("准备测试数据") } else { RootView() } }
                .overlay(alignment: .topTrailing) {
                    if v76Ready {
                        Text("ready").font(.system(size: 1)).frame(width: 1, height: 1).clipped().allowsHitTesting(false).accessibilityIdentifier("v76.ready")
                        Color.clear.frame(width: 1, height: 1).allowsHitTesting(false).accessibilityElement().accessibilityIdentifier("v78.expected").accessibilityLabel(expectedJSON)
                    } else if let v76Error { Text(v76Error).accessibilityIdentifier("v76.failed") }
                }
''')
replace('await authState.bootstrap()', '''do {
                        await authState.bootstrap()
                        try await TabPerformanceFixture.install(in: modelContainer)
                        try TabPerformanceFixture.installSnake()
                        try TabPerformanceFixture.applyPageState()
                        try await V78MixedReadAudit.run(modelContainer)
                        let expected = try JSONDecoder().decode(TabPerformanceFixture.Expected.self, from: Data(contentsOf: TabPerformanceFixture.root.appendingPathComponent("expected.json")))
                        expectedJSON = String(data: try JSONSerialization.data(withJSONObject: ["monthlyMinutes": expected.monthlyMinutes, "monthlyOffsets": Array(expected.monthlyOffsets)]), encoding: .utf8)!
                        v76Ready = true
                    } catch { v76Error = String(describing: error); print("V78 NATIVE FIXTURE FAILED", error) }''')
s=s.replace('trainingReadService.setActive(scenePhase == .active)','trainingReadService.setActive(v76Ready && scenePhase == .active)').replace('trainingReadService.setActive(newPhase == .active)','trainingReadService.setActive(v76Ready && newPhase == .active)')
replace('.onChange(of: scenePhase) { _, newPhase in', '''.onChange(of: v76Ready) { _, ready in trainingReadService.setActive(ready && scenePhase == .active) }
                .onChange(of: scenePhase) { _, newPhase in''')
app.write_text(s)
# Reference day only in the isolated enumerated presentation consumers.
sys.path.insert(0,str(fixture)); from run import freeze_reference_clock
freeze_reference_clock(source,evidence,repair_readiness=False)
for rel in ['Features/History/Views/HistoryCalendarView.swift','Features/DrillLibrary/Views/DrillListView.swift']:
 p=source/'CuePhys'/rel;p.write_text(p.read_text().replace('Date()', 'TabPerformanceFixture.referenceDate'))
yml=source/'project.yml'; yml.write_text(yml.read_text().replace('com.youbilliards.cuephys.v78tests','com.youbilliards.cuephys.v78native'))
# Separate profiles must also isolate non-SQLite checkpoints/defaults after failed preparation.
for rel, old, new in [('CuePhys/Core/Training/TrainingCheckpointStore.swift', '.appendingPathComponent("CuePhys/TrainingCheckpoints")', '.appendingPathComponent("CuePhys/TrainingCheckpoints/" + TabPerformanceFixture.profile + "-" + String(TabPerformanceFixture.count))'), ('CuePhys/Data/Services/CustomFormationStore.swift', '.appendingPathComponent("CustomFormations", isDirectory: true)', '.appendingPathComponent("CustomFormations/" + TabPerformanceFixture.profile + "-" + String(TabPerformanceFixture.count), isDirectory: true)'), ('CuePhys/Data/Services/DailyClearanceStore.swift', 'init(defaults: UserDefaults = .standard,', 'init(defaults: UserDefaults = UserDefaults(suiteName: "v76.daily." + TabPerformanceFixture.profile + "-" + String(TabPerformanceFixture.count))!,'), ('CuePhys/Features/SnakePractice/SnakePracticeController.swift', 'init(defaults: UserDefaults = .standard)', 'init(defaults: UserDefaults = UserDefaults(suiteName: "v76.snake." + TabPerformanceFixture.profile + "-" + String(TabPerformanceFixture.count))!)')]:
    p=source/rel; value=p.read_text(); assert value.count(old)==1, rel; p.write_text(value.replace(old,new))
shutil.copy2(ROOT/'tasks/startup-performance-v78/harness/V78MixedReadAudit.swift', source/'CuePhys/App/V78MixedReadAudit.swift')
for p in (ROOT/'tasks/startup-performance-v78/harness').glob('V78Native*Tests.swift'): shutil.copy2(p,source/'CuePhysUITests'/p.name)
with (evidence/'xcodegen.log').open('w') as f: subprocess.run(['make','-f','scripts/Makefile','xcodegen'],cwd=source,stdout=f,stderr=subprocess.STDOUT,check=True)
(evidence/'sources.json').write_text(json.dumps({str(p.relative_to(source)):hashlib.sha256(p.read_bytes()).hexdigest() for p in source.rglob('*.swift')},indent=2))
print(source)
