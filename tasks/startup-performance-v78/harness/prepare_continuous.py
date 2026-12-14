#!/usr/bin/env python3
"""Wire diagnostic-only continuous work into the isolated native host, between runs."""
from pathlib import Path
import json, shutil

root = Path(__file__).resolve().parents[3]
task = root / 'tasks/startup-performance-v78'
run = json.loads((task / 'run.json').read_text())
source = Path(run['work']) / 'native-source'
app = source / 'CuePhys/App/CuePhysApp.swift'
text = app.read_text()
assert 'V78ContinuousAudit' not in text
text = text.replace('@State private var v76Ready = false',
    '@State private var v76Ready = ProcessInfo.processInfo.environment["V78_LIVE"] == "1"')
needle = '                .overlay(alignment:.topLeading) {'
assert text.count(needle) == 1
text = text.replace(needle, '''                .overlay(alignment: .bottomLeading) {
                    if ProcessInfo.processInfo.environment["V78_LIVE"] == "1" {
                        VStack {
                            Text(V78ContinuousAudit.shared.phase).accessibilityIdentifier("v78.live.phase")
                            Text(String(appRouter.selectedTab.rawValue)).accessibilityIdentifier("v78.live.tab")
                        }.font(.system(size: 1)).frame(width: 1, height: 1).clipped().allowsHitTesting(false)
                    }
                }
''' + needle)
needle = '                        await authState.bootstrap()'
assert text.count(needle) == 1
text = text.replace(needle, needle + '''
                        if ProcessInfo.processInfo.environment["V78_LIVE"] == "1" {
                            do { try await V78ContinuousAudit.shared.run(modelContainer) }
                            catch {
                                V78ContinuousAudit.shared.phase = "failed"
                                try? String(describing: error).write(to: TabPerformanceFixture.root.appendingPathComponent("v78-live-error.txt"), atomically: true, encoding: .utf8)
                                throw error
                            }
                            return
                        }''')
needle = '                        try TabPerformanceFixture.applyPageState()'
assert text.count(needle) == 1
text = text.replace(needle, needle + '''
                        if ProcessInfo.processInfo.environment["V78_PREPARE_ONLY"] == "1" {
                            try V78MixedReadAudit.freezeBusiness(modelContainer)
                        }''')
app.write_text(text)

p = source / 'CuePhys/Data/Services/TrainingWriteAdmission.swift'
text = p.read_text(); assert 'V78WriteTiming' not in text
assert text.count('try body()') == 2
p.write_text(text.replace('try body()', 'try V78WriteTiming.body { try body() }'))
for name in ['V78ContinuousAudit.swift', 'V78MixedReadAudit.swift', 'V78SQLiteAudit.swift']:
    shutil.copy2(task/'harness'/name, source/'CuePhys/App'/name)
shutil.copy2(task/'harness/V78ContinuousUITests.swift', source/'CuePhysUITests/V78ContinuousUITests.swift')
print(source)
