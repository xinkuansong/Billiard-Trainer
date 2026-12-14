"""Applied only in the disposable tree produced from the frozen W64 recipe."""
for name in ['edit.py','shot.swift.in','Wake65.swift']:
    shutil.copy2(q65/name,ev/name)
i=t.index('        if ProcessInfo.processInfo.arguments.contains("-verify64")')
j=t.index('\n    }\n    private weak var liveModel:',i)
t=t[:i]+(q65/'shot.swift.in').read_text()+t[j:]
t=once(t,'    func requestTableDraw(firstAim: Bool = false) {','''    var calls65=[[Double]]()
    var counts65:[String:Int] { core.gate65.counters() }
    func requestTableDraw(firstAim: Bool = false, tick65: Bool = false) {''')
t=once(t,'direct.isPlaying { direct.requestTableDraw() }','direct.isPlaying { direct.requestTableDraw(tick65:true) }')
t=once(t,'if let token { core.issue(metal, token: token, wake: firstAim ? token.revision : nil) }','''if let token {
            let ordinary = tick65 && isPlaying && sinceWake > 1 && !firstAim
            calls65.append([CACurrentMediaTime(),ordinary ? 1:0])
            core.issue(metal, token:token, wake:firstAim ? token.revision:nil, ordinary:ordinary)
        }''')
t=once(t,'private final class TableDrawQueue:@unchecked Sendable {',(q65/'Wake65.swift').read_text()+'''
private final class TableDrawQueue:@unchecked Sendable {
    struct Notice65 {
        let issued:Double
        let layer:CAMetalLayer
        let owner:TableDrawToken
        let wake:UInt64?
    }
    let gate65=Wake65<ObjectIdentifier,Notice65>()
    private let bounded65=ProcessInfo.processInfo.arguments.contains("-bounded65")
    private func deliver65() {
        queue.async { [self] in
            let notice=gate65.claim()
            precondition(requests.isEmpty)
            requests.append(Request(issued53:notice.issued, entered53:CACurrentMediaTime(),
                                    ahead53:0, layer:notice.layer, token:notice.owner, wake:notice.wake))
            drain()
        }
    }''')
t=once(t,'''    func issue(_ layer: CAMetalLayer, token: TableDrawToken, wake: UInt64?) {
        let issueTime53 = CACurrentMediaTime()''','''    func issue(_ layer: CAMetalLayer, token: TableDrawToken, wake: UInt64?, ordinary: Bool) {
        let issueTime53 = CACurrentMediaTime()
        if bounded65 {
            let notice=Notice65(issued:issueTime53,layer:layer,owner:token,wake:wake)
            if gate65.offer(notice,group:ordinary ? ObjectIdentifier(token):nil) {deliver65()}
            return
        }''')
t=once(t,'''            requests.removeFirst()
        }
    }
    private func attachments''','''            requests.removeFirst()
        }
        if bounded65 && gate65.finish() { deliver65() }
    }
    private func attachments''')
t=once(t,'    func observe(_ renderer:SCNSceneRenderer,_ phase:String) {','''    private var probes65=[SCNNode]()
    func watch65(_ list:[SCNNode]) {lock.withLock {probes65=list}}
    func observe(_ renderer:SCNSceneRenderer,_ phase:String) {''')
t=once(t,'        let camera=renderer.pointOfView\n        append([','''        let camera=renderer.pointOfView
        let probes = lock.withLock {probes65}
        let poses = phase == "will" ? probes.map { bits51($0.presentation) } : []
        append(["poses65":poses,''')
save(ev/'scheduler.json',dict(gate=sha(q65/'Wake65.swift'),source=sha(q65/'edit.py')))
