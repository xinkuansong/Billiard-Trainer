# Patch only the copy in the managed workspace. Keep the actual recognizer and coordinator.
patch(view,'            panTouchOrigin = origin','''            panTouchOrigin = origin
            if scnView.trace { LampMotion.shared.down41(touch) }''')
p='        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {'
patch(view,p,p+'''
            let trace41 = scnView?.trace == true
            if trace41 { LampMotion.shared.pan41(gesture) }
            defer { if trace41 { LampMotion.shared.return41(gesture) } }''')
p='        scene.closeupViewport?.requestFirstAim39(scene)'
patch(vm,p,p+'''
        if scene.closeupViewport?.trace == true {LampMotion.shared.aim41(self,delta)}''')
p='            displayLinkCallbackCount += 1'
patch(view,p,p+'''
            if scnView?.trace == true {
                LampMotion.shared.log(["k":"tick41","t":CACurrentMediaTime(),"stamp":link.timestamp,"target":link.targetTimestamp])
            }''')
