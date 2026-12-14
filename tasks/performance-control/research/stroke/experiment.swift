// Offscreen Mac feasibility only. The W66 strike is stationary on this surface.
// Test full W30 emission including shadows. AO and all other material inputs stay live.
func experiment() throws {
    let source = try variant("W30","W")
    let values = try buffer("rack")
    let poses = try buffer("pose")
    try need(values.count == 16 && poses.count == 5, "input shape")
    let eye = simd_float4x4(columns:(poses[0], poses[1], poses[2], poses[3]))
    let order = [1,10,11,12,13,14,15,2,3,4,5,6,7,8,9,0]
    func place(_ f: Fixture, _ visible: Bool) throws {
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        f.scene.eye.simdTransform = eye
        f.scene.camera.fieldOfView = CGFloat(poses[4].x)
        for (i,b) in values.enumerated() {
            let ball = f.scene.scene.rootNode.childNode(withName:"motionBall"+String(order[i]), recursively:false)!
            ball.isHidden = !visible
            ball.simdPosition = SIMD3(b.x, 0.8+b.z, b.y)
        }
        SCNTransaction.commit()
        upload(f.scene, values, false)
        SCNTransaction.flush()
        try need(f.scene.mats.count == 1, "multiple materials")
    }
    let producer = try Fixture("W30")
    producer.scene.camera.wantsHDR = false
    install(producer.scene,source)
    let m = producer.scene.mats[0]
    var mods = m.shaderModifiers!
    mods[.fragment] = "#pragma body\n_output.color=float4(_surface.emission.rgb,0.625f);"
    m.shaderModifiers = mods
    try place(producer,false)
    let seed = try producer.target.batch(3)
    let sheet = producer.target.color
    let initial = try producer.target.read()
    try need(sheet.pixelFormat == .rgba16Float,"sheet format")
    let count = initial.withUnsafeBytes { b in b.bindMemory(to: SIMD4<Float16>.self).reduce(0) { a,v in a + (v.w == 0.625 ? 1:0) }}
    try write(["sheetBytes":sheet.allocatedSize,"valid":count,"gpuMS":seed.map{$0.gpu},"seedSHA":sha(initial)],"setup.json")
    try need(count > 100000,"missing producer")
    let names = ["W","N","C","M"]
    var fixtures = [String:Fixture]()
    for tag in names {
        let f = try Fixture("W30")
        if tag == "C" || tag == "M" {
            f.scene.mats[0].setValue(SCNMaterialProperty(contents:sheet), forKey:"heldLight")
        }
        let shader = try variant("W30",tag)
        install(f.scene,shader)
        try place(f,true)
        fixtures[tag] = f
        _ = try f.target.batch(5)
    }
    try need(Set(fixtures.values.map{ObjectIdentifier($0.scene.mats[0])}).count == names.count, "shared scene")
    var hashes = [String:String]()
    for tag in names + ["W"] {
        let f = fixtures[tag]!
        _ = try f.target.batch(2)
        let pixels = try f.target.read()
        let h = sha(pixels)
        if let known = hashes[tag] {try need(known == h, "W switchback")}
        hashes[tag] = h
        try pixels.write(to:workDir.appendingPathComponent(tag+".raw"))
    }
    try write(hashes,"hashes.json")
    try need(hashes["W"] == hashes["N"] && hashes["M"] != hashes["W"], "image controls")
    if mode == "check" {return}
    var stats = [[String:Any]]()
    for r in 0..<8 {
        let reverse = [1,3,4,6].contains(r)
        for pair in r%4<2 ? ["C","N"] : ["N","C"] {
            for tag in reverse ? [pair,"W","W",pair] : ["W",pair,pair,"W"] {
                let f = fixtures[tag]!
                let rows = try f.target.batch(6)
                stats.append(["round":r,"pair":pair,"tag":tag,"times":rows.map{$0.json}])
            }
        }
        let t = try producer.target.batch(1)[0]
        stats.append(["round":r,"tag":"seed","times":[t.json]])
    }
    try need(sha(try producer.target.read()) == sha(initial), "unstable producer")
    for tag in ["W","N","C"] {
        let f = fixtures[tag]!
        _ = try f.target.batch(1)
        let image = try f.target.read()
        try need(sha(image) == hashes[tag],"image changed during timing")
    }
    try write(stats,"timing.json")
}
