from pathlib import Path
import importlib.util,shutil,json,subprocess
r=Path('/Users/song/projects/13.billiard_trainer'); dest=r/'tmp/viewport-lines-r1-source'
spec=importlib.util.spec_from_file_location('queue',r/'scripts/mac_mini_queue.py');q=importlib.util.module_from_spec(spec);spec.loader.exec_module(q)
old=json.loads((r/'tasks/table-viewport-lines-20261130/source-r1.json').read_text())
assert q.working_files(dest,q.ROOTS)==old['files']
for rel in ['CuePhysTests/TrajectoryRendererTests.swift','CuePhysUITests/TrainingViewMergeUITests.swift']: shutil.copy2(r/rel,dest/rel)
new=q.working_files(dest,q.ROOTS)
changed=[p for p in new if new[p]!=old['files'].get(p)]
assert set(changed)=={'CuePhysTests/TrajectoryRendererTests.swift','CuePhysUITests/TrainingViewMergeUITests.swift'}
(r/'tasks/table-viewport-lines-20261130/source-r2.json').write_text(json.dumps({'baseMainCommit':old['baseMainCommit'],'parentSnapshot':'566f5e004440272ac35293a8dea142d278a8dd2a815b660903a923ce4f6cfd17','changesFromR1':changed,'files':new},indent=2))
subprocess.run(['python3',str(r/'scripts/mac_mini_queue.py'),'snapshot','--repo',str(dest),'--include-dirty','--quiescent','--out',str(r/'tmp/viewport-lines-r2-bundle')],check=True)
