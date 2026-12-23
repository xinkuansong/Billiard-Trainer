import SwiftUI

/// 打点盘（可复用）：按真实物理比例画母球正面 + 打滑极限圈 + 皮头接触斑，拖动选择真实击球点。
///
/// 绑定的 `spinX/spinY` 存的是**杆坐标系中的真实接触点偏移/R**（= pooltool a,b，喂物理）：
/// - `spinX` 正 = 左塞（屏幕左）/ 负 = 右塞；`spinY` 正 = 高杆（屏幕上）/ 负 = 低杆。
/// - 皮头中心摆放 → 接触点经曲率拉心系数 `CuePhysics.tipContactPullFactor` 换算。
/// - 接触点偏移钳在 `CuePhysics.miscueLimitFraction`(0.5R)，超出即打滑（拖不出去）。
///
/// 与 `ShotSimulationView` 内的私有打点盘同源；抽出供走位编排器/训练页复用。
struct BTSpinPad: View {
    @Environment(\.cueLanguage) private var language
    @Binding var spinX: Double
    @Binding var spinY: Double
    /// 只读展示（序列演示）：仍按真实比例画打点，但不接受拖动改值。
    var isReadOnly = false
    /// 只选高低杆（加塞图谱）：拖动锁在竖轴，`spinX` 恒为 0。
    var locksSideSpin = false
    var strikeAccess: CueStrikeAccess? = nil
    /// Only the white disc changes opacity; markings and interaction remain intact.
    var discOpacity: Double = 1
    /// A host can submit both axes as one intent; nil preserves the binding behavior.
    var onSpinChange: ((Double, Double) -> Void)? = nil

    @State private var fixedBlockedCells:[CGPoint]=[]
    @State private var automaticMaskCache = SpinPadAutomaticMaskCache()
    @State private var dragSession: SpinPadDragSession?
    @GestureState private var dragIsActive = false

    private let miscue = Double(CuePhysics.miscueLimitFraction)
    private let tipRatio = Double(CuePhysics.tipDiameter / BallPhysics.diameter)
    private let pull = Double(CuePhysics.tipContactPullFactor)

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            let cx = geo.size.width / 2, cy = geo.size.height / 2
            // G16：白盘半径明显增大（卡片/盘区尺寸不变，仅收窄内边距使母球盘更大）；
            // 打滑极限虚线圈 / 皮头接触斑均以 ballR 为基准，随盘径等比放大。
            let inset: CGFloat = 2
            let ballR = size / 2 - inset
            let placementLimit = miscue / pull
            let placeX = spinX / pull, placeY = spinY / pull
            let dot = CGPoint(x: cx - CGFloat(placeX) * ballR,
                              y: cy - CGFloat(placeY) * ballR)
            let tipD = max(ballR * 2 * CGFloat(tipRatio), 8) * (isReadOnly ? 1 : 0.5)
            let miscueR = ballR * CGFloat(placementLimit)
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [.white, Color(white: 0.86)],
                                         center: .init(x: 0.38, y: 0.34),
                                         startRadius: 2, endRadius: ballR * 2))
                    .opacity(discOpacity)
                    .overlay(Circle().stroke(.white.opacity(0.5), lineWidth: 1))
                    .frame(width: ballR * 2, height: ballR * 2)
                    .position(x: cx, y: cy)
                Path { p in
                    p.move(to: CGPoint(x: cx, y: cy - ballR)); p.addLine(to: CGPoint(x: cx, y: cy + ballR))
                    p.move(to: CGPoint(x: cx - ballR, y: cy)); p.addLine(to: CGPoint(x: cx + ballR, y: cy))
                }
                .stroke(.black.opacity(0.14), lineWidth: 1)
                Circle()
                    .stroke(.black.opacity(0.32), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .frame(width: miscueR * 2, height: miscueR * 2)
                    .position(x: cx, y: cy)
                if !isReadOnly, let access = strikeAccess {
                    Path { path in
                        if access.fixedElevation != nil {
                            let step=miscue*2/32
                            for point in fixedBlockedCells {
                                path.addRect(CGRect(x:cx-CGFloat((point.x+step/2)/pull)*ballR,
                                    y:cy-CGFloat((point.y+step/2)/pull)*ballR,
                                    width:CGFloat(step/pull)*ballR+0.5,height:CGFloat(step/pull)*ballR+0.5))
                            }
                        } else {
                        let columns = SpinPadAutomaticMaskCache.columnCount
                        let step = miscue * 2 / Double(columns)
                        let minimums = automaticMaskCache.boundary(for: access).minimums
                        for column in 0..<columns {
                            let x = -miscue + (Double(column)+0.5)*step
                            let edge = sqrt(max(0,miscue*miscue-x*x))
                            let minimum = minimums[column]
                            let left = cx-CGFloat((x+step/2)/pull)*ballR
                            let top = cy-CGFloat(minimum/pull)*ballR
                            path.addRect(CGRect(x:left,y:top,width:CGFloat(step/pull)*ballR+0.5,
                                                height:CGFloat((minimum+edge)/pull)*ballR))
                        }
                        }
                    }
                    .fill(Color.black.opacity(0.48))
                    .clipShape(Circle().size(width: miscueR * 2, height: miscueR * 2)
                        .offset(x: cx-miscueR, y: cy-miscueR))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
                Circle()
                    .fill(Color.red)
                    .overlay(Circle().stroke(.white, lineWidth: 1.5))
                    .frame(width: tipD, height: tipD)
                    .position(dot)
                    .shadow(color: .black.opacity(0.35), radius: 2)
            }
            .contentShape(Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(language.text(.tableTipPad))
            .accessibilityValue(SpinDisplay.readout(spinX: spinX, spinY: spinY, words: language.tipWords))
            .accessibilityHint(isReadOnly ? language.text(.tableTipReadOnly) : language.text(.tableTipHint))
            .gesture(
                isReadOnly ? nil : DragGesture(minimumDistance: 0)
                    .updating($dragIsActive) { _, active, _ in active = true }
                    .onChanged { value in
                        var session = dragSession ?? SpinPadDragSession(
                            start: value.startLocation, initialPoint: dot)
                        let point = session.sample(value.location)
                        dragSession = session
                        if session.isFollowing {
                            apply(point, center: CGPoint(x: cx, y: cy), radius: ballR)
                        }
                    }
                    .onEnded { value in
                        if var session = dragSession {
                            let point = session.sample(value.location)
                            if session.isFollowing {
                                apply(point, center: CGPoint(x: cx, y: cy), radius: ballR)
                            } else if session.isTap {
                                apply(value.location, center: CGPoint(x: cx, y: cy), radius: ballR)
                            }
                        }
                        dragSession = nil
                    }
            )
            .onChange(of: dragIsActive) { _, active in
                if !active { dragSession = nil }
            }
            .onChange(of:strikeAccess?.geometryKey,initial:true) { _,_ in
                guard let access=strikeAccess,access.fixedElevation != nil else { fixedBlockedCells=[];return }
                let step=miscue*2/32
                fixedBlockedCells=(0..<32).flatMap { row in (0..<32).compactMap { column -> CGPoint? in
                    let x = -miscue+(Double(column)+0.5)*step, y = -miscue+(Double(row)+0.5)*step
                    guard x*x+y*y <= miscue*miscue else { return nil }
                    return access.isAvailable(spinX:x,spinY:y) ? nil : CGPoint(x:x,y:y)
                } }
            }
            .onDisappear { dragSession = nil }
        }
    }

    private func commitSpin(_ x: Double, _ y: Double) {
        if let onSpinChange { onSpinChange(x, y) }
        else { spinX = x; spinY = y }
    }

    private func apply(_ point: CGPoint, center: CGPoint, radius: CGFloat) {
        let requested = SpinPadMath.contact(at: point, center: center,
                                            radius: radius, locksSideSpin: locksSideSpin)
        if let access = strikeAccess {
            guard let allowed = access.constrained(spinX: requested.x, spinY: requested.y,
                                                   allowSideAdjustment: !locksSideSpin) else { return }
            commitSpin(allowed.x, allowed.y)
        } else {
            commitSpin(requested.x, requested.y)
        }
    }
}

