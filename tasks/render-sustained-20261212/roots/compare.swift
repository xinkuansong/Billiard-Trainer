struct Input {
    var c:[Double], t:Double
    init(_ c:[Double], _ t:Double=1) {self.c=c; self.t=t}
}
var seed:UInt64=0x12dca11
func randomValue()->Double {
    seed=seed &* 6364136223846793005 &+ 1442695040888963407
    return Double(seed>>11)/9007199254740992.0
}
var cases=0, roots=0
@discardableResult func compare(_ input:Input)->[Double] {
    let a=A.boundedRealRoots(coefficients:input.c,maxTime:input.t)
    let b=B.boundedRealRoots(coefficients:input.c,maxTime:input.t)
    precondition(a.map{$0.bitPattern}==b.map{$0.bitPattern},"mismatch \(input) \(a) \(b)")
    cases+=1;roots+=a.count
    return a
}
for t in [0.03,0.1,1.0,15.0] {
    let a=compare(Input([0.002405902765125307,-0.005821878794675788,0.014989639295091062,-0.01387488695127137,0.0002059448770124206],t))
    precondition(abs(a.first! - 0.015087483726568124)<1e-9)
}
let repeatRoots=compare(Input([1,-1.6,0.84,-0.176,0.0128]))
for root in [0.2,0.4,0.8] {precondition(repeatRoots.contains{abs($0-root)<1e-7})}
precondition(compare(Input([1,0,1])).isEmpty)
precondition(compare(Input([0,1,-1,0]))==[0,1])
precondition(abs(compare(Input([0,0,1,-4e-7],0.001))[0]-4e-7)<1e-18)
for c:[Double] in [[],[0],[0,0,0],[.nan,1],[1,.infinity],[1,-1],[1,0,0,0,0],[1,-4,6,-4,1]] {
    for t:Double in [0,-1,1,.infinity,.nan] {compare(Input(c,t))}
}
var physical=[Input]()
for i in 0..<24000 {
    let dx=0.5*randomValue()-0.25, dz=0.5*randomValue()-0.25
    let vx=randomValue()*6-3, vz=randomValue()*6-3
    let ax=i%9==0 ? 0:randomValue()*4-2, az=i%9==0 ? 0:randomValue()*4-2
    let hx=ax*0.5,hz=az*0.5, r=Double(Float(0.030)+Float(0.028575))
    let t=[0.001,0.05,0.15,0.6,1.0,2.5][i%6]
    let f=Input([hx*hx+hz*hz,2*(vx*hx+vz*hz),vx*vx+vz*vz+2*(dx*hx+dz*hz),2*(dx*vx+dz*vz),dx*dx+dz*dz-r*r],t)
    compare(f)
    if hypot(dx,dz)<=r+hypot(vx,vz)*t+hypot(hx,hz)*t*t {physical.append(f)}
    compare(Input([ax*ax+az*az,3*(vx*ax+vz*az),2*(vx*vx+vz*vz+dx*ax+dz*az),2*(dx*vx+dz*vz)],t))
    let u=randomValue(),v=[u,u.nextUp,u.nextDown,u+1e-8][i%4]
    compare(Input([1,-(u+v),u*v]))
    compare(Input((0..<(2+i%4)).map{_ in (2*randomValue()-1)*pow(10.0,randomValue()*32-16)},t))
}
typealias Solve = ([Double],Double)->[Double]
@inline(never) func run(_ fn:Solve,_ group:[Input])->[UInt64] {
    let end=clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
    let wall=clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)
    var value:UInt64=0
    for p in group {
        let a=fn(p.c,p.t)
        value=value &* 31 &+ UInt64(a.count)
        for r in a { value=value &* 131 &+ r.bitPattern }
    }
    let elapsed=clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)-wall
    return [clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)-end,elapsed,value]
}
let arms:[Solve]=[A.boundedRealRoots,B.boundedRealRoots]
let digest=run(arms[0],physical)[2]
precondition(run(arms[1],physical)[2]==digest)
var rows=[[String:Any]]()
var ix=0
for j in 0..<17 {
    let aa=j%4==0
    let reverse=aa ? j%8==4:ix%2==1
    if !aa {ix+=1}
    for arm in (reverse ? [1,0]:[0,1]) {
        let data=run(arms[aa ? 0:arm],physical)
        precondition(data[2]==digest)
        rows.append(["pair":j,"control":aa,"arm":arm,"cpu":data[0],"wall":data[1],"digest":String(digest)])
    }
}
let report:[String:Any]=["cases":cases,"roots":roots,"timedCount":physical.count,"rows":rows]
try JSONSerialization.data(withJSONObject:report,options:[.prettyPrinted,.sortedKeys]).write(to:URL(fileURLWithPath:CommandLine.arguments[1]))
print(cases,roots,physical.count)
