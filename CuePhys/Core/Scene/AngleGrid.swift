import Foundation
import SceneKit

/// Cell counts are short × long. Coordinates and IDs always use the table's XZ plane.
enum AngleGridDensity: Int, Codable, CaseIterable {
    case coarse = 8, fine = 16
    var columns: Int { rawValue }
    var rows: Int { rawValue / 2 }
    var title: String { self == .coarse ? "4×8" : "8×16" }
    var step: Float { AngleSceneCalculator.innerLength / Float(columns) }
}

struct AngleGridConfiguration: Codable, Equatable {
    var density: AngleGridDensity = .coarse
    var snapping = false
}

/// Immutable, production-geometry-filtered candidates. No scene nodes or screen coordinates.
struct AngleGrid {
    struct ID: Hashable, Comparable {
        let column: Int
        let row: Int
        static func < (a: Self, b: Self) -> Bool {
            a.column == b.column ? a.row < b.row : a.column < b.column
        }
    }
    struct Node {
        let id: ID
        let position: SCNVector3
        let rail: Bool
    }
    struct Rejection { let id: ID; let reason: String }
    let density: AngleGridDensity
    let nodes: [Node]
    let rejected: [Rejection]
    // 2µm covers Float geometry arithmetic, not a visible rail gap.
    static let tolerance: Float = 0.000002
    static let separation = AngleSceneCalculator.ballRadius * 2 * 1.02

    init(density: AngleGridDensity, surfaceY: Float,
         geometry: TableGeometry? = nil) {
        self.density = density
        let geometry = geometry ?? .chineseEightBallCuePhys(surfaceY: surfaceY)
        let hx = AngleSceneCalculator.innerLength / 2
        let hz = AngleSceneCalculator.innerWidth / 2
        let r = AngleSceneCalculator.ballRadius
        var accepted: [Node] = [], rejected: [Rejection] = []
        let scale = 16 / density.columns
        for i in 0...density.columns {
            for j in 0...density.rows {
                let id = ID(column: i * scale, row: j * scale)
                let edgeX = i == 0 || i == density.columns
                let edgeZ = j == 0 || j == density.rows
                if edgeZ && (edgeX || i == density.columns / 2) {
                    rejected.append(.init(id: id, reason: "pocket-anchor")); continue
                }
                let x = edgeX ? (i == 0 ? -hx + r : hx - r) : -hx + Float(i) * density.step
                let z = edgeZ ? (j == 0 ? -hz + r : hz - r) : -hz + Float(j) * density.step
                let p = SCNVector3(x, surfaceY + r, z)
                if let reason = Self.rejection(at: p, rail: edgeX || edgeZ, geometry: geometry) {
                    rejected.append(.init(id: id, reason: reason))
                } else {
                    accepted.append(.init(id: id, position: p, rail: edgeX || edgeZ))
                }
            }
        }
        nodes = accepted
        self.rejected = rejected
    }

    static func squaredDistance(_ a: SCNVector3, _ b: SCNVector3) -> Double {
        let x = Double(a.x) - Double(b.x), z = Double(a.z) - Double(b.z)
        return x*x + z*z
    }

    static func rejection(at p: SCNVector3, rail: Bool, geometry: TableGeometry) -> String? {
        let r = AngleSceneCalculator.ballRadius, e = tolerance
        let hx = AngleSceneCalculator.innerLength / 2, hz = AngleSceneCalculator.innerWidth / 2
        guard p.x.isFinite, p.z.isFinite, abs(p.x) <= hx-r+e, abs(p.z) <= hz-r+e else { return "outside-supported-cloth" }
        if geometry.pockets.contains(where: { $0.containsCapture(p) }) { return "pocket-capture" }
        var touchingMainRail = false
        for (index, line) in geometry.linearCushions.enumerated() {
            let dx = line.end.x-line.start.x, dz = line.end.z-line.start.z
            let length2 = dx*dx+dz*dz
            guard length2 > 0 else { continue }
            let t = ((p.x-line.start.x)*dx+(p.z-line.start.z)*dz)/length2
            let q = SCNVector3(line.start.x+max(0,min(1,t))*dx, p.y, line.start.z+max(0,min(1,t))*dz)
            let distance = Float(sqrt(squaredDistance(p,q)))
            if distance < r-e { return "linear-cushion-\(index)" }
            let mainX = abs(abs(line.start.x)-hx)<e && abs(line.end.x-line.start.x)<e
            let mainZ = abs(abs(line.start.z)-hz)<e && abs(line.end.z-line.start.z)<e
            if (mainX || mainZ), t >= 0, t <= 1, abs(distance-r) <= e { touchingMainRail = true }
        }
        for (index, arc) in geometry.circularCushions.enumerated() {
            var distance = Float.infinity
            for angle in [arc.startAngle, arc.endAngle] {
                let q = SCNVector3(arc.center.x+arc.radius*cos(angle), p.y, arc.center.z+arc.radius*sin(angle))
                distance = min(distance, Float(sqrt(squaredDistance(p,q))))
            }
            // Exact angular interval: the physics broad-phase's 0.01rad epsilon is not a geometric gap.
            func wrap(_ a: Float) -> Float { let v = a.truncatingRemainder(dividingBy: 2 * .pi); return v < 0 ? v + 2 * .pi : v }
            if wrap(atan2(p.z-arc.center.z,p.x-arc.center.x)-arc.startAngle) <= wrap(arc.endAngle-arc.startAngle) {
                distance = min(distance, abs(Float(sqrt(squaredDistance(p,arc.center)))-arc.radius))
            }
            if distance < r-e { return "circular-cushion-\(index)" }
        }
        return rail && !touchingMainRail ? "no-finite-main-rail" : nil
    }

