import SwiftUI

// MARK: - Color tokens（用于 Color(...) 调用场景）

extension Color {
    static let btGenderMale = Color(uiColor: .systemBlue)
    static let btGenderFemale = Color(uiColor: .systemPink)
    static let btFavorite = Color(uiColor: .systemPink)
    static let btProfileInformation = Color("btOverviewDuration")
    static let btProfileSecurity = Color("btProfileSecurity")
    static let btProfileSettings = Color("btProfileSettings")
    static let btProfileAbout = Color("btProfileAbout")
    static let btPracticeBadgeBackground = Color("btPracticeBadgeBackground")
    static let btPracticeBadgeForeground = Color("btPracticeBadgeForeground")
    static let btJournalPaper = Color("btJournalPaper")
    static let btOverviewDays = Color("btOverviewDays")
    static let btOverviewDuration = Color("btOverviewDuration")
    static let btOverviewStreak = Color("btOverviewStreak")
    static let btPrimary        = Color("btPrimary")
    static let btPrimaryMuted   = Color("btPrimaryMuted")
    static let btAccent         = Color("btAccent")
    static let btPremiumForeground = Color("btPremiumForeground")
    static let btPremiumOnDark = Color("btPremiumOnDark")
    static let btPremiumSurface = Color("btPremiumSurface")
    static let btProButtonBackground = Color("btProButtonBackground")
    static let btProButtonForeground = Color("btProButtonForeground")
    static let btPremiumBorder = Color("btPremiumBorder")
    static let btTeachingGuide = Color("btTeachingGuide")
    static let btPhysicsAdjustable = Color("btPhysicsAdjustable")
    static let btBrandSignature = Color("btBrandSignature")
    static let btDataSecondary = Color("btDataSecondary")
    static let btSuccess        = Color("btSuccess")
    static let btWarning        = Color("btWarning")
    static let btDestructive    = Color("btDestructive")
    static let btBG             = Color("btBG")
    static let btBGSecondary    = Color("btBGSecondary")
    static let btSurface        = Color("btBGSecondary")
    static let btBGTertiary     = Color("btBGTertiary")
    static let btBGQuaternary   = Color("btBGQuaternary")
    static let btText           = Color("btText")
    static let btTextSecondary  = Color("btTextSecondary")
    /// Small explanatory copy on opaque list and grouped backgrounds.
    static let btTextAnnotation = Color.btText.opacity(0.72)
    static let btTextTertiary   = Color("btTextTertiary")
    static let btSeparator      = Color("btSeparator")
    static let btTableFelt      = Color("btTableFelt")
    static let btTableCushion   = Color("btTableCushion")
    static let btTablePocket    = Color("btTablePocket")
    static let btBallCue        = Color("btBallCue")
    static let btBallTarget     = Color("btBallTarget")
    static let btPathCue        = Color("btPathCue")
    static let btPathTarget     = Color("btPathTarget")

    // MARK: Filter chip（SPEC §6.3 / §7；F-TR-07 / F-DL-04 / F-ST-07）
    /// Light 选中填充 `#1C1C1E`（训练首页筛选 Chip，SPEC §7；色值锁定勿改品牌绿）。
    static let btChipActiveFillLight = Color(red: 0x1C / 255.0, green: 0x1C / 255.0, blue: 0x1E / 255.0)
    /// Dark 选中填充 `#F2F2F7`（SPEC §6.3）。
    static let btChipActiveFillDark = Color(red: 0xF2 / 255.0, green: 0xF2 / 255.0, blue: 0xF7 / 255.0)

    // MARK: Chart（F-ST-07：Light/Dark 统一系列色，禁球色/accent 分叉）
    static let btChartSeries = Color.btAccent

    // MARK: PlanThree ①②③ 角色 chrome（F-PP-09；就地命名，勿扩信号色语义）
    static var btPlanRole1: Color { BallRoleStyle.current.color }
    static var btPlanRole2: Color { BallRoleStyle.next.color }
    static var btPlanRole3: Color { BallRoleStyle.upcoming.color }
}

