import CryptoKit

func sha(_ d:Data) -> String {
    SHA256.hash(data:d).map{String(format:"%02x",$0)}.joined()
}
func buffer(_ name:String) throws -> [SIMD4<Float>] {
    let bytes = try Data(contentsOf:output.appendingPathComponent(name+".bin"))
    return bytes.withUnsafeBytes { Array($0.bindMemory(to:SIMD4<Float>.self)) }
}
let capture = try buffer("camera")
let cameraWorld = simd_float4x4(columns:(capture[0],capture[1],capture[2],capture[3]))
let capturedBalls = try buffer("balls")
let vertical = 2.0*atan(1.0/Double(capture[5].y))*180.0/Double.pi
let width = maxWidth, height = 1640
precondition(width==2360 && capturedBalls.count==16 && capture.count==8)
func configure(_ s:SceneFixture) {
    s.camera.projectionDirection = .vertical
    s.camera.fieldOfView = CGFloat(vertical)
    s.eye.simdTransform = cameraWorld
    SCNTransaction.flush()
}
func state(_ s:SceneFixture,_ k:Int) -> String {
    var balls = capturedBalls
    switch k {
    case 0: break
    case 1...5: balls[0].x += Float(k)*0.036
    case 6:
        balls[7].z += 0.06
        balls[7].w *= 0.45
        balls[13].w = 0
    case 7: balls = Array(repeating:.zero,count:16)
    case 8:
        for i in 0..<16 {
            balls[i] = SIMD4(Float(i/4)*0.6-0.9,Float(i%4)*0.30-0.45,0.028575,0.85)
        }
    default: preconditionFailure()
    }
    let data = balls.withUnsafeBytes { Data($0) }
    for m in s.mats {m.setValue(data as NSData,forKey:"contactUniforms")}
    SCNTransaction.flush()
    return sha(data)
}
func variant(_ route:String,_ label:String) throws -> String {
    try String(contentsOf:output.appendingPathComponent(route+"-"+label+".surface"),encoding:.utf8)
}
var reports = [[String:Any]]()
for route in ["W30","B3"] {
    try autoreleasepool {
        let scene = try makeScene(package)
        let target = try Target(scene.renderer,width,height)
        let base = try variant(route,"base"), fixed = try variant(route,"fixed")
        configure(scene)
        for m in scene.mats {
            for (key,texture) in maps where base.contains(key) {
                m.setValue(SCNMaterialProperty(contents:texture),forKey:key)
            }
        }
        func draw(_ source:String,_ k:Int) throws -> Data {
            install(scene,source)
            _ = state(scene,k)
            _ = try target.batch(3)
            precondition(scene.eye.simdTransform==cameraWorld)
            return try target.read()
        }
        let reference = try draw(base,0)
        try target.save(reference,route+"-original")
        let marked = try draw(variant(route,"marker"),0)
        let hit = difference(reference,marked)
        let pixels = counts(reference)
        try need(hit["changedPixels"]!>1000 && pixels["green"]!>1000 && pixels["magenta"]==0,"Surface control missing")
        var checks = [[String:Any]](), exact = true
        let stamps = (0...8).map { state(scene,$0) }
        for k in [0,4,6,7,8] {
            let a = try draw(base,k)
            _ = try target.frame()
            let aa = try target.read()
            let b = try draw(fixed,k)
            let restored = try draw(base,k)
            let delta = difference(a,b)
            try need(a==aa && a==restored && (k==0 ? a==reference : a != reference),"Unstable baseline or ball inputs")
            if a != b {
                if exact {
                    try target.save(a,route+"-failed-\(k)-a")
                    try target.save(b,route+"-failed-\(k)-b")
                }
                exact = false
            }
            checks.append(["k":k,"a":sha(a),"aa":sha(aa),"b":sha(b),"restored":sha(restored),"delta":delta])
        }
        let labels = (route=="W30" ? ["noSpec","noBlock","neither"] : []) + (exact ? ["fixed"]:[])
        var rows = [[String:Any]]()
        let summary:[String:Any] = ["route":route,"gpu":device.name,"width":width,"height":height,
            "fovY":vertical,"camera":String(describing:scene.eye.simdTransform),"samples":target.msaa.sampleCount,
            "inputs":stamps,"checks":checks,"exact":exact,"marker":hit,"colors":pixels]
        try write(summary,route+"-checks.json")
        print(route,"exact",exact,"marker",hit)
        for label in labels {
            let test = try variant(route,label)
            let image = try draw(test,0)
            let diff = difference(reference,image)
            try need((image==reference)==(label=="fixed"),"Invalid diagnostic or stale program")
            if label != "fixed" { try target.save(image,route+"-"+label) }
            let restored = try draw(base,0)
            try need(reference==restored,"Restore failed")
            var timing = [[String:Any]]()
            // Keep one chronological record per pair, including all three controls.
            var step = 0
            for pair in 0..<9 {
                let noise = [0,4,8].contains(pair)
                let reverse = noise ? pair==4 : step%2==1
                if !noise {step += 1}
                var last = [Data]()
                for arm in (reverse ? [1,0] : [0,1]) {
                    install(scene,arm==0 || noise ? base : test)
                    _ = state(scene,0)
                    let warm = try target.batch(4)
                    var frames = [FrameTime]()
                    for index in 0..<12 {
                        let k = index%6
                        try need(state(scene,k)==stamps[k],"Input changed")
                        frames.append(try target.frame())
                    }
                    let tail = try target.read()
                    last.append(tail)
                    try need(scene.eye.simdTransform==cameraWorld,"Camera drift")
                    timing.append(["pair":pair,"arm":arm,"noise":noise,"warm":warm.map{$0.gpu},
                                   "ms":frames.map{$0.gpu},"cpu":frames.map{$0.encode},"wall":frames.map{$0.syncWall},
                                   "thermal":ProcessInfo.processInfo.thermalState.rawValue,"tail":sha(tail)])
                }
                try need((last[0]==last[1])==(noise || label=="fixed"),"Tail control failed")
            }
            let final = try draw(base,0)
            try need(reference==final,"Final restoration failed")
            rows.append(["label":label,"delta":diff,"restored":sha(final),"timing":timing])
            try write(rows,route+"-timings.json")
            print(route,label,diff)
        }
        reports.append(["summary":summary,"rows":rows])
        try write(reports,"scene.json")
    }
}
