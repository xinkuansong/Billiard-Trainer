
// One isolated exercise, no production lifetime or shared frameReceipt changes.
final class ReleaseGate: @unchecked Sendable {
    static let shared = ReleaseGate()
    private let mutex=NSLock()
    private var sceneID: UInt=0
    private var owner: UInt=0
    private var deadline:Double=0
    private var gen:Double?
    private var revision=0
    private var updating=false
    private var inFlight:(stamp:Double,revision:Int,node:UInt)?
    private var completed=false
    private var consumed=false

    func reset() {
        mutex.lock(); defer { mutex.unlock() }
        sceneID=0; owner=0; deadline=0; gen=nil; inFlight=nil; completed=false; consumed=false
        updating=false; revision += 1
    }
    func begin(_ scene:SCNScene,view:SCNView,until:Double) {
        reset()
        mutex.lock(); defer { mutex.unlock() }
        sceneID=D24.id(scene); owner=D24.id(view); deadline=until
        D24.mark("armed",deadline,source:sceneID)
    }
    func enqueue(_ scene:SCNScene,generation:Double) {
        mutex.lock(); defer { mutex.unlock() }
        guard D24.id(scene)==sceneID, !consumed else {return}
        if gen != nil && gen != generation {
            sceneID=0
            return
        }
        gen=generation
    }
    func update(_ view:SCNView,started:Bool) -> Bool {
        mutex.lock(); defer { mutex.unlock() }
        guard D24.id(view)==owner, sceneID != 0 else {return false}
        updating=started
        revision += 1
        inFlight=nil; completed=false
        return !started && consumed && CACurrentMediaTime()<deadline
    }
    func draw(_ id:UInt, view:UInt, generation:Double, node:UInt, time:Double, begin:Bool) {
        mutex.lock(); defer { mutex.unlock() }
        guard sceneID==id, view==owner, gen==generation, !updating, !consumed else {return}
        if begin {
            inFlight=(time,revision,node)
        } else if let f=inFlight, f.stamp==time, f.revision==revision, f.node==node {
            completed=true
            inFlight=nil
            D24.mark("receipt",time,generation,Double(revision),source:id)
        }
    }
    func consume(_ view:SCNView,until:Double) -> Bool {
        mutex.lock(); defer { mutex.unlock() }
        guard sceneID != 0, owner==D24.id(view), !consumed, !updating, completed,
              inFlight==nil, deadline==until, CACurrentMediaTime()<deadline else {return false}
        consumed=true
        D24.mark("consumed",deadline,gen ?? -1,Double(revision),source:sceneID)
        return true
    }
}
