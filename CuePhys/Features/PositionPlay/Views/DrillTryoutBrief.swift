import SwiftUI

//
//  DrillTryoutBrief.swift
//  CuePhys
//
//  动作库试打模式进场说明卡（方案 20260709-动作库试打模式 §1.8）。
//
//  三行内容全部从既有 drill JSON 字段自动生成（硬约束：不新增文案字段）：
//  - 局面目标：`shotIntent.shots[0].pocket`（或 `animation.pocket` 兜底）+ 多杆补充。
//  - 训练重点：`coachingPoints[0]`，按当前球桌朝向显示。
//  - 参考打法：velocity/spin 转人话（与既有力度档名 `PowerDisplay.name`、
//    打点语义同口径）；无 shotIntent 的 drill 省略此行。
//  明确不放 `standardCriteria`（实球计分口径，无计分模式下有误导）。
//
//  交互红线（守住「不做预览页」拍板）：非 modal、无确认按钮、不阻断操作；
//  首次交互自动淡出或点卡关闭；顶栏 info 图标可召回。
//

// MARK: - Content generator

enum DrillTryoutBrief {

    struct Line: Identifiable {
        let label: String
        let text: String
        var id: String { label }
    }

    /// 三行说明（缺素材的行自动省略，至少含「局面目标」）。
    /// 有出片序列球形（D4，与视频示范同源）时局面目标/参考打法取序列首杆真实参数；
    /// 无序列 drill 走原 shotIntent 路径。
    static func lines(for drill: DrillContent,
                      formation: DrillTryoutFormation? = nil,
                      orientation: PocketDisplay.Orientation,
                      language: CueLanguage = .simplified) -> [Line] {
        var lines = [Line(label: language.text(.tryoutGoal),
                          text: goalText(for: drill, formation: formation, orientation: orientation, language: language))]
        if let focus = drill.coachingPoints.first, !focus.isEmpty {
            let localized = CueDrillText.resolve(drill: drill, language: language).details(for: orientation)
            let point = localized?.coachingPoints.first ?? DrillCopyDisplay.text(focus,
                drillID: drill.id, field: "coachingPoints[0]", orientation: orientation)
            lines.append(Line(label: language.text(.tryoutFocus), text: point))
        }
        if let shot = formation?.firstShot, !shot.isFree {
            lines.append(Line(label: language.text(.tryoutSetup), text: referenceText(
                velocity: shot.velocity, spinX: shot.spinX, spinY: shot.spinY, language: language)))
        } else if formation == nil, let shot = drill.shotIntent?.shots.first {
            lines.append(Line(label: language.text(.tryoutSetup), text: referenceText(for: shot, language: language)))
        }
        return lines
    }

    /// A legacy animation pocket alone does not establish the ball's teaching role.
    static func goalText(for drill: DrillContent,
                         formation: DrillTryoutFormation? = nil,
                         orientation: PocketDisplay.Orientation,
                         language: CueLanguage = .simplified) -> String {
        if let formation {
            return goalText(forFormation: formation, orientation: orientation,
                            mode: formationMode(for: drill, formation: formation), language: language)
        }
        var parts = [drill.shotIntent?.shots.first.flatMap {
            potGoal($0.pocket, orientation: orientation, language: language)
        } ?? language.text(.tryoutFollow)]
        if let count = drill.shotIntent?.shots.count, count > 1 {
            parts.append(language.countText(.tryoutShotCount, count))
        }
        return parts.joined(separator: language == .english ? " · " : "；")
    }

    private static func potGoal(_ id: String, orientation: PocketDisplay.Orientation,
                                language: CueLanguage) -> String? {
        let pocket = PocketDisplay.name(id: id, orientation: orientation, language: language)
        guard pocket != "—" else { return nil }
        return language.text(.tryoutPot).replacingOccurrences(of: "{pocket}", with: pocket)
    }

    /// Ignore free-aim and missing-target pockets. Retain the actual formation count and dose contract.
    static func goalText(forFormation formation: DrillTryoutFormation,
                         orientation: PocketDisplay.Orientation,
                         mode: DrillContent.DoseMode? = nil,
                         language: CueLanguage = .simplified) -> String {
        var parts: [String] = []
        if let shot = formation.firstShot, !shot.isFree, !shot.targetKey.isEmpty,
           let goal = potGoal(shot.pocket, orientation: orientation, language: language) {
            parts.append(goal)
        }
        if formation.stepCount > 1 {
            let key: CueLanguage.Key
            switch mode {
            case .sequence: key = .tryoutContinuous
            case .repetition: key = .tryoutRepeat
            case nil: key = .tryoutShotCount
            }
            parts.append(language.countText(key, formation.stepCount))
        }
        if parts.isEmpty { return language.text(.tryoutPractice) }
        return parts.joined(separator: language == .english ? " · " : "；")
    }

