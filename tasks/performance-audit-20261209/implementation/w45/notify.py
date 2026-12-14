"""Mac Combine check for the isolated notification change only. No SceneKit renderer or page."""
import sys,json,hashlib,subprocess
from pathlib import Path
h=Path(__file__).resolve().parent
ev,out=map(Path,sys.argv[1:])
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
frozen=json.loads((ev/'before.json').read_bytes())
def source(p):
    assert sha(Path(p))==frozen[p]['sha256']
    return Path(p).read_text()
snapshot=source('CuePhys/Core/Components/BTAimCloseupHUD.swift')
fields='struct AimCloseupSnapshot: Equatable {'+snapshot.split('struct AimCloseupSnapshot: Equatable {')[1].split('    func applyingSceneGuides')[0]+'}\n'
segment='struct AimCloseupSegment:'+snapshot.split('struct AimCloseupSegment:')[1].split('}')[0]+'}\n'
patch=h/'candidate.patch'
assert sha(patch)==sha(ev/'candidate.patch')
original,=[r[1:]for r in patch.read_text().splitlines()if r.startswith('-    @Published')]
candidate='\n'.join(r[1:]for r in patch.read_text().splitlines()if r.startswith('+ ') )
assert original in source('CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift')
assert candidate.replace('closeupSnapshot','isolatedSnapshot45').replace('private(set)','private').split('    // Keep')[1].split('\n',1)[1] in '\n'.join(r[1:]for r in (h/'probe.patch').read_text().splitlines()if r.startswith('+ '))
code=(h/'notify.swift.in').read_text().replace('/*snapshot*/',fields+segment).replace('/*control*/',original).replace('/*isolated*/',candidate)
file=out/'notify.swift'
file.write_text(code)
subprocess.run(['swiftc','-O',str(file),'-o',str(out/'notify')],check=True)
result=json.loads(subprocess.check_output([str(out/'notify')]))
result.update(patch=sha(patch),test=sha(h/'notify.swift.in'),generated=sha(file))
(h/'notify.json').write_text(json.dumps(result,indent=1)+'\n')
print(result)
