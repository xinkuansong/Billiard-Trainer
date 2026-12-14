from pathlib import Path
import json,subprocess,shutil,os,hashlib,time,threading,argparse
root=Path(__file__).resolve().parents[3]
r=json.loads((root/'tasks/user-notices-v77/run.json').read_text());work=Path(r['work']);source=Path(r['source'])
p=argparse.ArgumentParser();p.add_argument('stage');p.add_argument('--full-tests',action='store_true');a=p.parse_args()
e=Path(r['evidence'])/a.stage;e.mkdir(exist_ok=False)
assert shutil.disk_usage(work).free>4*1024**3
for rel in ['CuePhys','CuePhysTests','CuePhysUITests']:
 for f in (root/rel).rglob('*.swift'):
  target=source/f.relative_to(root);target.parent.mkdir(parents=True,exist_ok=True)
  if not target.exists() or target.read_bytes()!=f.read_bytes():shutil.copy2(f,target)
(source/'CuePhys/Features/History/Views/TrainingHistoryAvailabilityView.swift').unlink(missing_ok=True)
# The isolated harness shares production Swift logic, uses a separate bundle/data/keychain,
# an in-memory host store, and an unreachable backend. No fixture code is shipped.
text=(root/'project.yml').read_text().replace('com.youbilliards.cuephys','com.youbilliards.cuephys.v77test')
if not a.full_tests:
 start=text.index('    sources:',text.index('  CuePhysTests:'))
 end=text.index('    settings:',start)
 tests=['UserNoticePolicyTests','SpatialQuizSessionTests','TrainingReadCacheTests',
        'TrainingHistoryReadTests','TrainingAnalyticsReadTests','TrainingReadCommitTests','PracticeRecoveryTests']
 text=text[:start]+'    sources:\n'+''.join('      - path: CuePhysTests/'+t+'.swift\n' for t in tests)+text[end:]
start=text.index('    sources:',text.index('  CuePhysUITests:'))
end=text.index('    settings:',start)
text=text[:start]+'''    sources:
      - path: CuePhysUITests/UserNoticeUITests.swift
      - path: CuePhysUITests/Helpers/XCUIApplication+Extensions.swift
'''+text[end:]
text=text.replace('schemes:\n','''schemes:
  CuePhysNoticeTests:
    build:
      targets:
        CuePhys: all
        CuePhysTests: [test]
        CuePhysUITests: [test]
    test:
      config: Debug
      commandLineArguments:
        "-v50.inMemoryStore": true
        "-hasCompletedOnboarding": true
        "YES": true
      targets:
        - CuePhysTests
        - CuePhysUITests
''')
(source/'project.yml').write_text(text)
# Fault injection is present only in the isolated build. The shipped app has no
# fixture branch and the test bundle never opens the user's production store.
fixture=root/'tasks/user-notices-v77/fixtures/NoticeFixture.swift'
if fixture.exists():
 shutil.copy2(fixture,source/'CuePhys/App/NoticeFixture.swift')
 p=source/'CuePhys/App/CuePhysApp.swift';s=p.read_text()
 anchor='        modelContainer.mainContext.autosaveEnabled = false'
 assert s.count(anchor)==1
 s=s.replace(anchor,anchor+'\n        NoticeFixture.install(in: modelContainer)')
 p.write_text(s)
p=source/'Config/Debug.xcconfig';s=p.read_text();s=s.replace('https:/$()/api.cuephys.com','http:/$()/127.0.0.1:9');p.write_text(s)
with (e/'xcodegen.log').open('w') as f:subprocess.run(['xcodegen','generate'],cwd=source,stdout=f,stderr=subprocess.STDOUT,check=True)
manifest={str(f.relative_to(source)):hashlib.sha256(f.read_bytes()).hexdigest() for f in (source/'CuePhys').rglob('*.swift')}
(e/'source.json').write_text(json.dumps(manifest,indent=2))
cmd=['xcodebuild','-project',str(source/'CuePhys.xcodeproj'),'-scheme','CuePhysNoticeTests','-configuration','Debug','-derivedDataPath',str(work/'DerivedData'),'-destination','generic/platform=iOS Simulator','-parallel-testing-enabled','NO','-enableCodeCoverage','NO','CODE_SIGNING_ALLOWED=NO','COMPILER_INDEX_STORE_ENABLE=NO','ARCHS=arm64','ONLY_ACTIVE_ARCH=YES','build-for-testing']
(e/'command.json').write_text(json.dumps(cmd))
with (e/'build.log').open('w') as f:
 proc=subprocess.Popen(cmd,cwd=source,stdout=f,stderr=subprocess.STDOUT)
 while proc.poll() is None:
  if shutil.disk_usage(work).free<2*1024**3:proc.terminate();raise RuntimeError('disk safety floor')
  time.sleep(1)
assert proc.returncode==0,f'Build failed; see {e}/build.log'
print('BUILD PASSED',e,flush=True)