/// One immutable boundary per pad. Only this non-observable holder is mutated
/// while forming the Path, so a cache miss is synchronous and never paints an
/// old boundary or publishes a second SwiftUI update. The fixed-angle grid is
/// intentionally owned by the existing fixedBlockedCells path above.
final class SpinPadAutomaticMaskCache {
    static let columnCount = 48

    final class Boundary {
        let minimums: [Double]
        fileprivate init(minimums: [Double]) { self.minimums = minimums }
    }

    private struct Key: Equatable {
        let geometry: [UInt32]
        let obstacles: [UInt32]
        let profile: [UInt32]
        let fixedElevation: UInt32?

        init?(_ access: CueStrikeAccess) {
            let geometry = [access.cue.x, access.cue.y, access.cue.z,
                            access.aim.x, access.aim.y, access.aim.z, access.surfaceY]
            guard geometry.allSatisfy(\.isFinite), access.fixedElevation?.isFinite != false else { return nil }
            var obstacles: [UInt32] = []
            obstacles.reserveCapacity(access.obstacles.count * 3)
            for point in access.obstacles {
                guard point.x.isFinite, point.y.isFinite, point.z.isFinite else { return nil }
                obstacles.append(point.x.bitPattern)
                obstacles.append(point.y.bitPattern)
                obstacles.append(point.z.bitPattern)
            }
            var profile: [UInt32] = []
            profile.reserveCapacity(access.profile.count * 3)
            for section in access.profile {
                guard section.start.isFinite, section.end.isFinite, section.radius.isFinite else { return nil }
                profile.append(section.start.bitPattern)
                profile.append(section.end.bitPattern)
                profile.append(section.radius.bitPattern)
            }
            // Grouped arrays preserve lengths and ordering. Raw bit patterns also
            // distinguish signed zero; no normalized aim or rounded geometry key.
            self.geometry = geometry.map(\.bitPattern)
            self.obstacles = obstacles
            self.profile = profile
            fixedElevation = access.fixedElevation?.bitPattern
        }
    }

    private var entry: (key: Key, boundary: Boundary)?

    func boundary(for access: CueStrikeAccess) -> Boundary {
        let key = Key(access)
        if let key, let entry, entry.key == key { return entry.boundary }
        // Keep the old 48-column operation order and full constrained solver.
        // Its table/cue/rule constants are immutable for this process; this cache
        // is never serialized or shared between app versions or pad instances.
        let miscue = Double(CuePhysics.miscueLimitFraction)
        let step = miscue * 2 / Double(Self.columnCount)
        let minimums = (0..<Self.columnCount).map { column in
            let x = -miscue + (Double(column)+0.5)*step
            let edge = sqrt(max(0,miscue*miscue-x*x))
            return access.constrained(spinX:x,spinY:-edge,allowSideAdjustment:false)?.y ?? edge
        }
        let boundary = Boundary(minimums: minimums)
        // Nonfinite geometry always follows the old calculation, without reuse.
        entry = key.map { ($0, boundary) }
        return boundary
    }
}

/// Screen-local points (+x right, +y down), matching the table ball's one-time 52pt gate.
/// Capture the existing red point at pickup; once clear of the finger, preserve that offset
/// even while reversing. Construct a fresh session for every gesture, including after cancel.
struct SpinPadDragSession {
    static let fingerClearance: CGFloat = 52
    static let tapSlop: CGFloat = 10
    let start: CGPoint
    let initialPoint: CGPoint
    private var followOrigin: CGPoint?
    private var maxTravel: CGFloat = 0
    var isFollowing: Bool { followOrigin != nil }
    var isTap: Bool { maxTravel < Self.tapSlop }

