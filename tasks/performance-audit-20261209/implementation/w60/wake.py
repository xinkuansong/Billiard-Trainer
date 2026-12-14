"""Change only the initial wake of an idle, valid, first-person daily aim. No timers or deferred work."""
def candidate(scene,page):
    def sub(s,x,y,n=1):
        assert s.count(x)==n,x
        return s.replace(x,y)
    page=sub(page,'            resolveP01AimPan: p01TableAimHandler,','''            resolveP01AimPan: p01TableAimHandler,
            wakesAfterFirstAim: isDailyClearance && is3D && !isTemporaryTopDown && !vm.isBreakMode
                && vm.aimMode == .free && dailyController.cuePlacement == .none && !dailyControlsDisabled,''')
    scene=sub(scene,'var allowsClothTapWhileAiming = false','var wakesAfterFirstAim = false\n    var allowsClothTapWhileAiming = false',2)
    scene=sub(scene,'\n    var allowsClothTapWhileAiming = false\n        var onClothObservation','\n        var allowsClothTapWhileAiming = false\n        var onClothObservation')
    scene=sub(scene,'        context.coordinator.resolveP01AimPan = resolveP01AimPan','''        context.coordinator.resolveP01AimPan = resolveP01AimPan
        context.coordinator.wakesAfterFirstAim = wakesAfterFirstAim''',2)
    hook='        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {'
    scene=sub(scene,hook,'''        // Check eligibility without mutating the live axis lock or consuming any motion.
        private func shouldWakeAfterAim(_ gesture: UIPanGestureRecognizer) -> Bool {
            guard gesture.state == .began, wakesAfterFirstAim, !p01AimPanActive, p01PanContext == nil,
                  !cameraObservationActive, cameraMode == .perspective3D, interactionMode == .cameraControl,
                  gesturesEnabled, draggableBallNodes.isEmpty, constraintInput == nil,
                  let view = scnView, !view.isPlaying, view.window != nil,
                  let rig = scene.cameraRig, rig.p01AnchoredTransitions, rig.playerView == .firstPerson,
                  !rig.observesCloth, !rig.overviewControlSelected, rig.p01RollingShot == nil,
                  !rig.temporaryTopDownActive, !rig.isTransitioning,
                  let start = surfaceTouchOrigin ?? panTouchOrigin,
                  resolveP01AimPan?() != nil else { return false }
            let point = gesture.location(in: view)
            var probe = P01PanInput(position: SIMD2(Float(start.x), Float(start.y)))
            if case .aim = probe.move(to: SIMD2(Float(point.x), Float(point.y)), prefersAim: true) { return true }
            return false
        }

'''+hook)
    line='            requestInteractiveFrames(wakeOnly: directP01Pan && p01PanContext != nil && gesture.state != .began)'
    return sub(scene,line,'''            // Finish the synchronous camera write before waking a sleeping renderer.
            // Keep every early return, terminal sample and fallback on its original path.
            let wakeAfterAim = shouldWakeAfterAim(gesture)
            defer { if wakeAfterAim { requestInteractiveFrames() } }
            if !wakeAfterAim {
                requestInteractiveFrames(wakeOnly: directP01Pan && p01PanContext != nil && gesture.state != .began)
            }'''),page
