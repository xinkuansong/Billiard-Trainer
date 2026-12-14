// W6. Frame numbers are source frames from the frozen W4 edit.
private extension V028CaptureTests {
    func lesson(scene:AngleTrainingScene, camera:SCNCamera, node:SCNNode, white:SCNNode, black:SCNNode,
                c:SCNVector3, t:SCNVector3, g:SCNVector3, pocket:SCNVector3, shaft:SIMD2<Float>, strike:SCNVector3,
                id:String, side:String, launch:Int, hit:Float, directory:URL, seek:(Float)throws->Void,
                image:(Double)->UIImage, pixel:(SCNVector3)->[Float]) async throws {
        let env = ProcessInfo.processInfo.environment
        let full = (env["V028_FULL"] ?? env["TEST_RUNNER_V028_FULL"]) == "1"
        let main = directory.lastPathComponent == "M-B"
        let spans = main ? [0..<960,8040..<8700,6900..<7500,8700..<9180,16500..<17100]
                         : (side == "A" ? [26100..<26695,31656..<32396] : [32396..<33148])
        let edit = try read(directory.deletingLastPathComponent().appendingPathComponent("timeline.json"))
        let shots = try XCTUnwrap(edit["chapters"] as? [Row]).flatMap { $0["shots"] as! [Row] }
        let lines = shots.flatMap { $0["lines"] as! [Row] }
        let bed = scene.surfaceY
        let q = (vec(g)+vec(t))*0.5
        let origin = vec(c), goal = vec(g), target = vec(t)
        let geom = simd_normalize(goal-origin)
        let axis = main ? geom : SIMD3<Float>(shaft.x,0,shaft.y)
        let up = SIMD3<Float>(0,1,0)
        let right = simd_cross(axis,up)
        let wrong = simd_normalize(q-origin)
        let proj = simd_dot(target-origin,wrong)
        let across = simd_length(target-origin-proj*wrong)
        let stop = origin + wrong*(proj-sqrt(4*radius*radius-across*across))
        let early = (stop+target)/2
        XCTAssertEqual(simd_distance(stop,target),2*radius,accuracy:1e-6)
        XCTAssertLessThan(simd_distance(stop,origin),simd_distance(q,origin))
        XCTAssertEqual(simd_distance(goal,target),2*radius,accuracy:1e-6)
        XCTAssertEqual(simd_distance(target,origin),0.60,accuracy:1e-6)
        XCTAssertEqual(id,main ? "60_30_100_20_0_0":"60_30_100_20_-30_0")
        let initialNodes = scene.rootNode.childNodes
        try installOverlapGhost(Ghost(scene:scene,ghost:g,clothY:bed))
        let extras = scene.rootNode.childNodes.filter { !initialNodes.contains($0) }
        let ghost = try XCTUnwrap(scene.ghostBallNode)
        let amber = UIColor(red:1,green:0.79,blue:0.25,alpha:1)
        let ice = UIColor(red:0.47,green:0.96,blue:1,alpha:1)
        let line = scene.addLine(from:c,to:SCNVector3(origin+axis*simd_distance(goal,origin)),color:.white,
                                 radius:0.00145,placement:.table,layer:.aiming)
        let other = scene.addDashedLine(from:c,to:SCNVector3(origin+wrong*simd_distance(goal,origin)),
                                       color:amber,radius:0.00145,dash:0.012,gap:0.007,placement:.table,layer:.aiming)
        let pot = scene.addDashedLine(from:t,to:pocket,color:.black,radius:0.0018,dash:0.016,gap:0.009,
                                      placement:.table,layer:.aiming)
        let format = UIGraphicsImageRendererFormat()
        format.scale=1
        format.opaque=true
        format.preferredRange = .standard
        let canvas = UIGraphicsImageRenderer(size:size,format:format)
        let writer = full ? try VideoWriter(url:directory.appendingPathComponent("perspective.mp4"),
                                               size:size,fps:fps,averageBitRate:24_000_000) : nil
        var frames = [Row]()
        let began = Date()
        let keys:Set<Int> = [0,100,200,275,455,550,930,8120,8290,8420,8590,6960,7150,7330,8840,9120,
            16500,16800,16960,17099,26200,26560,31790,31934,31948,31979,32200,32294,32395,32460,32670,32770,32784,32826,32960,33100]
        camera.usesOrthographicProjection=false
        let access = try XCTUnwrap(scene.cueStrikeAccess(aim:SCNVector3(axis)))
        let centerPose = try XCTUnwrap(access.resolvedPose(spinX:0,spinY:0))
        for range in spans {
            for f in range where full || keys.contains(f) {
                try autoreleasepool {
                    func ease(_ a:Int,_ b:Int) -> Float {
                        let x = max(0,min(1,Float(f-a)/Float(b-a)))
                        return x*x*x*(10+x*(-15+6*x))
                    }
                    var eye = origin-axis*1.65+up*(1.1-radius)
                    var look = origin-up*radius
                    var fov:Float = 44
                    var title = "白球中心瞄哪里？"
                    var chapter = "01   /   接触点"
                    var rig = "third"
                    var showGhost=false, showLine=false, showWrong=false, showPot=false
                    var marks = [(SIMD3<Float>,String,UIColor,CGFloat,CGFloat)]()
                    var time:Float = -4
                    var candidate:SIMD3<Float>?
                    var hideStick=false
                    func detail(_ anchor:SIMD3<Float>,_ distance:Float,_ h:Float,_ side:Float,_ lens:Float) {
                        rig="detail"
                        look=anchor
                        eye=anchor-axis*distance+right*side+up*h
                        fov=lens
                    }
                    if main {
                        hideStick=true
                        switch f {
                        case 0..<480:
                            let a = ease(24,320)
                            rig="approach"
                            let finish = target-axis*0.31+up*0.102+right*0.10
                            eye += (finish-eye)*a
                            look += (target-look)*a
                            fov=44-21*a
                            if f>=100 { marks=[(q,"接触点",amber,148,102)] }
                        case 480..<960:
                            detail(goal-axis*0.065,0.51,0.47,0,22)
                            showWrong=true; showLine=true
                            title="哪条线能碰到黄点？"
                            marks=[(q,"",amber,0,0),(origin+wrong*0.49-up*radius,"①",amber,-115,72),
                                   (origin+geom*0.49-up*radius,"②",.white,115,72)]
                        case 8040..<8700:
                            chapter="01   /   几何演示"
                            title="①  直接瞄接触点"
                            let a=ease(8160,8400)
                            let zoom=ease(8250,8450)
                            candidate=origin+(stop-origin)*a
                            let mid = (origin+target)*0.5
                            let anchor = mid+(early-mid)*zoom
                            detail(anchor,
                                   0.36-0.28*zoom,0.55-0.36*zoom,0.67-0.45*zoom,29)
                            showWrong=true
                            marks=[(q,"预定接触点",amber,145+135*CGFloat(zoom),95+22*CGFloat(zoom))]
                            if f>=8430 { marks.append((early,"实际相切处",ice,-275,-172)) }
                        case 6900..<7500:
                            chapter="02   /   假想球"
                            title="沿进球线退一个球径"
                            detail(q,0.05,0.148,0.202+0.045*ease(6900,7500),31)
                            showPot=true; showGhost=f>=7200
                            marks=[(q,"接触点",amber,10,-288)]
                            if showGhost { marks.append((goal,"假想球心",ice,-205,103)) }
                        case 8700..<9180:
                            chapter="02   /   假想球"
                            title="②  瞄假想球心"
                            showLine=true; showGhost=true; showPot=true
                            detail((origin+target)/2,0.44,0.42,0.60-0.13*ease(8750,9180),35)
                            marks=[(goal,"假想球心",ice,130,84)]
                        default:
                            chapter="03   /   沿杆观察"
                            title="从站姿到出杆位置"
                            rig="descent"
                            let a=ease(16640,16990)
                            eye=origin-axis*(1.65-0.75*a)+up*(1.1-radius-0.92*a)
                            look=origin-up*(radius*(1-a))+(goal-origin)*(a/2)
                            fov=44-18*a
                            showGhost=f<16900; showLine=f<16900; showPot=f<16700
                            hideStick=false
                            // The geometry chapter uses CG even though M-B has a corrected physical shaft.
                            scene.updateCueStick(cueBallPosition:centerPose.pivot,
                                aimDirection:SCNVector3(geom),pullBack:CueStroke.addressPull,
                                elevationOverride:centerPose.elevation,tipInsetOverride:centerPose.inset,updatesCamera:false)
                        }
                    } else {
                        chapter="04   /   右塞     ·     球心距 60 cm"
                        title=side=="A" ? "原方向   ·   2 m/s":"修正杆向   ·   2 m/s"
                        time=Float(f-launch)/60
                        if f<26695 {
                            title="右移 0.3 个半径"
                            detail(origin,0.25,0.062,0.055*(1-ease(26200,26600)),26)
                        } else if f < launch-65 {
                            showLine=true
                            showGhost=true
                            showPot=true
                        }
                        // Reserve room for the long rebound without changing the comparison at impact.
                        let retreat:Float = 0.55*ease(launch+95,launch+245)
                        eye += (up*(2.0/3.0)-axis)*retreat
                        if side=="A" && f>=32100 { title="原方向   ·   黑八未进" }
                        if side=="B" && (32803..<32855).contains(f) {
                            let n=simd_normalize(vec(pocket)-target)
                            detail(vec(pocket)-n*0.12,0.48,0.325,0.27,33)
                        }
                        if side=="B" && f>=32852 { title="修正杆向   ·   黑八直进" }
                    }
                    if !main {
                        try seek(time)
                        if f<26695 {
                            let k=ease(26120,26350)
                            let pose=try XCTUnwrap(access.resolvedPose(spinX:-0.3*Double(k),spinY:0))
                            scene.updateCueStick(cueBallPosition:pose.pivot,aimDirection:SCNVector3(axis),pullBack:0.019,
                                elevationOverride:pose.elevation,tipInsetOverride:pose.inset,updatesCamera:false)
                            if f>26350 {
                                marks=[(vec(pose.contact),"皮头打点",ice,210,-124)]
                                title="红点是球身标记"
                            }
                        }
                    }
                    if hideStick { scene.hideCueStick() }
                    if main { white.position=SCNVector3(candidate ?? origin) }
                    ghost.isHidden = !showGhost
                    for n in extras { n.isHidden = !showGhost }
                    line.isHidden = !showLine; other.isHidden = !showWrong; pot.isHidden = !showPot
                    SCNTransaction.begin()
                    SCNTransaction.disableActions=true
                    camera.fieldOfView=CGFloat(fov)
                    node.simdPosition=eye
                    node.look(at:SCNVector3(look),up:SCNVector3(up),localFront:SCNVector3(0,0,-1))
                    SCNTransaction.commit()
                    SCNTransaction.flush()
                    if frames.isEmpty { for _ in 0..<3 { _=image(0) } }
                    let picture=image(Double(frames.count)/60)
                    let center=pixel(node.convertPosition(SCNVector3(0,0,-1),to:nil))
                    XCTAssertEqual(center[0],960,accuracy:0.1)
                    XCTAssertEqual(center[1],540,accuracy:0.1)
                    XCTAssertFalse(camera.usesOrthographicProjection)
                    let text=lines.first { ($0["start"] as! Int)<=f && f<($0["end"] as! Int) }?["text"] as? String
                    let annotated=canvas.image { ctx in
                        picture.draw(at:.zero)
                        let cg=ctx.cgContext
                        func shade(_ x:CGFloat,_ y:CGFloat,_ r:CGFloat,_ opacity:CGFloat) {
                            let ramp=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),
                                colors:[UIColor.black.withAlphaComponent(opacity).cgColor,UIColor.clear.cgColor] as CFArray,
                                locations:[0,1])!
                            let at=CGPoint(x:x,y:y)
                            cg.drawRadialGradient(ramp,startCenter:at,startRadius:0,endCenter:at,endRadius:r,options:[])
                        }
                        shade(210,48,565,0.55)
                        if text != nil {
                            let ramp=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),
                                colors:[UIColor.clear.cgColor,UIColor.black.withAlphaComponent(0.69).cgColor] as CFArray,
                                locations:[0,1])!
                            cg.drawLinearGradient(ramp,start:CGPoint(x:0,y:844),end:CGPoint(x:0,y:1080),options:[])
                        }
                        cg.setShadow(offset:CGSize(width:0,height:2),blur:6,color:UIColor.black.withAlphaComponent(0.72).cgColor)
                        func label(_ str:String,_ x:CGFloat,_ y:CGFloat,_ size:CGFloat,_ color:UIColor,_ align:CGFloat=0) {
                            let style:[NSAttributedString.Key:Any]=[.font:UIFont.systemFont(ofSize:size,weight:.semibold),.foregroundColor:color]
                            let w=(str as NSString).size(withAttributes:style).width
                            let pos=x-align*w
                            XCTAssertGreaterThanOrEqual(pos,20)
                            XCTAssertLessThanOrEqual(pos+w,1900)
                            (str as NSString).draw(at:CGPoint(x:pos,y:y),withAttributes:style)
                        }
                        label(chapter,76,56,32,amber)
                        label(title,74,103,49,.white)
                        for (pt,str,col,dx,dy) in marks {
                            let v=pixel(SCNVector3(pt))
                            let x=CGFloat(v[0]),y=CGFloat(v[1])
                            cg.setFillColor(col.cgColor)
                            cg.fillEllipse(in:CGRect(x:x-9,y:y-9,width:18,height:18))
                            if !str.isEmpty {
                                cg.setStrokeColor(col.cgColor)
                                cg.setLineWidth(3)
                                cg.move(to:CGPoint(x:x,y:y))
                                cg.addLine(to:CGPoint(x:x+dx,y:y+dy))
                                cg.strokePath()
                                label(str,x+dx+(dx>0 ? 12 : -12),y+dy-28,42,col,dx>0 ? 0 : 1)
                            }
                        }
                        if let text { label(text,960,943,48,.white,0.5) }
                    }
                    if keys.contains(f) {
                        try XCTUnwrap(annotated.pngData()).write(to:directory.appendingPathComponent("still-\(f).png"))
                    }
                    if let writer { try writer.append(XCTUnwrap(annotated.cgImage)) }
                    let row:Row=["frame":f,"time":time,"rig":rig,"eye":xyz(node.position),"focus":xyz(SCNVector3(look)),
                                 "fov":camera.fieldOfView,"ortho":camera.usesOrthographicProjection,
                                 "cue":xyz(white.position),"target":xyz(black.position),"cuePx":pixel(white.position),
                                 "targetPx":pixel(black.position),"ghost":showGhost]
                    frames.append(row)
                }
                if f%12 == 0 { await Task.yield() }
            }
        }
        try await writer?.finish()
        let meta:Row=["id":id,"side":side,"shaft":xz(SCNVector3(axis)),"strike":xyz(strike),"event":hit,
                      "launch":launch,"frames":frames,"spans":spans.map{[$0.lowerBound,$0.upperBound]},
                      "seconds":Date().timeIntervalSince(began)]
        try encoded(meta).write(to:directory.appendingPathComponent("lesson.json"),options:.atomic)
    }
}
