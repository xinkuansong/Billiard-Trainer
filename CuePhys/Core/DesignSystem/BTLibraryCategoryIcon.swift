import SwiftUI

/// Shared classification symbols for the Drill Library and Practice home pages.
/// Vector paths match the approved 2026-12-08 comparison sheet.
enum BTLibraryCategorySymbol: String, CaseIterable {
    case all
    case fundamentals = "basics"
    case accuracy
    case positioning = "position"
    case cueAction = "stroke"
    case separation
    case forceControl = "power"
    case specialShots = "special"
    case combined = "formation"
    case cueControl = "control"
    case advanced
    case strategy

    init(category: DrillCategory) {
        switch category {
        case .fundamentals: self = .fundamentals
        case .accuracy: self = .accuracy
        case .cueAction: self = .cueAction
        case .separation: self = .separation
        case .positioning: self = .positioning
        case .forceControl: self = .forceControl
        case .specialShots: self = .specialShots
        case .combined: self = .combined
        }
    }

    var assetName: String { "libraryCategory_" + rawValue }
}

struct BTLibraryCategoryIcon: View {
    let symbol: BTLibraryCategorySymbol
    var isSelected = true

    var body: some View {
        Image(symbol.assetName)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .foregroundStyle(isSelected ? Color.btPrimary : Color.btTextSecondary)
            .frame(width: 22, height: 22)
            // The containing sidebar item or section header supplies the title.
            .accessibilityHidden(true)
    }
}
