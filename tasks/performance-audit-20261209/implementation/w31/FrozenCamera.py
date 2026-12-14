"""Generate only the new camera snapshot arm of the controlled resource probe."""
from pathlib import Path
import sys
base=Path(__file__).with_name('DrawableWindow.swift').read_text()
src=base.replace('[(true,24),(false,24),(false,48),(true,48)]','[(false,24),(false,48)]')
src=src.replace('    probe.inside=inside;probe.delay=delay;probe.pool=Pool(dev)','''    probe.inside=inside;probe.delay=delay;probe.pool=Pool(dev)
    // This probe has a static table, a camera under the scene root, no
    // animations, and no other pending state. Preserve the pre-wait view only.
    let frozen = SCNNode()
    SCNTransaction.begin()
    SCNTransaction.disableActions = true
    frozen.camera = camera.camera?.copy() as? SCNCamera
    frozen.simdTransform = camera.simdWorldTransform
    SCNTransaction.commit()
    renderer.pointOfView = frozen
    precondition(renderer.pointOfView === frozen)
''')
src=src.replace('    probe.pool=nil;render()', '''    precondition(camera.simdTransform == shifted)
    renderer.pointOfView = camera
    probe.pool=nil;render()''')
src=src.replace('    precondition(probe.wait > Double(delay)-2 && settled==new && (current==new || current==old))','''    precondition(probe.wait > Double(delay)-2 && settled == new && current == old)
    precondition(current == "93e5292dff335f9f9603b1cf2563cc30a5b67fca41b0e322604e5b36858e6429")
    precondition(settled == "07a0c9f882b7f91e79e5f21589a977dd0d44781274e8b643a9b906544475403c")
    precondition(seen == home.columns.3.x && done-start < probe.wait)''')
Path(sys.argv[1]).write_text(src)
