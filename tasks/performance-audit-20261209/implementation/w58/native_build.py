"""Compile only. Use the stock render path and an isolated copy of the verified source."""
from pathlib import Path
import subprocess,sys,os,shutil,json
sys.path.insert(0,'scripts')
import mac_mini_queue as q
here=Path(__file__).resolve().parent
t=Path(sys.argv[1]).resolve()
old=Path((t/'run.txt').read_text().strip())
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
src=work/'native'
assert not (t/'native.txt').exists()
(t/'native.txt').write_text(str(ev.parent)+'\n')
root=Path.cwd()
manifest=json.loads((old/'evidence/before.json').read_bytes())
assert manifest==q.working_files(root,q.ROOTS)
for name,row in manifest.items():
    dest=src/name
    dest.parent.mkdir(exist_ok=True,parents=True)
    q.copy_file(root/name,dest)
    dest.chmod(0o755 if row['executable']else 0o644)
shutil.copy2(here/'native-candidate.patch',ev/'native-candidate.patch')
subprocess.run(['patch','-s','-p1','-f','-i',str(ev/'native-candidate.patch')],cwd=src,check=True)
delta={k:v for k,v in q.working_files(src,q.ROOTS).items() if manifest.get(k)!=v}
assert set(delta)=={'CuePhys/Features/PositionPlay/Views/FreePlayView.swift','CuePhys/Core/Components/PoolBallFace.swift'}
(ev/'delta.json').write_text(json.dumps(delta,indent=1)+'\n')
cmd=[v.replace(str(old/'work/source'),str(src)).replace(str(old/'work'),str(work)) for v in json.loads((old/'evidence/command.json').read_bytes())]
assert cmd[0]=='make' and cmd[3]=='build' and str(src) in cmd[4] and str(old)not in str(cmd)
(ev/'command.json').write_text(json.dumps(cmd,indent=1)+'\n')
with (ev/'build.log').open('w')as log:
    subprocess.run(cmd,cwd=src,stdout=log,stderr=subprocess.STDOUT,check=True)
assert '** BUILD SUCCEEDED **'in (ev/'build.log').read_text()
print('native build OK; no device install or launch')
