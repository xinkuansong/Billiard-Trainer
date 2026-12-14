from pathlib import Path
import json,shutil,hashlib
ROOT=Path(__file__).resolve().parents[3]; r=ROOT/'tasks/startup-performance-v78'; run=json.loads((r/'run.json').read_text()); source=Path(run['work'])/'native-source'
p=source/'CuePhys/Data/Services/TrainingReadStore.swift';s=p.read_text();assert 'V78QueryProbe' not in s
before=hashlib.sha256(s.encode()).hexdigest()
for method in ['fetchCount','fetchIdentifiers','fetch']:s=s.replace('context.'+method+'(', 'V78QueryProbe.'+method+'(context, ')
p.write_text(s)
for name in ['V78QueryProbe.swift','V78SQLiteAudit.swift','V78RestoreAudit.swift','V78MixedReadAudit.swift']:shutil.copy2(r/'harness'/name,source/'CuePhys/App'/name)
(Path(run['evidence'])/'w4-query-probe-source.json').write_text(json.dumps({'path':str(p),'before':before,'after':hashlib.sha256(s.encode()).hexdigest(),'scope':'read store SwiftData API call/returned row counters; not SQL scan counts'},indent=2))

p=source/'CuePhys/App/CuePhysApp.swift';s=p.read_text()
a='try await V78MixedReadAudit.run(modelContainer)';assert s.count(a)==1
s=s.replace(a,'if ProcessInfo.processInfo.environment["V78_PREPARE_ONLY"] != "1" { '+a+' }')
s=s.replace('if ProcessInfo.processInfo.environment["V78_RESTORE_AUDIT"] == "1"', 'if ProcessInfo.processInfo.environment["V78_PREPARE_ONLY"] != "1" && ProcessInfo.processInfo.environment["V78_RESTORE_AUDIT"] == "1"')
s=s.replace('v76Ready && scenePhase == .active', 'v76Ready && ProcessInfo.processInfo.environment["V78_PREPARE_ONLY"] != "1" && scenePhase == .active').replace('v76Ready && newPhase == .active', 'v76Ready && ProcessInfo.processInfo.environment["V78_PREPARE_ONLY"] != "1" && newPhase == .active').replace('ready && scenePhase == .active', 'ready && ProcessInfo.processInfo.environment["V78_PREPARE_ONLY"] != "1" && scenePhase == .active')
p.write_text(s)
shutil.copy2(r/'harness/V78ScaleReadTests.swift',source/'CuePhysUITests/V78ScaleReadTests.swift')
