"""Experimental changes in a single copied application process; no live source write."""
def apply(s,t,change,gate):
    s+=gate
    s=change(s,'private(set) var interactiveUntil: CFTimeInterval = 0','''private(set) var interactiveUntil: CFTimeInterval = 0
        private var outsideAimUntil:CFTimeInterval = 0''')
    s=change(s,'func requestInteractiveFrames(wakeOnly: Bool = false) {','func requestInteractiveFrames(wakeOnly: Bool = false, aimRenewal:Bool = false) {')
    s=change(s,'interactiveUntil = CACurrentMediaTime() + 0.5','''interactiveUntil = CACurrentMediaTime() + 0.5
            if !aimRenewal { outsideAimUntil=interactiveUntil }''')
    s=change(s,'if releaseCamera { requestInteractiveFrames() }','if releaseCamera { requestInteractiveFrames(aimRenewal:true) }')
    s=change(s,'requestInteractiveFrames(wakeOnly: directP01Pan && p01PanContext != nil && gesture.state != .began)',
        '''requestInteractiveFrames(wakeOnly: directP01Pan && p01PanContext != nil && gesture.state != .began,
                                     aimRenewal:directP01Pan && p01AimPanActive)''')
    s=change(s,'            let terminal = [.ended, .cancelled, .failed].contains(gesture.state)\n            defer {\n                if terminal { panTouchOrigin = nil }',
        '''            let terminal = [.ended, .cancelled, .failed].contains(gesture.state)
            let releasingAim = gesture.state == .ended && p01AimPanActive && !cameraObservationActive &&
                scene.tablePreferencePage == .dailyClearance && cameraMode == .perspective3D &&
                scene.cameraRig?.p01AnchoredTransitions == true && p01PanContext != nil && draggedNode == nil
            ReleaseGate.shared.reset()
            defer {
                if releasingAim, let view=scnView {
                    ReleaseGate.shared.begin(scene,view:view,until:interactiveUntil)
                }
                if terminal { panTouchOrigin = nil }''')
    s=change(s,'            D24.mark("decision",','''            if reasons==256 && active && outsideAimUntil<=tailTime && !gestureActive &&
                !frameDelegate.hasSceneAnimations && ReleaseGate.shared.consume(scnView,until:interactiveUntil) {
                interactiveUntil=outsideAimUntil
                reasons=0
                active=false
            }
            D24.mark("decision",''')
    s=change(s,'        D24.mark("updateUIViewBegin")','''        _ = ReleaseGate.shared.update(uiView,started:true)
        defer {
            if ReleaseGate.shared.update(uiView,started:false) {
                D24.mark("lateRedraw",source:D24.id(scene))
                uiView.setNeedsDisplay()
            }
        }
        D24.mark("updateUIViewBegin")''')
    s=change(s,'            D24.mark(phase+"Node",','''            if n===scene.rootNode && visible {
                ReleaseGate.shared.draw(id,view:D24.id(renderer as AnyObject),generation:t.generation,
                    node:D24.id(node),time:time,begin:phase=="will")
            }
            D24.mark(phase+"Node",''')
    t=change(t,'        D24.mark("queued",','''        ReleaseGate.shared.enqueue(scene,generation:Double(gen))
        D24.mark("queued",''')
    return s,t
