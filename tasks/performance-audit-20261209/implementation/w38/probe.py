def mark(rel,names):
    s=(src/rel).read_text()
    for name in names.split():
        token='func '+name+'('
        assert s.count(token)==1,(rel,name,s.count(token))
        index=s.index('{',s.index(token))+1
        s=s[:index]+'\n        let watch36=Mark36(); defer {watch36.end("'+name+'")}'+s[index:]
    (src/rel).write_text(s)
mark(view,'renderUpdate updateUIView updateFramePacing updateContentActivity requestInteractiveFrames updateViewport updateDiagramAnnotations presentEntryIfReady updateFPSReadout')
mark(vm,'nudgeP01TableFreeAim updatePocketHighlights requestLiveTrajectoryPreview drawFreeAimPreviewLine refreshFreeAimDirectionLine refreshFreeAimOverlay refreshFreeAimPrediction updatePreviewOpacity scheduleLiveTrajectoryPreview launchSolveIfIdle drawTrajectory clearTrajectory presentTargetCue applySolvedShot updateCueStickAiming')
mark(scene,'updateCueStick applyTableStyle applyClothColor applyBallStickerStyle installReferenceRoom setFreeAimPreviewLine setIdealObjectLine')
mark(rig,'p01Input applyP01Pose syncP01Selection followP01TableAim')
patch(rig,'    func update(deltaTime: Float) {','    func update(deltaTime: Float) {\n        let watch36=Mark36(); defer {watch36.end("rigUpdate")}')
def section(rel,line,name):
    assert (src/rel).read_text().count(line)==1,(line,(src/rel).read_text().count(line))
    patch(rel,line,'let watch36'+name+'=Mark36()\n        '+line+'\n        watch36'+name+'.end("'+name+'")')
section(view,'(scene as? AngleTrainingScene)?.closeupRenderUpdates.requestUpdate()','didRequest')
section(view,'SCNTransaction.lock()','didLock')
patch(view,'        SCNTransaction.unlock()','        SCNTransaction.unlock()\n        watch36scene.end("didScene")')
patch(view,'        var animated = scene.rootNode.hasActions','        let watch36scene=Mark36()\n        var animated = scene.rootNode.hasActions')
section(view,'if scnView.isPlaying != active { scnView.isPlaying = active }','playing')
section(rig,'if cameraNode.simdTransform != transform { cameraNode.simdTransform = transform }','matrix')
patch(scene,'cameraRig?.twoViewTableSightlinesClear = { [weak self] eye, points in','cameraRig?.twoViewTableSightlinesClear = { [weak self] eye, points in\n            let watch36=Mark36();defer{watch36.end("sight")}')
patch(close,'            let callbacks = Array(self.observers.values)','            let watch36=Mark36();defer{watch36.end("loupe")}\n            let callbacks = Array(self.observers.values)')
patch(vm,'                let delivery = CACurrentMediaTime()','''                let delivery = CACurrentMediaTime()
                let watch36=Mark36();defer{watch36.end("delivery")}
                LampMotion.shared.log(["k":"solve","t":queuedAt,"start":solveStart,"end":solveEnd,"received":delivery,"gen":gen,"current":self.predictGeneration])''')
patch(rig,"camera?.usesOrthographicProjection = false\n        SCNTransaction.commit()\n    }\n    /// Freeze", """camera?.usesOrthographicProjection = false
        let commit36=Mark36()
        SCNTransaction.commit()
        commit36.end("cameraCommit")
    }
    /// Freeze""")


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

patch(view,'    static func world(at point: CGPoint, in renderer: Plane38','    @MainActor static func world(at point: CGPoint, in renderer: Plane38')
patch(scene,'    func lockCueBallScreenAnchor(', '    @MainActor func lockCueBallScreenAnchor(')
patch(view,'let displayed = mergedOverlay ?? view','let displayed:Plane38 = (mergedOverlay as Plane38?) ?? view')
