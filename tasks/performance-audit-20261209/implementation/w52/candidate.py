"""Build the probe-free delta on the existing W51 integration (including the host scale correction)."""
from trace52 import *
import tempfile,subprocess
sys.path.insert(0,str(base.parent/'w50'))
from patch import view,vm,diff
from route import route
from handoff import handoff
from equal import equal
target=sys.argv[1]
assert target in ('b','c')
patch=prior/'integration.patch'
paths=[r[6:]for r in patch.read_text().splitlines()if r.startswith('+++ b/')]
with tempfile.TemporaryDirectory()as work:
    work=Path(work)
    original={k:Path(k).read_text()for k in paths}
    for path in paths:
        dest=work/path
        dest.parent.mkdir(parents=True,exist_ok=True)
        dest.write_text(original[path])
    subprocess.run(['/usr/bin/patch','-s','-p1','-f','-i',str(patch)],cwd=work,check=True)
    v,m=handoff((work/view).read_text(),route((work/vm).read_text()))
    if target=='c':m=equal(m)
    (work/view).write_text(v)
    (work/vm).write_text(m)
    assert all(k not in v+m for k in ['Follow51','Handoff51','counts52','flip52','FollowLayer51'])
    subprocess.run(['xcrun','swiftc','-frontend','-parse',view,vm],cwd=work,check=True)
    file=base/('candidate-'+target+'.patch')
    file.write_text(''.join(diff(original[k],(work/k).read_text(),k)for k in paths))
    subprocess.run(['git','apply','--check',file],check=True)
    print(target,sha(file))
