import UIKit
import Metal
import SceneKit
import QuartzCore

// Only installed in the standalone diagnostic build. The frame holds one
// drawable until SceneKit asks for it. No background prefetch or extra queue.
private final class EarlySurface37: CAMetalLayer {
    private struct Slot {
        var drawable: CAMetalDrawable
        var thread: UInt64
        var first: Double
        var ready: Double
    }
    private let mutex37 = NSLock()
    private var slot37: Slot?
    private var active37 = false
    func setActive37(_ enabled: Bool) {
        mutex37.lock()
        let extra = slot37
        active37 = enabled
        slot37 = nil
        mutex37.unlock()
        if extra != nil { LampMotion.shared.log(["k":"orphan37","t":CACurrentMediaTime()]) }
    }
    func prepare37() {
        mutex37.lock()
        guard active37 else {mutex37.unlock(); return}
        let unused = slot37 != nil
        slot37 = nil
        mutex37.unlock()
        if unused {LampMotion.shared.log(["k":"orphan37","t":CACurrentMediaTime()])}
        let start = CACurrentMediaTime()
        guard !Thread.isMainThread, let drawable = super.nextDrawable() else {
            LampMotion.shared.log(["k":"skip37","t":start,"main":Thread.isMainThread])
            return
        }
        let ready = CACurrentMediaTime()
        mutex37.lock()
        if active37 { slot37 = Slot(drawable:drawable,thread:pthread_self_id37(),first:start,ready:ready) }
        mutex37.unlock()
    }
    override func nextDrawable() -> CAMetalDrawable? {
        let consume = CACurrentMediaTime()
        mutex37.lock()
        let slot=slot37
        let active=active37
        slot37=nil
        mutex37.unlock()
        guard active else {return super.nextDrawable()}
        if let x=slot, x.thread==pthread_self_id37(), x.drawable.layer === self,
           x.drawable.texture.width == Int(drawableSize.width), x.drawable.texture.height == Int(drawableSize.height),
           x.drawable.texture.pixelFormat == pixelFormat, x.drawable.texture.device === device {
            LampMotion.shared.observe37(self,x.drawable,x.first,x.ready,consume,true)
            return x.drawable
        }
        let d=super.nextDrawable()
        let end=CACurrentMediaTime()
        if let d {LampMotion.shared.observe37(self,d,consume,end,consume,false)}
        else {LampMotion.shared.log(["k":"noDrawable37","t":consume])}
        return d
    }
    private func pthread_self_id37() -> UInt64 {
        var value: UInt64=0
        pthread_threadid_np(nil,&value)
        return value
    }
}