    func node(at p: SCNVector3) -> Node? {
        nodes.first { Self.squaredDistance($0.position,p) <= Double(Self.tolerance * Self.tolerance) }
    }
    func available(_ node: Node, obstacles: [SCNVector3]) -> Bool {
        obstacles.allSatisfy { Self.squaredDistance(node.position,$0) >= Double(Self.separation * Self.separation) }
    }
    func nearest(to p: SCNVector3, obstacles: [SCNVector3]) -> Node? {
        nodes.filter { available($0, obstacles: obstacles) }.min {
            let a = Self.squaredDistance($0.position,p), b = Self.squaredDistance($1.position,p)
            return a == b ? $0.id < $1.id : a < b
        }
    }

    /// Local pointer cell plus one ring. A blocked neighborhood never teleports to a distant vacancy.
    func candidate(at p: SCNVector3, obstacles: [SCNVector3], previous: ID?) -> Node? {
        guard p.x.isFinite, p.z.isFinite else { return nil }
        let i = max(0,min(density.columns-1,Int(floor((p.x+AngleSceneCalculator.innerLength/2)/density.step))))
        let j = max(0,min(density.rows-1,Int(floor((p.z+AngleSceneCalculator.innerWidth/2)/density.step))))
        let scale = 16/density.columns
        let local = nodes.filter {
            (i-1...i+2).contains($0.id.column/scale) && (j-1...j+2).contains($0.id.row/scale)
                && available($0,obstacles:obstacles)
        }
        guard let best = local.min(by: {
            let a = Self.squaredDistance($0.position,p), b = Self.squaredDistance($1.position,p)
            return a == b ? $0.id < $1.id : a < b
        }) else { return nil }
        if let old = local.first(where: { $0.id == previous }), old.id != best.id {
            // Signed perpendicular distance beyond the old/new Voronoi bisector.
            let span = sqrt(Self.squaredDistance(old.position,best.position))
            let advance = (Self.squaredDistance(p,old.position)-Self.squaredDistance(p,best.position))/(2*span)
            if advance <= Double(density.step)*0.05 { return old }
        }
        return best
    }

    /// Preserve exact nodes, then rectangular Hungarian assignment; sorted IDs resolve equal costs.
    func assign(_ balls: [String: SCNVector3]) -> [String: SCNVector3]? {
        guard balls.count <= nodes.count, balls.values.allSatisfy({ $0.x.isFinite && $0.z.isFinite }) else { return nil }
        for i in nodes.indices {
            for j in nodes.indices where j > i {
                if Self.squaredDistance(nodes[i].position,nodes[j].position) < Double(Self.separation*Self.separation) { return nil }
            }
        }
        var result: [String: SCNVector3] = [:], used = Set<ID>()
        let keys = balls.keys.sorted()
        for key in keys {
            if let n = node(at: balls[key]!), used.insert(n.id).inserted { result[key] = n.position }
        }
        let pending = keys.filter { result[$0] == nil }, free = nodes.filter { !used.contains($0.id) }
        let n = pending.count, m = free.count
        guard n > 0 else { return result }
        var u = [Double](repeating:0,count:n+1), v = [Double](repeating:0,count:m+1)
        var matched = [Int](repeating:0,count:m+1), way = matched
        for row in 1...n {
            matched[0] = row
            var column = 0, minimum = [Double](repeating:.infinity,count:m+1)
            var visited = [Bool](repeating:false,count:m+1)
            repeat {
                visited[column] = true
                let current = matched[column]
                var delta = Double.infinity, next = 0
                for j in 1...m where !visited[j] {
                    let cost = Self.squaredDistance(balls[pending[current-1]]!,free[j-1].position)-u[current]-v[j]
                    if cost < minimum[j] { minimum[j] = cost; way[j] = column }
                    if minimum[j] < delta { delta = minimum[j]; next = j }
                }
                for j in 0...m {
                    if visited[j] { u[matched[j]] += delta; v[j] -= delta }
                    else { minimum[j] -= delta }
                }
                column = next
            } while matched[column] != 0
            repeat {
                let prior = way[column]; matched[column] = matched[prior]; column = prior
            } while column != 0
        }
        for j in 1...m where matched[j] != 0 { result[pending[matched[j]-1]] = free[j-1].position }
        return result.count == balls.count ? result : nil
    }
}
