"""W52B: one pending continuation at the entrance to the SceneKit renderer."""
from patch import sub
def handoff(v,m):
    m=sub(m,'        direct?.prepareFirstAimFrame(scene)','''        direct?.prepareFirstAimFrame(scene)
        let finish = rig.playerView == .firstPerson && isAimTableDragging && aimMode == .free
            ? direct?.beginLiveCameraUpdate() : nil''')
    m=sub(m,'        direct?.requestFirstAimFrame(scene)','''        finish?()
        direct?.requestFirstAimFrame(scene)''')
    v=sub(v,'    func retire() { lock.withLock { valid = false } }','''    private var updates = 0
    private var generation: UInt64 = 0
    private var waking: UInt64?
    private var pending: (@Sendable () -> Void)?
    func startUpdate() { lock.withLock { updates += 1 } }
    var revision: UInt64 { lock.withLock { generation } }
    func finishUpdate() {
        change { updates -= 1; generation &+= 1; waking = nil }
    }
    func markWake(_ id: UInt64) {
        lock.withLock { if valid && generation == id { waking = id } }
    }
    func gpuFinished(_ id: UInt64) {
        change { if waking == id { waking = nil } }
    }
    func retire() { change { valid = false; waking = nil } }
    private func change(_ edit: () -> Void) {
        let resume: (@Sendable () -> Void)? = lock.withLock {
            edit()
            guard !valid || (updates == 0 && waking == nil) else { return nil }
            defer { pending = nil }
            return pending
        }
        resume?()
    }
    func parkIfNeeded(_ resume: @escaping @Sendable () -> Void) -> Bool {
        lock.withLock {
            guard valid && (updates > 0 || waking != nil) else { return false }
            precondition(pending == nil)
            pending = resume
            return true
        }
    }''')
    v=sub(v,'    func requestFirstAimFrame(_ table:AngleTrainingScene) {','''    func beginLiveCameraUpdate() -> (() -> Void)? {
        guard let token else { return nil }
        token.startUpdate()
        return { token.finishUpdate() }
    }
    func requestFirstAimFrame(_ table:AngleTrainingScene) {''')
    v=sub(v,'''        requestTableDraw()
    }
    func requestTableDraw() {''','''        requestTableDraw(firstAim: table.cameraRig?.playerView == .firstPerson)
    }
    func requestTableDraw(firstAim: Bool = false) {''')
    v=sub(v,'core.issue(metal, token: token)','core.issue(metal, token: token, wake: firstAim ? token.revision : nil)')
    v=sub(v,'''    func issue(_ layer: CAMetalLayer, token: TableDrawToken) {
        queue.async { [self] in
            autoreleasepool { draw(layer, token: token) }
        }
    }''','''    // Only the serial queue reads requests. Hold at most one drawable before
    // encoding. The main thread never waits for the queue or renderer.
    private struct Request {
        let layer: CAMetalLayer
        let token: TableDrawToken
        let wake: UInt64?
    }
    private var requests: [Request] = []
    private var acquired: CAMetalDrawable?
    func issue(_ layer: CAMetalLayer, token: TableDrawToken, wake: UInt64?) {
        queue.async { [self] in
            requests.append(Request(layer: layer, token: token, wake: wake))
            if requests.count == 1 { drain() }
        }
    }
    private func drain() {
        while let request = requests.first {
            let done = autoreleasepool { () -> Bool in
                let token = request.token
                guard token.current else { return true }
                guard let d = acquired ?? request.layer.nextDrawable() else { token.fail(); return true }
                acquired = d
                if token.parkIfNeeded({ [weak self] in
                    self?.queue.async { [weak self] in self?.drain() }
                }) { return false }
                draw(d, token: token, wake: request.wake)
                return true
            }
            if !done { return }
            acquired = nil
            requests.removeFirst()
        }
    }''')
    v=sub(v,'''    private func draw(_ layer: CAMetalLayer, token: TableDrawToken) {
        guard token.current else { return }
        guard let d = layer.nextDrawable() else { token.fail(); return }''','''    private func draw(_ d: CAMetalDrawable, token: TableDrawToken, wake: UInt64?) {''')
    v=sub(v,'''        cmd.addCompletedHandler { command in
            if command.status == .error { token.fail() }
        }
        cmd.present(d)''','''        if let wake {
            token.markWake(wake)
            cmd.addCompletedHandler { _ in token.gpuFinished(wake) }
        }
        cmd.addCompletedHandler { command in
            if command.status == .error { token.fail() }
        }
        cmd.present(d)''')
    return v,m
