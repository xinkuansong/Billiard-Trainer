"""Verify the two incremental edits against the uninstrumented combination, without rebuilding."""
from pathlib import Path
import hashlib,subprocess,sys,json,tempfile,shutil
h=Path(__file__).resolve().parent
t=Path(sys.argv[1])
e=Path((t/'run.txt').read_text().strip())/'evidence'
read=lambda p:json.loads(p.read_bytes())
digest=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
before=read(e/'before.json')
existing=[h.parent/'w52/candidate-c.patch',h.parent/'w54/core-on-w52c.patch']
split=[h/'page.patch',h/'surface.patch']
paths=[x[6:] for x in existing[0].read_text().splitlines()if x.startswith('+++ b/')]
assert len(paths)==len(set(paths))==6
assert all(digest(p)==digest(e/p.name)for p in split)
assert all(digest(Path(x))==before[x]['sha256']for x in paths)
def apply(patches):
    with tempfile.TemporaryDirectory(dir=t)as name:
        d=Path(name)
        for f in paths:
            (d/f).parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(f,d/f)
        for p in patches:subprocess.run(['git','apply','--no-index',p],cwd=d,check=True)
        assert sorted(str(p.relative_to(d))for p in d.rglob('*')if p.is_file())==sorted(paths)
        return {x:digest(d/x) for x in paths}
joined=apply(existing)
assert apply(split)==joined and apply(split[::-1])==joined
frozen={str(p):digest(p)for p in [*existing,*split,e/'diagnostic.patch',e/'before.json',e/'delta.json',e/'w61-build.py']}
out=dict(patches=frozen,base={x:before[x]['sha256'] for x in paths},combined=joined,alone={p.stem:apply([p])for p in split})
(h/'identity.json').write_text(json.dumps(out,indent=1)+'\n')
print('Both patch orders reconstruct the uninstrumented W54 core candidate, 6 file digests verified')
