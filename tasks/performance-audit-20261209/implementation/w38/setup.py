from pathlib import Path
import sys
d=Path(__file__).resolve().parent
src=Path(sys.argv[1])
s=(src/'LampMotion.swift').read_text()
def sub(a,b,y):
 global s
 x=s.index(a)
 z=s.index(b,x)
 s=s[:x]+y+s[z:]
sub('// Isolated diagnostic','private func bits32','// Isolated W38 diagnostic.\n'+(d/'Surface.swift').read_text()+'\n'+(d/'projection.swift').read_text()+'\n')
sub('    private var layerIDs','    @MainActor weak var view:', '''    private var targetScene:ObjectIdentifier?
    private var target38:ObjectIdentifier?
    @MainActor private func setTrace(_ v:Host38,_ value:Bool){
        guardLock.lock()
        targetScene=value ? v.scene.map(ObjectIdentifier.init) : nil
        target38=value ? ObjectIdentifier(v.core.renderer) : nil
        guardLock.unlock()
        v.trace=value
    }
''')
s=s.replace('let tracked = targetScene == ObjectIdentifier(scene)','let tracked = targetScene == ObjectIdentifier(scene) && target38==ObjectIdentifier(renderer)')
s=s.replace('func applies(_ v: SCNView)','func applies(_ v: Host38)').replace('weak var view: SCNView?', 'weak var view: Host38?')
sub('    func observe37(', '    @MainActor func start(','')
sub('        guard let metalView=v.layer as?', '        running=true','''        guard let metalView=v.layer as? CAMetalLayer, metal.count==1,
              metalView.device === dev,metalView.pixelFormat == .bgra8Unorm_srgb else {finish("surface invalid");return}
''')
s=s.replace('        armNumber=n','        armNumber=n\n        setTrace(v,true)')
s=s.replace('row["surface37"]=view?.layer === surface37','row["surface38"]=view?.core.renderer.scene === s\n        if let v=view {check38(v,n,name)}')
s=s.replace('                self.save("phase"', '                self.setTrace(v,false)\n                self.save("phase"')
s=s.replace('if n==1 { self.finish("complete") }','if n==1 {compare38(v);self.finish("complete") }')
sub('        surface37?.setActive37(false)','        save("motion")','        if let v=view {setTrace(v,false)}\n')
(d/'LampMotion.swift').write_text(s)
r=(src/'probe.py').read_text().split("patch(view,'private final class LayoutAwareSceneView")[0]
r+=r"""
# Adapt only the isolated copy, keep the native SCNView overlay.
for path in (scene,close):
    p=src/path
    p.write_text(p.read_text().replace('SCNView','Host38'))
v=(src/view).read_text()
lines=[]
shared=False
for line in v.splitlines(keepends=True):
    if 'private final class LayoutAwareSceneView' in line:shared=True
    if 'SCNView' in line and not line.strip().startswith('//') and 'mergedOverlay' not in line:
        plane='in renderer: SCNView' in line or 'var editingRenderer:' in line or (shared and 'in view: SCNView' in line)
        line=line.replace('SCNView','Plane38' if plane else 'Host38')
    lines.append(line)
(src/view).write_text(''.join(lines))
patch(view,'            displayLinkCallbackCount += 1','''            displayLinkCallbackCount += 1
            defer {
                if let host=scnView, host.isPlaying {host.issue38(link.targetTimestamp)}
            }''')
"""
(d/'probe.py').write_text(r)
with (d/'probe.py').open('a') as patchFile:
    patchFile.write("""
patch(view,'    static func world(at point: CGPoint, in renderer: Plane38','    @MainActor static func world(at point: CGPoint, in renderer: Plane38')
patch(scene,'    func lockCueBallScreenAnchor(', '    @MainActor func lockCueBallScreenAnchor(')
patch(view,'let displayed = mergedOverlay ?? view','let displayed:Plane38 = (mergedOverlay as Plane38?) ?? view')
""")
