import pathlib, subprocess, os, json, sys
R = pathlib.Path(__file__).resolve().parents[2]
v = json.loads((R/'tasks/replay-lifecycle-20261130/final.json').read_text())
E = pathlib.Path(os.environ['QIUJI_TEST_EVIDENCE'])
W, S = pathlib.Path(v['work']), pathlib.Path(v['source'])
(E/'candidate.json').write_text(json.dumps(v, indent=2))
selectors = ['PracticeReplayRetentionTests','TrainingTemporaryCheckpointTests',
 'SpatialPracticeArchiveTests','SpatialQuizSessionTests','SceneCheckpointRecoveryTests',
 'MultiBallPracticeTests','CustomFormationTests','TrainingReadCommitTests',
 'SceneTrainingPersistenceTests','SceneTrainingLifecycleTests','OtherPracticeRecoveryTests',
 'PositionPracticeRecoveryTests','DailyClearanceStoreTests','SpatialPracticeRecoveryTests',
 'TrainingReadStoreTests','TrainingWriteAdmissionTests']
mode = sys.argv[2] if len(sys.argv) > 2 else 'core'
if mode == 'real': selectors = ['ReplayLibraryAuditTests/testRealPhoneBackup']
elif mode == 'three-year': selectors = ['ReplayLibraryAuditTests/testThreeYearLibrary']
settings = 'CODE_SIGNING_ALLOWED=NO -resultBundlePath '+str(E/'tests.xcresult')
settings += ' '+ ' '.join('-only-testing:CuePhysTests/'+s for s in selectors)
args = ['make','-f','scripts/Makefile','test','TEST_ACTION=test-without-building',
        'BUILD_DIR='+str(W/'build'),'TEST_LOG='+str(E/'test-raw.log'),
        'TEST_JUNIT='+str(E/'tests.xml'),'TEST_DESTINATION=platform=iOS Simulator,id='+sys.argv[1],
        'TEST_CODE_COVERAGE=NO','TEST_BUILD_SETTINGS='+settings]
(E/'test-command.json').write_text(json.dumps(args, indent=2))
with (E/'test.log').open('w') as f: result = subprocess.run(args, cwd=S, stdout=f, stderr=subprocess.STDOUT)
(E/'test-result.json').write_text(json.dumps({'exitCode':result.returncode}))
print('test exit', result.returncode, flush=True)
raise SystemExit(result.returncode)
