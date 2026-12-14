// Host-only: check optional writeback and final values in isolation. No iPad timing inference.
import Foundation
import CoreGraphics
import Combine
struct Snapshot: Equatable {
    var ghost: CGPoint? = nil
    var contactMarker: CGPoint? = nil
    var cueSolidPath: [CGPoint] = []
    var cueDashedPath: [CGPoint] = []
    var other: Int = 42
}
final class Model: ObservableObject {
    @Published var closeupSnapshot: Snapshot?
    func clear(_ all: Bool, _ local: Bool) {
        if local {
            guard var value = closeupSnapshot else { return }
            value.ghost = nil
            value.contactMarker = nil
            if all { value.cueSolidPath = []; value.cueDashedPath = [] }
            closeupSnapshot = value
        } else {
            closeupSnapshot?.ghost = nil
            closeupSnapshot?.contactMarker = nil
            if all { closeupSnapshot?.cueSolidPath = []; closeupSnapshot?.cueDashedPath = [] }
        }
    }
}
let p = CGPoint(x: 2, y: -3)
let samples:[Snapshot?] = [nil, Snapshot(), Snapshot(ghost:p,contactMarker:p,cueSolidPath:[.zero,p],cueDashedPath:[p])]
var rows=[[String:Any]]()
for (i,v) in samples.enumerated() {
    for all in [false,true] {
        var ends = [Snapshot?]()
        var counts = [Int]()
        for local in [false,true] {
            let m = Model()
            m.closeupSnapshot = v
            var n = 0
            let sink = m.objectWillChange.sink { _ in n += 1 }
            withExtendedLifetime(sink) { m.clear(all,local) }
            ends.append(m.closeupSnapshot)
            counts.append(n)
        }
        precondition(ends[0] == ends[1])
        rows.append(["state": ["nil","empty","populated"][i], "alsoClearPaths":all,"writeback":counts[0],"local":counts[1],"sameFinal":true])
    }
}
FileHandle.standardOutput.write(try JSONSerialization.data(withJSONObject:rows,options:[.prettyPrinted,.sortedKeys]))