    init(start: CGPoint, initialPoint: CGPoint) {
        self.start = start
        self.initialPoint = initialPoint
    }

    mutating func sample(_ location: CGPoint) -> CGPoint {
        maxTravel = max(maxTravel, hypot(location.x - start.x, location.y - start.y))
        if followOrigin == nil {
            guard maxTravel > Self.fingerClearance else { return initialPoint }
            followOrigin = location
        }
        let origin = followOrigin!
        return CGPoint(x: initialPoint.x + location.x - origin.x,
                       y: initialPoint.y + location.y - origin.y)
    }
}

// MARK: - Spin mini icon（共享，ADR-P11-09）

/// 缩小版打点状态图标：母球小圆 + 当前打点红斑，点击弹出真正的打点盘。
/// 红点位置与 `BTSpinPad` 同一约定：spinX 正 = 左（屏幕左），spinY 正 = 高（屏幕上）。
///
/// 两种画法（ADR-P11-13）：
/// - `trueScale = false`（默认，App 内小按钮）：**归一化**——满塞（打滑极限）红点到图标
///   边缘，28pt 下可读性优先；真实比例由点开的打点盘呈现。
/// - `trueScale = true`（教学导出 HUD）：**真实比例**——与 `BTSpinPad` 同一几何（皮头中心
///   摆放位置 + 打滑极限虚线圈 + 皮头/母球真实比例接触斑），观众可照搬到真球上。
struct BTSpinMiniIcon: View {
    let spinX: Double
    let spinY: Double
    let diameter: CGFloat
    var trueScale = false

    var body: some View {
        let limit = Double(CuePhysics.miscueLimitFraction)
        let pull = Double(CuePhysics.tipContactPullFactor)
        let r = diameter / 2 - 3
        // 归一化：打点偏移按打滑极限归一化（满塞红点到图标边缘）；
        // 真实比例：皮头中心摆放位置（接触点 / 拉心系数），与 BTSpinPad 同一几何。
        let frac = trueScale ? 1.0 / pull : 1.0 / limit
        let dx = -CGFloat(spinX * frac) * r
        let dy = -CGFloat(spinY * frac) * r
        let dotD = trueScale
            ? r * 2 * CGFloat(CuePhysics.tipDiameter / BallPhysics.diameter)
            : diameter * 0.26
        return ZStack {
            Circle()
                .fill(RadialGradient(colors: [.white, Color(white: 0.8)],
                                     center: .init(x: 0.38, y: 0.34),
                                     startRadius: 1, endRadius: diameter))
            Path { p in
                p.move(to: CGPoint(x: diameter / 2, y: 3))
                p.addLine(to: CGPoint(x: diameter / 2, y: diameter - 3))
                p.move(to: CGPoint(x: 3, y: diameter / 2))
                p.addLine(to: CGPoint(x: diameter - 3, y: diameter / 2))
            }
            .stroke(.black.opacity(0.15), lineWidth: 0.8)
            if trueScale {
                // 打滑极限虚线圈（皮头中心可达边界 = miscue/pull），与打点盘一致。
                Circle()
                    .stroke(.black.opacity(0.32), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .frame(width: r * 2 * CGFloat(limit / pull), height: r * 2 * CGFloat(limit / pull))
            }
            Circle()
                .fill(Color.red)
                .overlay(Circle().stroke(.white, lineWidth: 0.8))
                .frame(width: dotD, height: dotD)
                .offset(x: dx, y: dy)
        }
        .frame(width: diameter, height: diameter)
        .overlay(Circle().stroke(.white.opacity(0.25), lineWidth: 0.5))
    }
}

// MARK: - Spin nudge（按键微调：方向、步进、合矢量钳制）

/// 打点盘四向微调方向。坐标契约同 `BTSpinPad`：
/// `spinX` 正 = 左塞（屏幕左），`spinY` 正 = 高杆（屏幕上）。
enum SpinNudgeDirection { case up, down, left, right }

/// 按键微调的数值规则（与 `SpinDisplay` 读数同一基准，便于单元测试）。
enum SpinPadMath {
    /// 打滑极限（接触点偏移幅值上限，0.5R）——读数 100% 即此值。
    static let miscueLimit = Double(CuePhysics.miscueLimitFraction)
    /// 单次微调步进 = 打滑极限的 1%（与读数「±1%」一一对应）。
    static let step = miscueLimit / 100

    /// Screen point → physical contact fraction. Preserve the existing circle/axis limits.
    static func contact(at point: CGPoint, center: CGPoint, radius: CGFloat,
                        locksSideSpin: Bool) -> (x: Double, y: Double) {
        guard radius > 0 else { return (0, 0) }
        let pull = Double(CuePhysics.tipContactPullFactor)
        let placementLimit = miscueLimit / pull
        let nx = Double((center.x - point.x) / radius)
        let ny = Double((center.y - point.y) / radius)
        let mag = hypot(nx, ny)
        let scale = mag > placementLimit ? placementLimit / mag : 1
        return (locksSideSpin ? 0 : nx * scale * pull,
                locksSideSpin ? max(-placementLimit, min(placementLimit, ny)) * pull : ny * scale * pull)
    }

