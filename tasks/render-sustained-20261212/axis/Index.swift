// Sync-only benchmark: every previous Metal command has completed before replace().
final class AxisIndex {
    static let widthX = 318, widthZ = 159
    static let cells = widthX + widthZ
    let texture: MTLTexture
    var words = [UInt16](repeating: 0, count: cells*8)
    var previous = [V]()
    var uploads = 0, updates = 0
    var enabled = false
    init() throws {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba16Unorm,
                     width:Self.cells*2,height:1,mipmapped:false)
        d.storageMode = .shared
        d.usage = .shaderRead
        texture = try unwrap(device.makeTexture(descriptor:d), "index texture")
    }
    func send() {
        words.withUnsafeBytes {
            texture.replace(region:MTLRegionMake2D(0,0,Self.cells*2,1),mipmapLevel:0,
                            withBytes:$0.baseAddress!,bytesPerRow:$0.count)
        }
        uploads += 1
    }
    func update(_ balls:[V]) {
        precondition(balls.count == 16)
        guard enabled && balls != previous else { return }
        for i in balls.indices where previous.isEmpty || balls[i] != previous[i] {
            let bit = UInt16(1) << i
            updates += 1
            if !previous.isEmpty && previous[i].w != 0 {
                stamp(previous[i],bit,false)
            }
            if balls[i].w != 0 { stamp(balls[i],bit,true) }
        }
        if CommandLine.arguments[5]=="validate" || previous.isEmpty {
          for (i,b) in balls.enumerated() where b.w==0.85 && abs(b.z-0.028575)<=0.0000001 {
            let bit=UInt16(1)<<i
            let selected=words.lazy.filter{ $0 & bit != 0 }.count
            precondition(selected>0 && selected<words.count/2)
            print("active interval",i,selected,words.count)
          }
        }
        previous = balls
        send()
    }
    func stamp(_ b:V, _ bit:UInt16, _ add:Bool) {
        guard b.w == 0.85 && abs(b.z-0.028575)<=0.0000001 && abs(b.x) <= 1.27 && abs(b.y) <= 0.635 else {
            for j in words.indices { words[j] = add ? words[j] | bit : words[j] & ~bit }
            return
        }
        let r = 0.028575 + 0.00002 + 0.0001
        let h = Double(b.z), dh = 2.2-h, k = sqrt(6.45159980621338/(32*3.14159265))
        let a = dh*dh-(r+k)*(r+k)
        let q = (h*dh+r*(r+k))/a
        let r2 = r*r-h*h+a*q*q
        for axis in 0..<2 {
            let base = axis == 0 ? 0:Self.widthX
            let count = axis == 0 ? Self.widthX:Self.widthZ
            let shift = axis == 0 ? 1.27:0.635
            let extent = axis == 0 ? 2.5399999618530273:1.2699999809265137
            let center = Double(b[axis])
            for lane in 0..<8 {
                let delta = extent*((Double(lane)+0.5)/4-1) - center
                let mid = center-q*delta+shift
                let span = sqrt(r2*(1+delta*delta/a))
                let lo = max(0,Int(floor((mid-span)*125)))
                let hi = min(count-1,Int(floor((mid+span)*125)))
                if lo > hi { continue }
                for cell in lo...hi {
                    let j = (base+cell)*8+lane
                    words[j] = add ? words[j] | bit : words[j] & ~bit
                }
            }
        }
    }
}
let axisIndex = try AxisIndex()
