import CryptoKit
import Combine

private enum TickProbe44 {
    static let isolated = ProcessInfo.processInfo.arguments.contains("-w44Marks")
    @MainActor static func pixels() -> [[String:Any]] {
        func render<V: View>(_ view: V, _ size: CGSize, _ scheme: ColorScheme, _ scale: CGFloat) -> (Int,Int,Data)? {
            let r = ImageRenderer(content: view.padding(.vertical,4).frame(width:size.width,height:size.height)
                .environment(\.colorScheme,scheme).environment(\.displayScale,scale))
            r.scale = scale
            guard let image = r.cgImage else {return nil}
            let w=image.width,h=image.height
            var data=Data(count:w*h*4)
            let ok=data.withUnsafeMutableBytes { buf -> Bool in
                guard let ctx=CGContext(data:buf.baseAddress,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,
                      space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else{return false}
                ctx.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
                return true
            }
            guard ok && data.contains(where:{$0 != 0}) else {return nil}
            return (w,h,data)
        }
        func original(_ range: ClosedRange<Double>,_ step: Double,_ compact: Bool) -> some View {
ORIGINAL
        }
        var cases=[[String:Any]]()
        for (i,size) in [CGSize(width:28,height:152),CGSize(width:30,height:195.5),CGSize(width:44,height:250),CGSize(width:24,height:108)].enumerated() {
            for scheme in [ColorScheme.light,.dark] {
                for scale:CGFloat in [2,3] {
                    let compact = i != 2
                    let step:Double = i == 3 ? 0.2 : 0.1
                    let range:ClosedRange<Double> = i==1 ? BreakFlowRunner.breakVelocityRange : ShotTuning.velocityRange
                    let a=render(original(range,step,compact),size,scheme,scale)
                    let b=render(BTPowerScaleMarks(range:range, step:step, compact:compact).equatable(),size,scheme,scale)
                    var row:[String:Any]=["i":i,"dark":scheme == .dark,"scale":scale,"same":false]
                    if let a,let b {
                        row["old"]=[a.0,a.1];row["new"]=[b.0,b.1]
                        row["oldSHA"]=Data(SHA256.hash(data:a.2)).base64EncodedString()
                        row["newSHA"]=Data(SHA256.hash(data:b.2)).base64EncodedString()
                        row["same"] = a.0 == b.0 && a.1 == b.1 && a.2 == b.2
                    }
                    cases.append(row)
                }
            }
        }
        return cases
    }
}

enum Draw44 {
    @MainActor static var observers = Set<AnyCancellable>()
    @MainActor static func listen(_ vm: PositionPlayViewModel) {
        vm.objectWillChange.sink { _ in note("publish") }.store(in:&observers)
        vm.$freeAimDir.dropFirst().sink { _ in note("aim") }.store(in:&observers)
        vm.$isComputing.dropFirst().sink { v in note(v ? "busy" : "ready") }.store(in:&observers)
        vm.$isFeasible.dropFirst().sink { v in note(v ? "valid" : "invalid") }.store(in:&observers)
    }
    static func note(_ name:String){
        let mark=Mark36()
        guard mark.started>0 else{return}
        LampMotion.shared.log(["k":"ui44","name":name,"t":mark.started,"main":Thread.isMainThread])
    }
    static func drawn(_ mark:Mark36,_ name:String,_ size:CGSize,_ parameters:[Double]){
        guard mark.started>0 else{return}
        let end=CACurrentMediaTime()
        let cost=Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)-mark.cpu)/1e6
        LampMotion.shared.log(["k":"canvas44","name":name,"t":mark.started,"end":end,"cpu":cost,
            "main":Thread.isMainThread,"size":[size.width,size.height],"values":parameters])
    }
    @MainActor static func done() {
        observers.removeAll()
        LampMotion.shared.write("marks44",["isolated":TickProbe44.isolated,"cases":TickProbe44.isolated ? [] : TickProbe44.pixels()])
    }
}