    /// 沿某方向微调一步；合矢量幅值 √(x²+y²) 钳在打滑极限内（撞墙停住）：
    /// - 未越界：正常 ±step。
    /// - 越界：把被按的轴贴到打滑极限圆上（另一轴不变），方向与按键一致。
    /// - 已在边界继续按：原地不动。
    /// 返回新打点与 `moved`（false 用于触发「撞墙」反馈并停止长按连发）。
    static func nudge(spinX: Double, spinY: Double, _ dir: SpinNudgeDirection) -> (x: Double, y: Double, moved: Bool) {
        var x = spinX, y = spinY
        switch dir {
        case .up:    y += step
        case .down:  y -= step
        case .left:  x += step
        case .right: x -= step
        }
        if (x * x + y * y).squareRoot() <= miscueLimit + 1e-9 {
            return (x, y, true)
        }
        switch dir {
        case .up, .down:
            let maxY = (max(0, miscueLimit * miscueLimit - spinX * spinX)).squareRoot()
            let ny = dir == .up ? maxY : -maxY
            return (spinX, ny, abs(ny - spinY) > 1e-9)
        case .left, .right:
            let maxX = (max(0, miscueLimit * miscueLimit - spinY * spinY)).squareRoot()
            let nx = dir == .left ? maxX : -maxX
            return (nx, spinY, abs(nx - spinX) > 1e-9)
        }
    }
}

// MARK: - Spin pad layout（背景贴球桌宽 / 白盘封顶）

/// 打点盘卡片几何：背景宽 = 击球区内框屏宽（`ShotStageProxy.playingRect.width`，左右贴库边内侧）；
/// 白盘直径随宽放大但封顶，不挤占四向键与底栏读数。
enum SpinPadLayout {
    /// 四向键命中框（与 `BTHoldRepeatButton` 默认一致，不缩键让路）。
    static let keyHit: CGFloat = 44
    /// 键与白盘间距（防误触）。
    static let crossGap: CGFloat = 10
    /// 卡片水平内边距（= `Spacing.sm`）。
    static let horizontalPadding: CGFloat = Spacing.sm
    /// 白盘直径上限（pt）：明显大于旧 104，又留出键区呼吸。
    static let maxPadDiameter: CGFloat = 168
    /// Daily HUD uses the same compact dimensions on phones and tablets.
    static let fixedPadDiameter: CGFloat = 160
    static let fixedCardExtent = fixedPadDiameter + 2 * keyHit + 2 * horizontalPadding
    /// 极窄球桌时的白盘下限，避免缩成不可用。
    static let minPadDiameter: CGFloat = 104
    /// `tableWidth` 无效时的卡片宽兜底（旧紧凑卡量级）。
    static let fallbackTableWidth: CGFloat = 280

    /// 白盘直径：优先放大到 `maxPadDiameter`，但绝不挤掉左右键间距；
    /// 空间够时不低于 `minPadDiameter`。
    static func padDiameter(tableWidth: CGFloat) -> CGFloat {
        let contentW = max(0, tableWidth - 2 * horizontalPadding)
        let geometricMax = contentW - 2 * keyHit - 2 * crossGap
        let capped = min(geometricMax, maxPadDiameter)
        if capped >= minPadDiameter { return capped }
        return max(0, geometricMax)
    }

    static func resolvedTableWidth(_ raw: CGFloat) -> CGFloat {
        raw > 1 ? raw : fallbackTableWidth
    }
}

// MARK: - Spin pad card（共享浮层卡片，ADR-P11-09）

/// 打点盘浮层卡片：半透明材质（`ultraThinMaterial`，透出底下球桌绿色，与旧「击球设置」
/// HUD 同观感）+ 打点盘 + 四向微调键 + 读数 + 回中。浮在球桌底缘使用，**不要**放进
/// 系统 sheet——sheet 底下是纯黑+压暗层，材质会显得过深（用户点名要「有些透明」的观感）。
///
/// 交互：轻点松手选位；拖动先让手指移开再带动红点。四向键做 ±1% **微调**（合矢量钳在打滑极限，撞墙停住），
/// 长按连发。背景宽 = `tableWidth`（击球区内框屏宽，左右贴库边内侧）；白盘见 `SpinPadLayout`。
/// 关闭：无右上 ✕（CL-疑4）；点盘外任意处关闭由 `BTSpinPadOverlay` 捕获层承担。
struct BTSpinPadCard: View {
    @Environment(\.cueLanguage) private var language
    @Binding var spinX: Double
    @Binding var spinY: Double
    /// 击球区内框屏幕宽度（`playingRect.width`）；卡片背景与此等宽。
    var tableWidth: CGFloat
    /// 只读展示（序列演示暂停时「点开看本杆打点」）：隐藏四向微调键与「回中」，
    /// 白盘不接受拖动——演示的是录制真值，不允许改。
    var isReadOnly = false
    var editingDisabled = false
    /// Keep the standard control layout while the host enforces its per-axis policy.
    var allowsVerticalAdjustment = true
    var allowsSideAdjustment = true
    /// 只选高低杆：隐藏左右微调键，白盘拖动锁竖轴。
    var locksSideSpin = false
    var strikeAccess: CueStrikeAccess? = nil
    /// Compact landscape cards keep the same cross layout within the available height.
    var usesCompactLayout = false
    var availableHeight: CGFloat? = nil
    /// Daily landscape: bounded design size, bottom-aligned to the 2D inner rail.
    var usesFixedLayout = false
    /// nil retains the shared component's original 264pt card / 160pt disc.
    var fixedCardExtent: CGFloat? = nil
    var discOpacity: Double = 1
    /// A host can submit both axes as one intent; nil preserves the binding behavior.
    var onSpinChange: ((Double, Double) -> Void)? = nil
    var onClose: () -> Void

    private var padDiameter: CGFloat {
        if usesFixedLayout {
            return (fixedCardExtent ?? SpinPadLayout.fixedCardExtent)
                - 2 * SpinPadLayout.keyHit - 2 * SpinPadLayout.horizontalPadding
        }
        let width = SpinPadLayout.resolvedTableWidth(tableWidth)
        let diameter = SpinPadLayout.padDiameter(tableWidth: usesCompactLayout ? min(width, 336) : width)
        let reserve = 2 * SpinPadLayout.keyHit + 2 * SpinPadLayout.crossGap
            + 2 * SpinPadLayout.horizontalPadding + 32
        return min(diameter, max(0, (availableHeight ?? .greatestFiniteMagnitude) - reserve))
    }