    /// Match authored training semantics, not physical board equality: a continuous
    /// cue-ball drill may restore its target after every shot. Unknown tokens stay neutral.
    static func formationMode(for drill: DrillContent,
                              formation: DrillTryoutFormation) -> DrillContent.DoseMode? {
        let matches = (drill.sets.perFormation ?? []).filter { $0.token == formation.token }
        return matches.count == 1 ? matches.first?.mode : nil
    }

    /// 参考打法：力度档（`PowerDisplay.name` 同口径）+ 杆法用语。
    static func referenceText(for shot: ShotIntent.Shot, language: CueLanguage = .simplified) -> String {
        referenceText(velocity: shot.velocity,
                      spinX: shot.spin?.x ?? 0, spinY: shot.spin?.y ?? 0, language: language)
    }

    /// 参考打法（通用入口）：`PlannedShot` 与 `ShotIntent.Spin` 打点符号语义一致
    /// （x +左塞/−右塞，y +高杆/−低杆），两路共用。
    static func referenceText(velocity: Double, spinX: Double, spinY: Double,
                              language: CueLanguage = .simplified) -> String {
        "\(powerPhrase(velocity, language: language)) · \(spinPhrase(x: spinX, y: spinY, language: language))"
    }

    static func powerPhrase(_ velocity: Double, language: CueLanguage) -> String {
        guard language != .simplified else { return powerPhrase(velocity) }
        return PowerDisplay.name(velocity, words: language.powerWords)
    }

    static func spinPhrase(x: Double, y: Double, language: CueLanguage) -> String {
        let original = spinPhrase(x: x, y: y)
        guard language != .simplified else { return original }
        return TrainingFixedTip.allCases.first { $0.label == original }?.displayLabel(in: language) ?? original
    }

    /// 力度档名转人话（口径 = `PowerDisplay.name` 的五档分桶）。
    static func powerPhrase(_ velocity: Double) -> String {
        switch PowerDisplay.name(velocity) {
        case "轻推": return "轻推"
        case "轻":   return "小力度"
        case "中":   return "中等力度"
        case "中大": return "中大力度"
        default:     return "大力"
        }
    }

    /// 打点转杆法用语（与 `BTSpinMiniIcon`/`ShotIntent.Spin` 语义同口径：
    /// y +高杆/−低杆，x +左塞/−右塞；幅值 < 0.05R 视为中心）。
    static func spinPhrase(x: Double, y: Double) -> String {
        let threshold = 0.05
        var parts: [String] = []
        if y > threshold { parts.append("高杆") } else if y < -threshold { parts.append("低杆") }
        if x > threshold { parts.append("左塞") } else if x < -threshold { parts.append("右塞") }
        return parts.isEmpty ? "中杆" : parts.joined()
    }
}

// MARK: - Card view

/// 半透明说明卡：贴球桌上方淡入，点卡或首次交互淡出。
struct DrillTryoutBriefCard: View {
    @Environment(\.cueLanguage) private var language
    @Environment(\.pocketDisplayOrientation) private var pocketOrientation
    let drill: DrillContent
    /// 出片序列球形（D4）：非 nil 时局面目标/参考打法取序列首杆真实参数。
    var formation: DrillTryoutFormation?
    /// 卡底部一行提示（D3 首次手势提示挂载位；nil 不显示）。
    var footnote: String?
    let onClose: () -> Void

    var body: some View {
        let lines = DrillTryoutBrief.lines(for: drill, formation: formation, orientation: pocketOrientation, language: language)
        ViewThatFits(in: .vertical) {
            details(lines).fixedSize(horizontal: false, vertical: true)
            ScrollView { details(lines) }.scrollBounceBehavior(.basedOnSize)
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.md)
        .btHudGlass(in: RoundedRectangle(cornerRadius: BTRadius.md, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: BTRadius.md, style: .continuous))
        .onTapGesture { onClose() }
        .accessibilityIdentifier("tryout.briefCard")
    }

    private func details(_ lines: [DrillTryoutBrief.Line]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            ForEach(lines) { line in
                HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                    Text(line.label)
                        .font(.btCaption2)
                        .fontWeight(.semibold)
                        .foregroundStyle(.white.opacity(0.9))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(width: 52, alignment: .leading)
                    Text(line.text)
                        .font(.btCaption)
                        .fontWeight(.medium)
                        .foregroundStyle(.white.opacity(0.92))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if let footnote {
                Text(footnote)
                    .font(.btMicro)
                    .foregroundStyle(.white.opacity(0.55))
                    .padding(.top, 2)
            }
        }
    }
}
