#!/usr/bin/env python3
import sys, os, json, hashlib, subprocess, pathlib, shutil
R=pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0,str(R/'scripts'))
import mac_mini_queue as q
W=pathlib.Path(os.environ['QIUJI_TEST_WORK']); E=pathlib.Path(os.environ['QIUJI_TEST_EVIDENCE']); S=W/'source'
S.mkdir()
before=q.working_files(R,q.ROOTS)
for rel in before:
 d=S/rel;d.parent.mkdir(parents=True,exist_ok=True);q.copy_file(R/rel,d)
assert before==q.working_files(R,q.ROOTS),'source changed while freezing'
(E/'source-manifest.json').write_text(json.dumps(before,indent=2))
keep=['PracticeReplayRetentionTests.swift','PracticeReplayMigrationTests.swift','PracticeReplayLifecycleTests.swift',
'SpatialQuizSessionTests.swift','SpatialPracticeRecoveryTests.swift','SpatialPracticeTests.swift','AngleResultSaveFailureTests.swift','AngleSceneViewPanArbitrationTests.swift',
'MultiBallPracticeTests.swift','CustomFormationTests.swift','CustomFormationRecoveryTests.swift',
'DailyClearanceStoreTests.swift','SceneTrainingRulesTests.swift','TrainingReadCommitTests.swift',
'TrainingReadStoreTests.swift','V36W3RestoreSyncTests.swift','TrainingWriteAdmissionTests.swift','BankPracticeTests.swift','KickPracticeTests.swift',
'KBallPracticeTests.swift','KBallBankTests.swift','DefensePracticeTests.swift','TwoBallPracticeTests.swift','ThreeBallPracticeTests.swift',
'SeparationPracticeTests.swift','AccuracyPracticeTests.swift','OtherPracticeRecoveryTests.swift','PositionPracticeRecoveryTests.swift',
'SpatialQuizTests.swift','TrainingAnswerRepositoryStub.swift']
for p in (S/'CuePhysTests').rglob('*.swift'):
 if p.name not in keep:p.unlink()
# Test-only app: no account observers, credentials or production startup writes.
p=S/'CuePhys/App/CuePhysApp.swift';v=p.read_text();support=v.split('final class CuePhysOrientationDelegate:',1)[1]
p.write_text('import SwiftUI\n@main struct CuePhysApp: App { var body: some Scene { WindowGroup { Text("Replay lifecycle tests") } } }\nfinal class CuePhysOrientationDelegate:'+support)
p=S/'project.yml';v=p.read_text().replace('com.youbilliards.cuephys','com.youbilliards.cuephys.replaytests')
head,tail=v.rsplit('\n  CuePhys:\n',1)
tail=tail.replace('        CuePhysUITests: [test]\n','').replace('        - CuePhysUITests\n','')
p.write_text(head+'\n  CuePhys:\n'+tail)
if '--scale' in sys.argv:
 fixtures=S/'CuePhysTests/ReplayLibraries';fixtures.mkdir()
 archived=R/'output/replay-lifecycle-final-source/source/CuePhysTests/ReplayLibraries'
 if archived.exists():
  original=archived/'lifecycle-three-year.store';real=archived/'lifecycle-real.store'
 else:
  original=R/'output/local-test-runs/bb25b4199a604e39a7b7f3fff9251319/evidence/phone-initial/default.store'
  prior=json.loads((R/'tasks/replay-lifecycle-20261130/run-r1.json').read_text())
  real=pathlib.Path(prior['work'])/'real-single.store'
 for source,name in [(original,'lifecycle-three-year.store'),(real,'lifecycle-real.store')]:
  q.copy_file(source,fixtures/name)
 q.copy_file(R/'tasks/replay-lifecycle-20261130/ReplayLibraryAuditTests.swift',S/'CuePhysTests/ReplayLibraryAuditTests.swift')
 p=S/'project.yml';v=p.read_text();anchor='      - path: CuePhysTests\n        excludes:\n          - "**/.DS_Store"'
 assert anchor in v
 v=v.replace(anchor,anchor+'\n          - ReplayLibraries\n      - path: CuePhysTests/ReplayLibraries\n        type: folder\n        buildPhase: resources')
 p.write_text(v)
# Only the selected unit tests execute. UI target still compiles its normal support.
subprocess.run(['make','-f','scripts/Makefile','xcodegen'],cwd=S,check=True,stdout=(E/'xcodegen.log').open('w'),stderr=subprocess.STDOUT)
subprocess.run(['git','init','-q'],cwd=S,check=True)
subprocess.run(['git','-c','user.name=Codex','-c','user.email=codex@local','commit','--allow-empty','-qm','Private test harness base'],cwd=S,check=True)
manifest=q.snapshot(S,W/'bundle',dirty=True,quiescent=True)
run={'id':os.environ['QIUJI_TEST_RUN_ID'],'work':str(W),'evidence':str(E),'source':str(S),'bundle':str(W/'bundle'),'snapshot':manifest['snapshot_id'],'tests':keep}
(R/'tasks/replay-lifecycle-20261130/run.json').write_text(json.dumps(run,indent=2))
(E/'harness.json').write_text(json.dumps(run,indent=2))
print(json.dumps(run))