    var body: some View {
        let width = SpinPadLayout.resolvedTableWidth(tableWidth)
        Group {
            if usesFixedLayout, !isReadOnly {
                fixedContent
            } else {
                standardContent
            }
        }
        .padding(SpinPadLayout.horizontalPadding)
        .frame(width: usesFixedLayout
               ? (fixedCardExtent ?? SpinPadLayout.fixedCardExtent)
               : (usesCompactLayout ? (isReadOnly ? nil : min(width, 2 * SpinPadLayout.maxPadDiameter)) : width),
               height: usesFixedLayout ? (fixedCardExtent ?? SpinPadLayout.fixedCardExtent) : nil)
        .background {
            RoundedRectangle(cornerRadius: BTRadius.xl, style: .continuous)
                .fill(Color.black.opacity(0.22))
                .background(RoundedRectangle(cornerRadius: BTRadius.xl, style: .continuous)
                    .fill(.ultraThinMaterial.opacity(0.5)))
                .environment(\.colorScheme, .dark)
        }
        .overlay(RoundedRectangle(cornerRadius: BTRadius.xl, style: .continuous)
            .strokeBorder(HUDStyle.hairline, lineWidth: HUDStyle.hairlineWidth))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("spinPad.card")
        .disabled(editingDisabled)
        .environment(\.colorScheme, .dark)
    }

    private var fixedContent: some View {
        VStack(spacing: 0) {
            BTHoldRepeatButton(icon: "chevron.up", accessibility: language.text(.tableTipHigher)) { nudge(.up) }
                .disabled(!allowsVerticalAdjustment)
            HStack(spacing: 0) {
                if locksSideSpin {
                    Color.clear.frame(width: SpinPadLayout.keyHit, height: SpinPadLayout.keyHit)
                        .accessibilityHidden(true)
                } else {
                    BTHoldRepeatButton(icon: "chevron.left", accessibility: language.text(.tableTipLeft)) { nudge(.left) }
                        .disabled(!allowsSideAdjustment)
                }
                BTSpinPad(spinX: $spinX, spinY: $spinY, locksSideSpin: locksSideSpin,
                          strikeAccess: strikeAccess, discOpacity: discOpacity, onSpinChange: onSpinChange)
                    .frame(width: padDiameter, height: padDiameter)
                    .accessibilityIdentifier("spinPad.disc")
                    .allowsHitTesting(!editingDisabled)
                if locksSideSpin {
                    Color.clear.frame(width: SpinPadLayout.keyHit, height: SpinPadLayout.keyHit)
                        .accessibilityHidden(true)
                } else {
                    BTHoldRepeatButton(icon: "chevron.right", accessibility: language.text(.tableTipRight)) { nudge(.right) }
                        .disabled(!allowsSideAdjustment)
                }
            }
            HStack(spacing: 0) {
                Text((!isReadOnly && !(strikeAccess?.isAvailable(spinX:spinX,spinY:spinY) ?? true)) ? language.text(.tableTipLimited) : SpinDisplay.readout(spinX: spinX, spinY: spinY, words: language.tipWords))
                    .font(.btCaption.bold())
                    .foregroundStyle(HUDStyle.valueAdjustable)
                    .monospacedDigit()
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                BTHoldRepeatButton(icon: "chevron.down", accessibility: language.text(.tableTipLower)) { nudge(.down) }
                    .disabled(!allowsVerticalAdjustment)
                Button {
                    resetSpin()
                } label: {
                    Text(language.text(.tableTipCenter))
                        .font(.btCaption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, Spacing.md)
                        .padding(.vertical, Spacing.xs)
                        .background { BTHUDControlBackground(shape: Capsule(), normal: .white.opacity(0.14)) }
                        .frame(maxWidth: .infinity, minHeight: SpinPadLayout.keyHit)
                        .contentShape(Rectangle())
                }
                .buttonStyle(BTHUDPressStyle())
            }
        }
    }

    private var standardContent: some View {
        VStack(spacing: Spacing.xs) {
            if isReadOnly {
                BTSpinPad(spinX: $spinX, spinY: $spinY, isReadOnly: true, discOpacity: discOpacity)
                    .frame(width: padDiameter, height: padDiameter)
            } else {
                VStack(spacing: SpinPadLayout.crossGap) {
                    BTHoldRepeatButton(icon: "chevron.up", accessibility: language.text(.tableTipHigher)) {
                        nudge(.up)
                    }.disabled(!allowsVerticalAdjustment)
                    HStack(spacing: SpinPadLayout.crossGap) {
                        Spacer(minLength: 0)
                        if !locksSideSpin {
                            BTHoldRepeatButton(icon: "chevron.left", accessibility: language.text(.tableTipLeft)) {
                                nudge(.left)
                            }.disabled(!allowsSideAdjustment)
                        }
                        BTSpinPad(spinX: $spinX, spinY: $spinY, locksSideSpin: locksSideSpin,
                                  strikeAccess: strikeAccess, discOpacity: discOpacity, onSpinChange: onSpinChange)
                            .frame(width: padDiameter, height: padDiameter)
                        if !locksSideSpin {
                            BTHoldRepeatButton(icon: "chevron.right", accessibility: language.text(.tableTipRight)) {
                                nudge(.right)
                            }.disabled(!allowsSideAdjustment)
                        }
                        Spacer(minLength: 0)
                    }
                    BTHoldRepeatButton(icon: "chevron.down", accessibility: language.text(.tableTipLower)) {
                        nudge(.down)
                    }.disabled(!allowsVerticalAdjustment)
                }
            }

            HStack(spacing: Spacing.md) {
                // 打点 = 可调量值 → 金（金管数值，T-P18-45）。
                Text((!isReadOnly && !(strikeAccess?.isAvailable(spinX:spinX,spinY:spinY) ?? true)) ? language.text(.tableTipLimited) : SpinDisplay.readout(spinX: spinX, spinY: spinY, words: language.tipWords))
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(HUDStyle.valueAdjustable)
                    .monospacedDigit()
                if !isReadOnly {
                    Button {
                        resetSpin()
                    } label: {
                        Text(language.text(.tableTipCenter))
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, Spacing.md)
                            .padding(.vertical, 4)
                            .background { BTHUDControlBackground(shape: Capsule(), normal: .white.opacity(0.14)) }
                    }
                    .buttonStyle(BTHUDPressStyle())
                }
            }
        }
    }

