"""Record immutable inputs and outputs only. Lifecycle and installation status are separate."""
from trace52 import *
output=Path(sys.argv[1])
src=Path(sys.argv[2])/'evidence'
info={'parent':{'W50':sha(src/'integration.patch'),'W51':sha(prior/'result.json'),'follow':sha(prior/'Follow.swift.in')},'runs':{}}
for key in ('trial','handoff','equal'):
    folder=output/key
    managed=Path((folder/'run.txt').read_text().strip())
    ev=managed/'evidence'
    status=read(managed/'run.json')
    assert all(sha(ev/k)==status['evidence_sha256'][k]for k in ('args.json','before.json','route.patch','Follow.swift.in','measurement.patch'))
    assert sha(ev/'route.patch')==sha(base/'route.patch')
    assert sha(ev/'Follow.swift.in')==info['parent']['follow']
    if key=='equal':assert sha(ev/'equal.patch')==sha(base/'equal.patch')
    if key!='trial':assert sha(ev/'handoff.patch')==sha(base/'handoff.patch')
    inputs=read(ev/'before.json')
    old=read(src/'before.json')
    paths=[x for x in set(old)|set(inputs) if x.startswith(('CuePhys/','CuePhys.xcodeproj/','Packages/'))]
    assert all(inputs.get(x)==old.get(x) for x in paths)
    d=folder/'direct'
    pid=read(d/'state.json')['pid']
    info['runs'][key]={'build':read(folder/'summary.json'),'run':managed.name,'appInputs':len(paths),'pid':pid,
        'raw':{p.name:sha(p)for p in sorted(d.iterdir()) if p.suffix in ('.xml','.json')},'probe':sha(ev/'measurement.patch')}
(base/'identity.json').write_text(json.dumps(info,indent=1))
