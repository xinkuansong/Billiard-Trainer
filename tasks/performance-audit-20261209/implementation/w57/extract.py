"""Use the W51 CPU/GPU alignment and unique command-buffer join on the unmodified W57 samples."""
from pathlib import Path
import sys,os,json,subprocess,hashlib,shutil
here=Path(__file__).resolve().parent
w51=here.parent/'w51'
t=Path(sys.argv[1]).resolve()
e=Path((t/'run.txt').read_text().strip())/'evidence'
dst=t/'timing'
dst.mkdir(exist_ok=True)
assert 'Output file saved'in (e/'record.log').read_text()
def run(*args):
    subprocess.run([sys.executable,'-B','-u',*args],check=True)
def digest(f):return hashlib.sha256(f.read_bytes()).hexdigest()
assert json.loads((e/'state.json').read_bytes())['status']=='done'
for name in ['state.json','first.trace']:
    p=dst/name
    if not p.exists():p.symlink_to(e/name)
    assert p.resolve()==e/name
if not (dst/'read.trace').exists():
    subprocess.run(['cp','-cR',str(e/'first.trace'),str(dst/'read.trace')],check=True)
run(w51/'export.py',dst)
run(w51/'export.py',dst,'display-surface-queue','metal-gpu-intervals','metal-command-buffer-completed')
run(w51/'link.py',dst)
run(w51/'display.py',dst)
displayFiles=[p for p in dst.glob('*.xml')if p.stem not in ('time-profile','ca-client-buffer-wait-interval','runloop-events')]
identity={f.name:digest(f)for f in [*displayFiles,e/'state.json',e/'onset.patch',e/'args.json',e/'app.json',w51/'link.py',w51/'display.py',here.parent/'w54/pipeline.py',dst/'joined.json',dst/'display.json']}
if t.name=='gate':identity['gate.patch']=digest(e/'gate.patch')
(dst/'identity.json').write_text(json.dumps(identity,indent=1)+'\n')