    private func commitSpin(_ x: Double, _ y: Double) {
        guard !editingDisabled else { return }
        if let onSpinChange { onSpinChange(x, y) }
        else { spinX = x; spinY = y }
    }

    private func resetSpin() {
        if let access = strikeAccess {
            guard let point = access.automaticPoint(spinX:0,spinY:0,allowSideAdjustment:!locksSideSpin) else { return }
            commitSpin(point.x, point.y)
        } else { commitSpin(0, 0) }
    }

    /// Returns whether the constrained point actually moved.
    private func nudge(_ dir: SpinNudgeDirection) -> Bool {
        guard !editingDisabled else { return false }
        if !allowsVerticalAdjustment, dir == .up || dir == .down { return false }
        if !allowsSideAdjustment, dir == .left || dir == .right { return false }
        if locksSideSpin, dir == .left || dir == .right { return false }
        let r = SpinPadMath.nudge(spinX: locksSideSpin ? 0 : spinX, spinY: spinY, dir)
        let point: (x: Double, y: Double)
        if let access = strikeAccess {
            guard let corrected = access.constrained(spinX:r.x,spinY:r.y,allowSideAdjustment:!locksSideSpin) else { return false }
            point = corrected
        } else { point = (r.x,r.y) }
        let moved = abs(point.x-spinX)+abs(point.y-spinY) > 1e-7
        commitSpin(point.x, point.y)
        return moved
    }
}

/// 打点盘浮层：等宽卡片 + **铺满 stage** 的拦截层（点/拖卡片外 → 关闭，挡住台面瞄准与力度条误触）。
/// 调用方放进球桌 ZStack，传入 `proxy.playingRect.width` 与 `proxy.spinPadBottomPadding`
/// （宽/底均贴击球区内框，非外框）。
struct BTSpinPadOverlay: View {
    @Environment(\.cueLanguage) private var language
    @Binding var spinX: Double
    @Binding var spinY: Double
    /// 击球区内框屏幕宽度；卡片背景与此等宽（左右贴库边内侧）。
    var tableWidth: CGFloat
    /// 卡片底边到 stage 底的距离；贴击球区下沿时用 `proxy.spinPadBottomPadding`。
    var bottomPadding: CGFloat = 0
    /// 只读展示（序列演示）：卡片不可改值，仅供查看本杆打点。
    var isReadOnly = false
    var editingDisabled = false
    var allowsVerticalAdjustment = true
    var allowsSideAdjustment = true
    /// 只选高低杆：隐藏左右微调键，白盘拖动锁竖轴。
    var locksSideSpin = false
    var strikeAccess: CueStrikeAccess? = nil
    var usesCompactLayout = false
    var availableHeight: CGFloat? = nil
    /// Daily landscape: fixed size, bottom-aligned to the 2D inner rail in both modes.
    var usesFixedLayout = false
    var fixedCardExtent: CGFloat? = nil
    var discOpacity: Double = 1
    /// Moves only the card; the stage-wide dismissal layer retains its coverage.
    var cardHorizontalOffset: CGFloat = 0
    /// A host can submit both axes as one intent; nil preserves the binding behavior.
    var onSpinChange: ((Double, Double) -> Void)? = nil
    var onClose: () -> Void

