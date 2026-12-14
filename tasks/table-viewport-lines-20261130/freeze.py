from pathlib import Path
import importlib.util, shutil, subprocess, json
repo=Path('/Users/song/projects/13.billiard_trainer')
spec=importlib.util.spec_from_file_location('queue',repo/'scripts/mac_mini_queue.py'); q=importlib.util.module_from_spec(spec); spec.loader.exec_module(q)
dest=repo/'tmp/viewport-lines-r1-source'; dest.mkdir(exist_ok=False)
head=subprocess.check_output(['git','rev-parse','HEAD'],cwd=repo,text=True).strip()
for attempt in range(3):
    before=q.working_files(repo,q.ROOTS)
    for rel in before:
        target=dest/rel; target.parent.mkdir(parents=True,exist_ok=True); shutil.copy2(repo/rel,target)
    after=q.working_files(repo,q.ROOTS)
    copied=q.working_files(dest,q.ROOTS)
    if before==after==copied: break
    for rel in copied.keys()-after.keys(): (dest/rel).unlink()
else: raise RuntimeError('Source kept changing; no snapshot published')
(repo/'tasks/table-viewport-lines-20261130/source-r1.json').write_text(json.dumps({'baseMainCommit':head,'files':after},indent=2))
subprocess.run(['git','init','-q',str(dest)],check=True)
subprocess.run(['git','-C',str(dest),'-c','user.name=Codex','-c','user.email=codex@local','commit','--allow-empty','-qm','Private test snapshot anchor; source fingerprint in task evidence'],check=True)
subprocess.run(['python3',str(repo/'scripts/mac_mini_queue.py'),'snapshot','--repo',str(dest),'--include-dirty','--quiescent','--out',str(repo/'tmp/viewport-lines-r1-bundle')],check=True)
print('Frozen files:',len(after))
