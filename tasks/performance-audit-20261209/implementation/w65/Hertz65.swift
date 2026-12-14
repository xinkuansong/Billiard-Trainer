import Foundation
// Virtual clock. One unit = 1/3 microsecond, exactly 25,000 units per 120 Hz tick.
@main struct Hertz65 {
    static func main() {
        for cost in [24000,25000,30000] {
            for first in [false,true] {
                let slot=Wake65<Int,Int>()
                var end:Int?=nil, updates=0
                var accepted:[Int]=[]
                func claim(_ time:Int) {
                    accepted.append(slot.claim())
                    end=time+cost
                }
                func finish(_ time:Int) {
                    end=nil
                    if slot.finish() {claim(time)}
                }
                for tick in 0..<1200 {
                    let now=tick*25000
                    while let t=end,t<now || (first && t==now) {finish(t)}
                    updates+=1
                    if slot.offer(updates,group:tick==0 ? nil:1) {claim(now)}
                }
                while let t=end {finish(t)}
                let c=slot.counters()
                precondition(c["pending"]==0 && c["scheduled"]==0)
                precondition(accepted.count+c["folded"]! == updates && accepted.last==updates)
                precondition(zip(accepted,accepted.dropFirst()).allSatisfy { $0 < $1 })
                if cost<=25000 {precondition(accepted==Array(1...updates))}
                print("costTicks=\(cost) finishFirst=\(first) offered=\(updates) claimed=\(accepted.count) folded=\(c["folded"]!) last=\(accepted.last!)")
            }
        }
    }
}