    var body: some View {
        ZStack(alignment: .bottom) {
            // 铺满 stage、无视觉压暗：吞掉 tap/drag，避免落到 SceneKit 调瞄或右侧力度柱；松手关闭。
            Color.clear
                .contentShape(Rectangle())
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onEnded { _ in onClose() }
                )
                .accessibilityLabel(language.text(.tableTipClose))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { onClose() }

            BTSpinPadCard(spinX: $spinX, spinY: $spinY,
                          tableWidth: tableWidth, isReadOnly: isReadOnly, editingDisabled: editingDisabled,
                          allowsVerticalAdjustment: allowsVerticalAdjustment, allowsSideAdjustment: allowsSideAdjustment,
                          locksSideSpin: locksSideSpin, strikeAccess: strikeAccess,
                          usesCompactLayout: usesCompactLayout,
                          availableHeight: availableHeight,
                          usesFixedLayout: usesFixedLayout,
                          fixedCardExtent: fixedCardExtent,
                          discOpacity: discOpacity,
                          onSpinChange: onSpinChange,
                          onClose: onClose)
                .offset(x: cardHorizontalOffset)
                .padding(.bottom, bottomPadding)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Interactive scenes share the same card size and projected cushion anchor in 2D and 3D.
/// Read-only sequence playback keeps its existing presentation geometry.
struct BTProjectedSpinPadOverlay: View {
    @Binding var spinX: Double
    @Binding var spinY: Double
    @ObservedObject var scene: AngleTrainingScene
    let projector: TableProjector
    var isReadOnly = false
    var locksSideSpin = false
    var onClose: () -> Void

    var body: some View {
        GeometryReader { geo in
            let polygon = SpinPadRailAnchor.polygon(scene: scene, projector: projector)
            let width = SpinPadRailAnchor.panelWidth(polygon: polygon, stageSize: geo.size)
            let bottom = SpinPadRailAnchor.bottom(polygon: polygon, panelWidth: width, stageSize: geo.size)
            BTSpinPadOverlay(spinX: $spinX, spinY: $spinY,
                tableWidth: width, bottomPadding: geo.size.height - bottom,
                isReadOnly: isReadOnly, locksSideSpin: locksSideSpin,
                strikeAccess: isReadOnly ? nil : scene.cueAccessSnapshot,
                usesCompactLayout: true, availableHeight: bottom, onClose: onClose)
        }
    }
}

// MARK: - Spin readout（共享）

enum SpinDisplay {
    struct Words {
        var center = "中心球", high = "高", low = "低", left = "左", right = "右"
    }

    /// 当前打点 → 中文读数（占打滑极限/满塞的百分比），如「中心球」「高30% · 左20%」。
    static func readout(spinX: Double, spinY: Double) -> String {
        readout(spinX: spinX, spinY: spinY, words: Words())
    }

    static func readout(spinX: Double, spinY: Double, words: Words) -> String {
        let miscue = Double(CuePhysics.miscueLimitFraction)
        let h = Int((spinX / miscue * 100).rounded())
        let v = Int((spinY / miscue * 100).rounded())
        if h == 0 && v == 0 { return words.center }
        var parts: [String] = []
        if v != 0 { parts.append("\(v > 0 ? words.high : words.low)\(abs(v))%") }
        if h != 0 { parts.append("\(h > 0 ? words.left : words.right)\(abs(h))%") }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Cue stick glyph（共享）

/// 简易球杆图标（细长锥形 + 杆尖小点），SF Symbols 无球杆符号时用。
struct CueStickShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var p = Path()
        // 斜向锥形：左下粗（杆尾）→ 右上细（杆尖）
        let tip = CGPoint(x: w * 0.84, y: h * 0.16)
        let buttA = CGPoint(x: w * 0.08, y: h * 0.74)
        let buttB = CGPoint(x: w * 0.26, y: h * 0.92)
        p.move(to: tip)
        p.addLine(to: buttA)
        p.addLine(to: buttB)
        p.closeSubpath()
        // 杆尖小圆点
        p.addEllipse(in: CGRect(x: w * 0.80, y: h * 0.12, width: w * 0.13, height: w * 0.13))
        return p
    }
}

// MARK: - Power display helper（共享）

enum PowerDisplay {
    struct Words {
        var tap = "轻推", soft = "轻", medium = "中", firm = "中大", hard = "大力"
    }

    /// 连续杆头速度 (m/s) → 直觉力度档名（参考 `ShotIntent` 锚点：轻 1.6 / 中 3.3 / 大力 5.8）。
    static func name(_ v: Double) -> String {
        name(v, words: Words())
    }

    static func name(_ v: Double, words: Words) -> String {
        switch v {
        case ..<1.2: return words.tap
        case ..<2.2: return words.soft
        case ..<3.6: return words.medium
        case ..<4.8: return words.firm
        default: return words.hard
        }
    }
}

// MARK: - Pocket display helper

enum PocketDisplay {
    /// The page's fixed 2D reference, also used in 3D regardless of camera orbit.
    enum Orientation: CaseIterable, Equatable {
        case landscape, portrait

        init(portrait: Bool) { self = portrait ? .portrait : .landscape }
    }

    /// Internal indices/IDs remain unchanged; only the user-facing direction changes.
    static func name(index: Int, orientation: Orientation, language: CueLanguage = .simplified) -> String {
        nameKey(index: index, orientation: orientation).map { language.text($0) } ?? "—"
    }

    static func nameKey(index: Int, orientation: Orientation) -> CueLanguage.Key? {
        let names: [CueLanguage.Key] = orientation == .portrait
            ? [.scenePocketBottomLeft, .scenePocketTopLeft, .scenePocketBottomRight, .scenePocketTopRight, .scenePocketLeft, .scenePocketRight]
            : [.scenePocketTopLeft, .scenePocketTopRight, .scenePocketBottomLeft, .scenePocketBottomRight, .scenePocketTop, .scenePocketBottom]
        return names.indices.contains(index) ? names[index] : nil
    }

    /// The existing ID-to-index mapping remains the source of truth.
    static func name(id: String, orientation: Orientation, language: CueLanguage = .simplified) -> String {
        ShotIntent.pocketIndex(for: id).map { name(index: $0, orientation: orientation, language: language) } ?? "—"
    }
}

/// Drill prose is authored against the fixed portrait tutorial image. Convert only
/// reviewed table-space phrases at the receiving view; never mutate content/snapshots.
/// Keep these scopes in sync with the full-library direction audit, not a global
/// left/right replacement (side spin and shot-relative directions do not rotate).
enum DrillCopyDisplay {
    private static let scopedPhrases: [String: [(String, String)]] = [
        "drill_c009.description": [("从左到右", "从上到下"), ("越靠右", "越靠下")],
        "drill_c009.coachingPoints[1]": [("越靠右", "越靠下")],
        "drill_c018.description": [("下短库", "左短库")],
        "drill_c018.coachingPoints[0]": [("下短库", "左短库")],
        "drill_c018.standardCriteria": [("左右方向", "上下方向")],
        "drill_c024.coachingPoints[0]": [("向下分离", "向左分离")],
        "drill_c026.coachingPoints[0]": [("向上还是向下走", "向右还是向左走")],
        "drill_c027.coachingPoints[1]": [("右长库", "下长库"), ("下短库", "左短库")],
        "drill_c028.description": [("向左带开", "向上带开")],
        "drill_c028.coachingPoints[0]": [("向左带开", "向上带开")],
        "drill_c029.coachingPoints[0]": [("向上还是向下分离", "向右还是向左分离")],
        "drill_c030.description": [("下角袋", "左侧角袋")],
        "drill_c030.coachingPoints[0]": [("左下还是右下角袋", "左上还是左下角袋")],
        "drill_c030.coachingPoints[1]": [("左侧或右侧两库路线", "上侧或下侧两库路线")],
        "drill_c031.description": [("右侧、下端还是左侧", "下侧、左端还是上侧")],
        "drill_c031.coachingPoints[1]": [("右侧目标", "下侧目标"), ("下端和左侧", "左端和上侧")],
        "drill_c032.coachingPoints[1]": [("向右换位", "向下换位")],
        "drill_c037.description": [("右侧一库", "下侧一库"), ("左侧一库", "上侧一库")],
        "drill_c037.coachingPoints[0]": [("左右两侧吃库", "上下两侧吃库")],
        "drill_c037.coachingPoints[1]": [("右侧一库", "下侧一库"), ("左侧一库", "上侧一库")],
        "drill_c041.description": [("下端的 1 号", "左端的 1 号")],
        "drill_c045.coachingPoints[2]": [("停在下端", "停在左端")],
        "drill_c046.description": [("左右下角袋", "左侧上下角袋"), ("左右往返", "上下往返")],
        "drill_c046.coachingPoints[0]": [("下一杆的底袋", "下一杆的左侧角袋")],
        "drill_c050.description": [("台面下端", "台面左端")],
        "drill_c054.description": [("右侧长库", "下侧长库")],
        "drill_c054.coachingPoints[0]": [("右侧长库", "下侧长库")],
        "drill_c055.description": [("右侧长库", "下侧长库")],
        "drill_c055.coachingPoints[0]": [("右侧长库", "下侧长库")],
        "drill_c057.coachingPoints[1]": [("左长库", "上长库"), ("下短库", "左短库")],
        "drill_c058.description": [("右侧长库", "下侧长库")],
        "drill_c063.description": [("底库", "左侧短库")],
        "drill_c064.coachingPoints[1]": [("左长库", "上长库"), ("右长库", "下长库"),
            ("2 号左侧", "2 号上侧"), ("3 号右侧", "3 号下侧")],
        "drill_c064.standardCriteria": [("2 号左侧", "2 号上侧"), ("3 号右侧", "3 号下侧")],
        "drill_c071.description": [("底库", "左侧短库")],
        "drill_c071.coachingPoints[0]": [("底库", "左侧短库")],
        "drill_c071.standardCriteria": [("底库", "左侧短库")],
        "drill_c079.description": [("左右下角袋", "左侧上下角袋")],
        "drill_c080.description": [("上下半台", "左右半台")],
        "drill_c081.description": [("纵排", "横排")],
        "drill_c081.coachingPoints[0]": [("它的右上方", "它的右下方")],
        "drill_c082.description": [("横排", "纵排"), ("左右两端", "上下两端"), ("上下两端", "左右两端")],
        "drill_c082.coachingPoints[0]": [("横排", "纵排")],
        "drill_c082.coachingPoints[1]": [("向下叫", "向左叫"), ("向上接球", "向右接球")],
        "drill_c083.description": [("下短库", "左短库"), ("横排", "纵排"), ("左侧还是右侧", "上侧还是下侧")],
        "drill_c083.coachingPoints[0]": [("下短库", "左短库")],
        "drill_c084.description": [("横排", "纵排")],
        "drill_c084.coachingPoints[0]": [("横排", "纵排")],
        "drill_c084.coachingPoints[1]": [("右侧目标", "下侧目标"), ("向左侧换目标", "向上侧换目标")]
    ]

    static func text(_ source: String, drillID: String, field: String,
                     orientation: PocketDisplay.Orientation) -> String {
        guard orientation == .landscape else { return source }
        var phrases = scopedPhrases["\(drillID).\(field)"] ?? []
        for index in 0..<6 {
            phrases.append((PocketDisplay.name(index: index, orientation: .portrait),
                            PocketDisplay.name(index: index, orientation: orientation)))
        }
        phrases += [("左侧中袋", PocketDisplay.name(index: 4, orientation: orientation)),
                    ("右侧中袋", PocketDisplay.name(index: 5, orientation: orientation))]
        phrases.sort { $0.0.count > $1.0.count }
        var result = ""
        var cursor = source.startIndex
        while cursor < source.endIndex {
            if let match = phrases.first(where: { source[cursor...].hasPrefix($0.0) }) {
                result += match.1
                cursor = source.index(cursor, offsetBy: match.0.count)
            } else {
                result.append(source[cursor])
                cursor = source.index(after: cursor)
            }
        }
        return result
    }
}

private struct PocketDisplayOrientationKey: EnvironmentKey {
    static let defaultValue = PocketDisplay.Orientation.portrait
}

extension EnvironmentValues {
    var pocketDisplayOrientation: PocketDisplay.Orientation {
        get { self[PocketDisplayOrientationKey.self] }
        set { self[PocketDisplayOrientationKey.self] = newValue }
    }
}

/// Fixed daily layout subscribes to geometry changes, even while the pad is open.
struct BTSceneSpinPadOverlay: View {
    @Binding var spinX: Double
    @Binding var spinY: Double
    @ObservedObject var scene: AngleTrainingScene
    let tableWidth: CGFloat
    let bottomPadding: CGFloat
    var fixedCardExtent: CGFloat? = nil
    var discOpacity: Double = 1
    var locksSideSpin = false
    var cardHorizontalOffset: CGFloat = 0
    var isReadOnly = false
    var editingDisabled = false
    var allowsVerticalAdjustment = true
    var allowsSideAdjustment = true
    var defersStrikeAccessUntilSubmission = false
    /// A host can submit both axes as one intent; nil preserves the binding behavior.
    var onSpinChange: ((Double, Double) -> Void)? = nil
    var onClose: () -> Void
    var body: some View {
        BTSpinPadOverlay(spinX:$spinX,spinY:$spinY,tableWidth:tableWidth,
            bottomPadding:bottomPadding,isReadOnly:isReadOnly,editingDisabled:editingDisabled,
            allowsVerticalAdjustment:allowsVerticalAdjustment,allowsSideAdjustment:allowsSideAdjustment,locksSideSpin:locksSideSpin,
            strikeAccess:defersStrikeAccessUntilSubmission ? nil : scene.cueAccessSnapshot,
            usesCompactLayout:true,usesFixedLayout:true,fixedCardExtent:fixedCardExtent,discOpacity:discOpacity,
            cardHorizontalOffset:cardHorizontalOffset,
            onSpinChange:onSpinChange,onClose:onClose)
    }
}
