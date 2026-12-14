"""Install diagnostic benchmark only into this task's isolated native host."""
from pathlib import Path
import json
import shutil

root = Path(__file__).resolve().parents[3]
harness = root / 'tasks/startup-performance-v78/harness'
run = json.loads((harness.parent / 'run.json').read_text())
source = Path(run['work']) / 'native-source'
app = source / 'CuePhys/App/CuePhysApp.swift'
text = app.read_text()
needle = '                        try await TabPerformanceFixture.install(in: modelContainer)'
assert text.count(needle) == 1 and 'V78ReadBenchmark.run' not in text
text = text.replace(needle, '''                        if ProcessInfo.processInfo.environment["V78_READ_BENCHMARK"] == "1" {
                            try await V78ReadBenchmark.run(modelContainer)
                            v76Ready = true
                            return
                        }
''' + needle)
app.write_text(text)
shutil.copy2(harness / 'V78ReadBenchmark.swift', source / 'CuePhys/App/V78ReadBenchmark.swift')
shutil.copy2(harness / 'V78ReadBenchmarkTests.swift', source / 'CuePhysUITests/V78ReadBenchmarkTests.swift')
