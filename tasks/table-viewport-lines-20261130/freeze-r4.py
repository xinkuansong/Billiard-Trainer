from pathlib import Path
import importlib.util,shutil,json,subprocess
r=Path('/Users/song/projects/13.billiard_trainer'); dest=r/'tmp/viewport-lines-r1-source'
spec=importlib.util.spec_from_file_location('queue',r/'scripts/mac_mini_queue.py');q=importlib.util.module_from_spec(spec);spec.loader.exec_module(q)
old=json.loads((r/'tasks/table-viewport-lines-20261130/source-r3.json').read_text())
assert q.working_files(dest,q.ROOTS)==old['files']
for rel in ['CuePhysUITests/TrainingViewMergeUITests.swift']: shutil.copy2(r/rel,dest/rel)
new=q.working_files(dest,q.ROOTS)
changed=[p for p in new if new[p]!=old['files'].get(p)]
assert set(changed)=={'CuePhysUITests/TrainingViewMergeUITests.swift'}
(r/'tasks/table-viewport-lines-20261130/source-r4.json').write_text(json.dumps({'baseMainCommit':old['baseMainCommit'],'parentSnapshot':'11720d4ff66dc52286bc12de7a22e63406ce248b95a02cf6ccc3d0bcaef6fd11','changesFromR3':changed,'files':new},indent=2))
subprocess.run(['python3',str(r/'scripts/mac_mini_queue.py'),'snapshot','--repo',str(dest),'--include-dirty','--quiescent','--out',str(r/'tmp/viewport-lines-r4-bundle')],check=True)
