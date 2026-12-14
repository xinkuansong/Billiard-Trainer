"""Compile the W3 input builder and ghost template into the isolated media test."""
import hashlib
import sys, os
from pathlib import Path

src,e = map(Path,sys.argv[1:])
root = Path(__file__).resolve().parent
test = src/'CuePhysTests/V028AimingTests.swift'
if not test.is_file() or test.is_symlink():
    raise ValueError(test)
builder = (root/'V028DistanceTests.swift').read_text().split('private func reachable(')[0]
template = (src/'CuePhysTests/FeelAimingVideoCaptureTests.swift').read_text()
ghost = template[template.index('    private func installOverlapGhost'):template.index('    func testOverlapAimingKeyframe')]
ghost = ghost.replace('_ c: Capture','_ c: Ghost').replace('let ghost = try','let radius = BallPhysics.radius\n        let ghost = try')
swift = (root/'V028CaptureTests.swift').read_text()
if os.getenv('V028_EDITION') == 'w6':
    swift += '\n' + (root/'PerspectiveLesson.swift').read_text()
if 'footprintNode' not in ghost or swift.count('// INSERT GHOST')!=1:
    raise ValueError('ghost template changed')
if os.getenv('V028_EDITION') == 'ghosts':
    swift = (root/'GhostComparison.swift').read_text()
test.write_text(builder+'\n'+swift.replace('// INSERT GHOST',ghost))
(e/'compiled.swift').write_bytes(test.read_bytes())
def sha(path):
    with path.open('rb') as f:
        return hashlib.file_digest(f,'sha256').hexdigest()
with (e/'sources.sha256').open('w') as out:
    for directory in ('CuePhys','CuePhysTests','CuePhysLiveActivity','CuePhys.xcodeproj','Config','Packages'):
        for p in sorted((src/directory).rglob('*')):
            if p.is_file():
                print(sha(p),p.relative_to(src),sep='  ',file=out)
    for p in [root/'run-w5.sh',root/'prepare_capture.py',e/'replay.json',e/'timeline.json']:
        print(sha(p),p.name,sep='  ',file=out)
