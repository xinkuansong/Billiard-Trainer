import SwiftUI

struct BTSpatialElevationWheel:View {
    @Environment(\.cueLanguage) private var language
    @Environment(\.teachingInstrumentActivity) private var reportActivity
    let value:Double
    let enabled:Bool
    let width:CGFloat
    let onNudge:(Float)->Void
    var identifier = "masseJump.elevation"
    private var angle: String { String(Int(value.rounded())) }
    var body:some View {
        VStack(spacing:0) {
            BTAimWheel(onNudge:onNudge,degreesPerPoint:0.20,degreeHapticEnabled:false,travelHapticEnabled:true,
                onDragActiveChanged:{ reportActivity?($0) },visibleWidth:18,showsDirectionLabel:false)
                .frame(width:32,height:width)
                .rotationEffect(.degrees(90))
                .frame(width:width,height:32)
                .accessibilityLabel(language.text(.layoutElevate))
                .accessibilityValue(language.text(.tableElevationValue).replacingOccurrences(of: "{angle}", with: angle))
                .accessibilityHint(language.text(.tableElevationHint))
                .accessibilityIdentifier(identifier)
            ViewThatFits(in: .horizontal) {
                Text(language.text(.tableElevation).replacingOccurrences(of: "{angle}", with: angle)).fixedSize()
                Text("\(angle)°")
            }.font(.btMicro).monospacedDigit().foregroundStyle(.white)
        }
            .frame(width:width).disabled(!enabled).opacity(enabled ? 1 : 0.3)
            .freeControlItem("shot.elevation", key: .layoutElevate)
    }
}
