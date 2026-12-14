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

patch(view,'private final class LayoutAwareSceneView: SCNView {','''private final class LayoutAwareSceneView: SCNView {
    override class var layerClass: AnyClass {EarlySurface37.self}''')
patch(view,'class FrameDelegate: NSObject, SCNSceneRendererDelegate {','''class FrameDelegate: NSObject, SCNSceneRendererDelegate {
    func renderer(_ renderer:SCNSceneRenderer,updateAtTime time:TimeInterval) {
        LampMotion.shared.update37(renderer)
    }''')
