#!/usr/bin/env python3
"""Freeze W0 without editing production; run through local_test_lifecycle."""
import hashlib, json, os, pathlib, re, shutil, subprocess

ROOT = pathlib.Path(__file__).resolve().parents[3]
WORK = pathlib.Path(os.environ['QIUJI_TEST_WORK'])
EVIDENCE = pathlib.Path(os.environ['QIUJI_TEST_EVIDENCE'])
SOURCE = WORK / 'source'
assert shutil.disk_usage(ROOT).free > 20 * 1024**3
SOURCE.mkdir()
for name in ['CuePhys', 'CuePhysLiveActivity', 'Config', 'Packages', 'scripts']:
    subprocess.run(['/bin/cp', '-cR', str(ROOT/name), str(SOURCE)], check=True)
for name in ['project.yml', '.gitattributes']:
    shutil.copy2(ROOT/name, SOURCE/name)
manifest = {}
for base in ['CuePhys', 'CuePhysLiveActivity', 'Config', 'Packages']:
    for path in sorted((SOURCE/base).rglob('*')):
        if path.is_file() and not path.is_symlink():
            h = hashlib.sha256()
            with path.open('rb') as f:
                for chunk in iter(lambda: f.read(1024*1024), b''): h.update(chunk)
            manifest[str(path.relative_to(SOURCE))] = {'sha256':h.hexdigest(), 'bytes':path.stat().st_size}
(EVIDENCE/'baseline-manifest.json').write_text(json.dumps(manifest,indent=2))
subprocess.run(['/bin/cp','-cR',str(SOURCE),str(WORK/'baseline')],check=True)
(EVIDENCE/'git-status.txt').write_text(subprocess.check_output(['git','status','--short'],cwd=ROOT,text=True))
anchors=[]
for path in (ROOT/'CuePhys').rglob('*.swift'):
    for i,line in enumerate(path.read_text().splitlines(),1):
        if re.search(r'\b(saveTrainingChanges|TrainingReadCommit\.(save|synchronized|publishDerived)|context\.save\()',line):
            anchors.append({'file':str(path.relative_to(ROOT)),'line':i,'text':line.strip()})
(EVIDENCE/'write-anchors.json').write_text(json.dumps(anchors,indent=2))
(ROOT/'tasks/startup-performance-v78/run.json').write_text(json.dumps({
    'runID':os.environ['QIUJI_TEST_RUN_ID'],'work':str(WORK),'evidence':str(EVIDENCE),
    'source':str(SOURCE),'baseline':str(WORK/'baseline')},indent=2))
# Test host only. It never bootstraps credentials, real sync, or production UI.
# Data-path timing is explicitly not an application launch measurement.
app=SOURCE/'CuePhys/App/CuePhysApp.swift'
support=app.read_text().split('final class CuePhysOrientationDelegate:',1)[1]
app.write_text('import SwiftUI\n@main struct CuePhysApp: App { var body: some Scene { WindowGroup { Text("v78 isolated data tests") } } }\nfinal class CuePhysOrientationDelegate:'+support)
yml=SOURCE/'project.yml'
value=yml.read_text().replace('com.youbilliards.cuephys','com.youbilliards.cuephys.v78tests')
value=value.replace('schemes:\n','schemes:\n  V78DataTests:\n    build:\n      targets:\n        CuePhys: all\n        CuePhysTests: [test]\n    test:\n      config: Debug\n      targets:\n        - CuePhysTests\n')
yml.write_text(value)
config=SOURCE/'Config/Debug.xcconfig'
config.write_text(config.read_text().replace('https:/$()/api.cuephys.com','http:/$()/127.0.0.1:9'))
(SOURCE/'CuePhysTests').mkdir()
(SOURCE/'CuePhysUITests').mkdir()
for name in ['TrainingReadCommitTests.swift','TrainingReadStoreTests.swift','V36W3RestoreSyncTests.swift']:
    shutil.copy2(ROOT/'CuePhysTests'/name,SOURCE/'CuePhysTests'/name)
shutil.copy2(pathlib.Path(__file__).parent/'V78BaselineTests.swift',SOURCE/'CuePhysTests/V78BaselineTests.swift')
# Probe counts before mutations, time each fetch, and lock acquisition. No identifiers/payload emitted.
path=SOURCE/'CuePhys/Data/Services/TrainingReadCommit.swift'
value=path.read_text().replace('lock.lock(); defer { lock.unlock() }',
    'let waiting = CFAbsoluteTimeGetCurrent(); lock.lock(); let waited = CFAbsoluteTimeGetCurrent() - waiting; defer { lock.unlock() }; if waited > 0.001 { print("V78_LOCK wait=\\(waited) main=\\(Thread.isMainThread)") }')
value=value.replace('import Foundation','import Foundation\nimport CoreFoundation',1)
value=value.replace('            var undo: [() -> Void] = []', '''            let started = CFAbsoluteTimeGetCurrent()
            let inserted = Dictionary(grouping: context.insertedModelsArray, by: { String(describing: type(of: $0)) }).mapValues(\\.count)
            let changed = Dictionary(grouping: context.changedModelsArray, by: { String(describing: type(of: $0)) }).mapValues(\\.count)
            defer { print("V78_COMMIT affected=\\(affected.count) inserted=\\(inserted) changed=\\(changed) deleted=\\(deleted.count) elapsed=\\(CFAbsoluteTimeGetCurrent()-started) main=\\(Thread.isMainThread)") }
            var undo: [() -> Void] = []''')
value=value.replace('        let entity = key.entity, id = key.id, owner = key.owner',
    '        let queryStart = CFAbsoluteTimeGetCurrent()\n        defer { V78FetchProbe.record(CFAbsoluteTimeGetCurrent()-queryStart) }\n        let entity = key.entity, id = key.id, owner = key.owner')
path.write_text(value)
(SOURCE/'CuePhys/Data/Services/V78FetchProbe.swift').write_text('''import Foundation
enum V78FetchProbe {
    static var count = 0; static var elapsed: Double = 0
    static func record(_ seconds: Double) { count += 1; elapsed += seconds }
    static func reset() { count = 0; elapsed = 0 }
}
''')
with (EVIDENCE/'xcodegen.log').open('w') as log:
    subprocess.run(['make','-f','scripts/Makefile','xcodegen'],cwd=SOURCE,stdout=log,stderr=subprocess.STDOUT,check=True)
print(json.dumps({'source':str(SOURCE),'files':len(manifest),'writeAnchors':len(anchors)}))