// MARK: - ShapeStyle extensions（使 .btXxx 在 foregroundStyle / background 上下文中可用）

extension ShapeStyle where Self == Color {
    static var btFavorite: Color { Color.btFavorite }
    static var btPrimary:       Color { Color("btPrimary") }
    static var btPrimaryMuted:  Color { Color("btPrimaryMuted") }
    static var btAccent:        Color { Color("btAccent") }
    static var btPremiumForeground: Color { Color("btPremiumForeground") }
    static var btPremiumOnDark: Color { Color("btPremiumOnDark") }
    static var btPremiumSurface: Color { Color("btPremiumSurface") }
    static var btProButtonBackground: Color { Color("btProButtonBackground") }
    static var btProButtonForeground: Color { Color("btProButtonForeground") }
    static var btPremiumBorder: Color { Color("btPremiumBorder") }
    static var btTeachingGuide: Color { Color("btTeachingGuide") }
    static var btPhysicsAdjustable: Color { Color("btPhysicsAdjustable") }
    static var btBrandSignature: Color { Color("btBrandSignature") }
    static var btDataSecondary: Color { Color("btDataSecondary") }
    static var btSuccess:       Color { Color("btSuccess") }
    static var btWarning:       Color { Color("btWarning") }
    static var btDestructive:   Color { Color("btDestructive") }
    static var btBG:            Color { Color("btBG") }
    static var btBGSecondary:   Color { Color("btBGSecondary") }
    static var btSurface:       Color { Color("btBGSecondary") }
    static var btBGTertiary:    Color { Color("btBGTertiary") }
    static var btBGQuaternary:  Color { Color("btBGQuaternary") }
    static var btText:          Color { Color("btText") }
    static var btTextSecondary: Color { Color("btTextSecondary") }
    static var btTextAnnotation: Color { Color.btTextAnnotation }
    static var btTextTertiary:  Color { Color("btTextTertiary") }
    static var btSeparator:     Color { Color("btSeparator") }
    static var btTableFelt:     Color { Color("btTableFelt") }
    static var btTableCushion:  Color { Color("btTableCushion") }
    static var btTablePocket:   Color { Color("btTablePocket") }
    static var btBallCue:       Color { Color("btBallCue") }
    static var btBallTarget:    Color { Color("btBallTarget") }
    static var btPathCue:       Color { Color("btPathCue") }
    static var btPathTarget:    Color { Color("btPathTarget") }
    static var btChipActiveFillLight: Color { Color.btChipActiveFillLight }
    static var btChipActiveFillDark:  Color { Color.btChipActiveFillDark }
    static var btChartSeries:   Color { Color.btChartSeries }
    static var btPlanRole1:     Color { Color.btPlanRole1 }
    static var btPlanRole2:     Color { Color.btPlanRole2 }
    static var btPlanRole3:     Color { Color.btPlanRole3 }
}

// MARK: - Hex Init

extension Color {
    init(hex: UInt, opacity: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

// MARK: - Token Swatch Preview

private struct ColorSwatch: View {
    let name: String
    let color: Color

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 6)
                .fill(color)
                .frame(width: 44, height: 44)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.btSeparator, lineWidth: 0.5)
                )
            Text(name)
                .font(.btFootnote)
                .foregroundStyle(.btText)
            Spacer()
        }
    }
}

private struct TokenSwatchSection: View {
    let title: String
    let tokens: [(String, Color)]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.btHeadline)
                .foregroundStyle(.btText)
                .padding(.bottom, 4)
            ForEach(tokens, id: \.0) { name, color in
                ColorSwatch(name: name, color: color)
            }
        }
    }
}

