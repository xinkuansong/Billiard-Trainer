import os, sys, json, pathlib, subprocess, hashlib
R = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(R/'scripts')); import mac_mini_queue as q
previous = json.loads((R/'tasks/replay-lifecycle-20261130/run.json').read_text())
old = pathlib.Path(previous['source'])
W, E = pathlib.Path(os.environ['QIUJI_TEST_WORK']), pathlib.Path(os.environ['QIUJI_TEST_EVIDENCE'])
S = W/'source'; S.mkdir()
before = q.working_files(old, q.ROOTS)
for rel in before:
    target = S/rel; target.parent.mkdir(parents=True, exist_ok=True); q.copy_file(old/rel, target)
assert before == q.working_files(old, q.ROOTS)
changed = ['CuePhys/Core/Training/TrainingCheckpointStore.swift',
 'CuePhysTests/PracticeReplayLifecycleTests.swift','CuePhysTests/OtherPracticeRecoveryTests.swift',
 'CuePhysTests/PositionPracticeRecoveryTests.swift']
for rel in changed:
    (S/rel).unlink(); q.copy_file(R/rel, S/rel)
(S/'CuePhysTests/ReplayLibraryAuditTests.swift').unlink()
q.copy_file(R/'tasks/replay-lifecycle-20261130/ReplayLibraryAuditTests.swift', S/'CuePhysTests/ReplayLibraryAuditTests.swift')
# Preserve the normal entry point for the later complete App build.
base = json.loads((R/'tasks/replay-lifecycle-20261130/run-r3.json').read_text())
manifest = json.loads((pathlib.Path(base['evidence'])/'source-manifest.json').read_text())
app = R/'CuePhys/App/CuePhysApp.swift'
assert hashlib.sha256(app.read_bytes()).hexdigest() == manifest['CuePhys/App/CuePhysApp.swift']['sha256']
q.copy_file(app, E/'NormalCuePhysApp.swift')
subprocess.run(['make','-f','scripts/Makefile','xcodegen'], cwd=S, check=True, stdout=(E/'xcodegen.log').open('w'))
subprocess.run(['git','init','-q'], cwd=S, check=True)
subprocess.run(['git','-c','user.name=Codex','-c','user.email=codex@local','commit','--allow-empty','-qm','Final replay lifecycle candidate'], cwd=S, check=True)
snapshot = q.snapshot(S, W/'bundle', dirty=True, quiescent=True)
v = dict(id=os.environ['QIUJI_TEST_RUN_ID'],work=str(W),evidence=str(E),source=str(S),bundle=str(W/'bundle'),
         snapshot=snapshot['snapshot_id'], parent=previous, changed=changed)
(R/'tasks/replay-lifecycle-20261130/run-r7.json').write_text(json.dumps(previous,indent=2))
(R/'tasks/replay-lifecycle-20261130/final.json').write_text(json.dumps(v,indent=2))
(E/'candidate.json').write_text(json.dumps(v,indent=2))
print(json.dumps(v),flush=True)
