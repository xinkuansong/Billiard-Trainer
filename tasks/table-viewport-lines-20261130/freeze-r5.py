from pathlib import Path
import importlib.util,hashlib,json,subprocess,difflib
r=Path('/Users/song/projects/13.billiard_trainer');t=r/'tasks/table-viewport-lines-20261130';dest=r/'tmp/viewport-lines-r1-source'
spec=importlib.util.spec_from_file_location('queue',r/'scripts/mac_mini_queue.py');q=importlib.util.module_from_spec(spec);spec.loader.exec_module(q)
old=json.loads((t/'source-r4.json').read_text());assert q.working_files(dest,q.ROOTS)==old['files']
rel='CuePhys/Core/Components/BTTeachingTablePage.swift';s=(t/'r2-BTTeachingTablePage.swift').read_text()
assert hashlib.sha256(s.encode()).hexdigest()==json.loads((t/'source-r2.json').read_text())['files'][rel]['sha256']
s=s.replace('        .onChange(of: tablePreferences.revision) { _, _ in applyPagePreferences() }','''        .onChange(of: tablePreferences.revision) { _, _ in applyPagePreferences() }
        // Training callbacks restore the semantic 2D mode without a window orientation.
        // Resolve that mode again after publication, including a 3D -> 2D return.
        .onChange(of: vm.cameraMode) { _, _ in updateProjection() }''',1)
s=s.replace('''        vm.cameraMode = portrait ? .topDown2DRotated : .topDown2D
        vm.scene.setCameraMode(vm.cameraMode, animated: false)''','''        let mode: AngleTrainingScene.CameraMode = portrait ? .topDown2DRotated : .topDown2D
        if vm.cameraMode != mode { vm.cameraMode = mode }
        vm.scene.setCameraMode(mode, animated: false)''',1)
assert '.onChange(of: vm.cameraMode)' in s and 'ghostBallChoices' not in s
(dest/rel).write_text(s)
new=q.working_files(dest,q.ROOTS);changed=[p for p in new if new[p]!=old['files'].get(p)];assert changed==[rel]
(t/'source-r5.json').write_text(json.dumps({'baseMainCommit':old['baseMainCommit'],'parentSnapshot':'02c974ca5c2dd260f1bdba4c16459457ee56ed7a5e50ea9b52bb23243e5bb72a','changesFromR4':changed,'reason':'Remove inadvertently copied concurrent ghost-style UI; replay only owned patch onto SHA-verified r2 file','files':new},indent=2))
(t/'implementation.diff').write_text(''.join(''.join(difflib.unified_diff((t/'before'/p).read_text().splitlines(True),(dest/p).read_text().splitlines(True),fromfile='before/'+p,tofile='after/'+p)) for p in json.loads((t/'before-sha256.json').read_text())))
subprocess.run(['python3',str(r/'scripts/mac_mini_queue.py'),'snapshot','--repo',str(dest),'--include-dirty','--quiescent','--out',str(r/'tmp/viewport-lines-r5-bundle')],check=True)