#Preview("Token Swatch") {
    ScrollView {
        VStack(alignment: .leading, spacing: 24) {
            TokenSwatchSection(title: "Brand & Semantic", tokens: [
                ("btPrimary", .btPrimary),
                ("btPrimaryMuted", .btPrimaryMuted),
                ("btAccent", .btAccent),
                ("btPremiumForeground", .btPremiumForeground),
                ("btPremiumOnDark", .btPremiumOnDark),
                ("btPremiumSurface", .btPremiumSurface),
                ("btPremiumBorder", .btPremiumBorder),
                ("btTeachingGuide", .btTeachingGuide),
                ("btPhysicsAdjustable", .btPhysicsAdjustable),
                ("btBrandSignature", .btBrandSignature),
                ("btDataSecondary", .btDataSecondary),
                ("btSuccess", .btSuccess),
                ("btWarning", .btWarning),
                ("btDestructive", .btDestructive),
            ])
            TokenSwatchSection(title: "Backgrounds", tokens: [
                ("btBG", .btBG),
                ("btBGSecondary", .btBGSecondary),
                ("btBGTertiary", .btBGTertiary),
                ("btBGQuaternary", .btBGQuaternary),
            ])
            TokenSwatchSection(title: "Text & Separator", tokens: [
                ("btText", .btText),
                ("btTextSecondary", .btTextSecondary),
                ("btTextTertiary", .btTextTertiary),
                ("btSeparator", .btSeparator),
            ])
            TokenSwatchSection(title: "Table", tokens: [
                ("btTableFelt", .btTableFelt),
                ("btTableCushion", .btTableCushion),
                ("btTablePocket", .btTablePocket),
                ("btBallCue", .btBallCue),
                ("btBallTarget", .btBallTarget),
                ("btPathCue", .btPathCue),
                ("btPathTarget", .btPathTarget),
            ])
        }
        .padding()
    }
    .background(Color.btBG)
}

#Preview("Token Swatch Dark") {
    ScrollView {
        VStack(alignment: .leading, spacing: 24) {
            TokenSwatchSection(title: "Brand & Semantic", tokens: [
                ("btPrimary", .btPrimary),
                ("btPrimaryMuted", .btPrimaryMuted),
                ("btAccent", .btAccent),
                ("btPremiumForeground", .btPremiumForeground),
                ("btPremiumOnDark", .btPremiumOnDark),
                ("btPremiumSurface", .btPremiumSurface),
                ("btPremiumBorder", .btPremiumBorder),
                ("btTeachingGuide", .btTeachingGuide),
                ("btPhysicsAdjustable", .btPhysicsAdjustable),
                ("btBrandSignature", .btBrandSignature),
                ("btDataSecondary", .btDataSecondary),
                ("btSuccess", .btSuccess),
                ("btWarning", .btWarning),
                ("btDestructive", .btDestructive),
            ])
            TokenSwatchSection(title: "Backgrounds", tokens: [
                ("btBG", .btBG),
                ("btBGSecondary", .btBGSecondary),
                ("btBGTertiary", .btBGTertiary),
                ("btBGQuaternary", .btBGQuaternary),
            ])
            TokenSwatchSection(title: "Text & Separator", tokens: [
                ("btText", .btText),
                ("btTextSecondary", .btTextSecondary),
                ("btTextTertiary", .btTextTertiary),
                ("btSeparator", .btSeparator),
            ])
            TokenSwatchSection(title: "Table", tokens: [
                ("btTableFelt", .btTableFelt),
                ("btTableCushion", .btTableCushion),
                ("btTablePocket", .btTablePocket),
                ("btBallCue", .btBallCue),
                ("btBallTarget", .btBallTarget),
                ("btPathCue", .btPathCue),
                ("btPathTarget", .btPathTarget),
            ])
        }
        .padding()
    }
    .background(Color.btBG)
    .preferredColorScheme(.dark)
}


/// Relative shot roles. Physical ball colors and trajectory semantics are separate.
/// Fixed sRGB assets keep the same roles on the always-dark table in either app theme.
enum BallRoleStyle: Int, CaseIterable {
    case current, next, upcoming
    var assetName: String { ["btBallRoleCurrent", "btBallRoleNext", "btBallRoleUpcoming"][rawValue] }
    var color: Color { Color(assetName) }
    var uiColor: UIColor { UIColor(named: assetName)! }
    var label: String { ["当前球", "下一球", "后续球"][rawValue] }
    var symbol: String { ["①", "②", "③"][rawValue] }
    var dash: [CGFloat] { self == .upcoming ? [3, 3] : [] }
}
