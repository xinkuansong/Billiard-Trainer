import SwiftUI
import UIKit
import AVKit

/// 运行时加载图文精讲配图（`Resources/TutorialFigures/<name>.heic`）。内存缓存，缺图回退占位。
/// 落位与格式约定见 `TutorialAssets`（v25 W4：PNG 母版不进包，包内只有 HEIC 发布图）。
enum DrillTutorialImageStore {
    private static let cache = TableAssetImageCache(byteLimit: 64 * 1024 * 1024)
    static func resetCache() { cache.reset() }
    static func image(named name: String) -> UIImage? {
        cache.image(for: name) {
            let url = TutorialAssets.imageExtensions.lazy.compactMap {
                Bundle.main.url(forResource: name, withExtension: $0, subdirectory: TutorialAssets.bundleSubdirectory)
            }.first
            guard let url else {
                NSLog("Tutorial image missing: %@", name)
                return nil
            }
            #if DEBUG
            if TutorialPilotArtwork.requiresVerification(name) {
                guard TutorialPilotArtwork.includes(name) else { return nil }
                return TutorialPilotArtwork.scene(name, url: url).map(ClassicGreenIllustration.render)
            }
            #endif
            return UIImage(contentsOfFile: url.path).map(ClassicGreenIllustration.render)
        }
    }
}

#if DEBUG && targetEnvironment(simulator)
/// Only the opt-in UI test can change the real app preference while a reader covers Settings.
private extension View {
    @ViewBuilder
    func readerLanguageTestTrigger(_ identifier: String, language: CueLanguage) -> some View {
        if ProcessInfo.processInfo.arguments.contains("-languagePilot.readerSwitch") {
            self.accessibilityIdentifier(identifier)
                .onTapGesture {
                    let next: CueLanguage = switch language {
                    case .simplified: .english
                    case .english: .traditional
                    case .traditional: .simplified
                    }
                    UserDefaults.standard.set(next.rawValue, forKey: CueLanguage.preferenceKey)
                }
        } else {
            self
        }
    }
}
#endif

/// Resolve the source once per reader, before looking in the shared bitmap cache.
/// The same decision applies to inline images, gallery selection and paging.
struct TutorialArtworkScope {
    #if DEBUG
    // nil is a legacy lesson. An empty set rejects all images for a stale source.
    private let verifiedNames: Set<String>?
    #endif

    init(drill: DrillContent) {
        #if DEBUG
        if CueDrillText.reviewed.lessons[drill.id] == nil {
            verifiedNames = nil
        } else if let tutorial = drill.tutorial, CueDrillText.matchesBundledTutorial(drill) {
            let sections = tutorial.formations?.flatMap(\.sections) ?? tutorial.sections ?? []
            verifiedNames = Set(sections.compactMap(\.image))
        } else {
            verifiedNames = []
        }
        #endif
    }

    func image(named name: String) -> UIImage? {
        #if DEBUG
        if let verifiedNames {
            guard verifiedNames.contains(name), TutorialPilotArtwork.includes(name) else { return nil }
        } else if TutorialPilotArtwork.requiresVerification(name) {
            return nil
        }
        #endif
        return DrillTutorialImageStore.image(named: name)
    }
}

struct DrillTutorialView: View {
    let drill: DrillContent
    var inTrainingSheet = false
    @Environment(\.cueLanguage) private var language

    var body: some View {
        ProAccessGate(requiresPremium: drill.isPremium) {
            TutorialReader(display: CueDrillText.resolve(drill: drill, language: language),
                           drill: drill, artwork: TutorialArtworkScope(drill: drill),
                           inTrainingSheet: inTrainingSheet)
        }
    }
}

struct TutorialReader: View {
    let display: CueDrillText
    @Environment(\.cueLanguage) private var language
    private var contentLanguage: CueLanguage { display.isLocalized ? language : .simplified }

    // Compact labels belong only to a translated guide. A missing translation
    // must keep the original name, even when the rest of the app is in English.
    private var compactTitle: String? {
        guard contentLanguage == .english else { return nil }
        switch drill.id {
        case "drill_c076": return language.text(.tutorialSidespinShort)
        case "drill_c001": return language.text(.tutorialStraightShort)
        default: return display.needsFullHeading(in: language) ? language.text(.guide) : nil
        }
    }

    let drill: DrillContent
    let artwork: TutorialArtworkScope
    var inTrainingSheet = false

    // A compact iOS 26 sheet at the medium detent renders a 44 pt
    // control at about 42 pt. Expand outward into the existing margins.
    private var extraHitWidth: CGFloat {
        if #available(iOS 26.0, *), inTrainingSheet, UIDevice.current.userInterfaceIdiom == .phone {
            return Spacing.xs
        }
        return 0
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedFormation = 0
    /// 本次打开精讲后访问过的球形。各球形自带 ScrollView，访问过的保留滚动；
    /// 未进过的不建（从头）。退出页面 @State 销毁，再进全部从头。
    /// 禁止对共用 ScrollView 写 `.id(selectedFormation)`：那会每次切换都回顶。
    @State private var visitedFormations: Set<Int> = [0]
    @State private var viewer: TutorialMediaViewer.Presentation?
    #if DEBUG
    // This map lives only for this immutable drill revision. Its ordinals never
    // cross documents, and the translation loader preserves the source order.
    @State private var readingSections: [Int: Int] = [:]
    @State private var scrolledFormations: Set<Int> = []
    #endif

    /// 把单球形 `sections` 与多球形 `formations` 统一成同一渲染模型。
    private var formations: [ResolvedFormation] {
        if let fs = display.formations, !fs.isEmpty {
            return fs.map { ResolvedFormation(id: $0.id, title: $0.title, sections: $0.sections) }
        }
        if let sections = display.sections, !sections.isEmpty {
            return [ResolvedFormation(id: "default", title: nil, sections: sections)]
        }
        return []
    }

    var body: some View {
        ScrollViewReader { proxy in
            Group {
                if formations.count > 1 {
                    multiFormationBody
                } else {
                    formationScroll(for: 0)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                VStack(spacing: ScrollControlsMetrics.spacing - extraHitWidth) {
                    scrollButton(to: .top, proxy: proxy)
                    scrollButton(to: .bottom, proxy: proxy)
                }
                .padding(.trailing, ScrollControlsMetrics.trailingInset - extraHitWidth)
                .padding(.bottom, ScrollControlsMetrics.edgeInset - extraHitWidth / 2)
            }
            #if DEBUG
            .onChange(of: language) { _, _ in
                // A translated paragraph can be taller than its source. Restore
                // the actual section, not the old content offset or a title.
                // A short introduction can leave section two at screen center
                // even on first paint. Keep the top and any fallback notice visible.
                guard scrolledFormations.contains(selectedFormation),
                      let index = readingSections[selectedFormation], index > 0 else { return }
                proxy.scrollTo(SectionAnchor(formationIndex: selectedFormation, sectionIndex: index), anchor: .top)
            }
            #endif
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(compactTitle ?? display.name)
                        .accessibilityLabel(Text(display.name))
                        .font(.btHeadline)
                        .foregroundStyle(.btPrimary)
                        .lineLimit(1)
                        #if DEBUG && targetEnvironment(simulator)
                        .readerLanguageTestTrigger("tutorialLanguageSwitch", language: language)
                        #endif
                }
            }
        }
        .background(.btBG)
        .navigationTitle(display.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.btBG, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        #if DEBUG
        .background {
            CueLocalizedBackItem(label: language.text(.back))
                .frame(width: 0, height: 0)
        }
        #endif
        .fullScreenCover(item: $viewer) { presentation in
            // A cover outlives the body that presented it. Resolve captions and
            // readouts from the live environment inside that presentation.
            TutorialGallery(drill: drill, artwork: artwork, formationID: presentation.formationID,
                            startIndex: presentation.startIndex)
        }
    }

    /// 分段在滚动外，半页也能切球形；每个访问过的球形一条 ScrollView，互不串偏移。
    private var multiFormationBody: some View {
        VStack(spacing: 0) {
            formationPicker
            ZStack {
                ForEach(visitedFormations.sorted(), id: \.self) { index in
                    formationScroll(for: index)
                        .opacity(selectedFormation == index ? 1 : 0)
                        .allowsHitTesting(selectedFormation == index)
                        .accessibilityHidden(selectedFormation != index)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(BTMotion.easeFast, value: selectedFormation)
        }
    }

    /// 与 Picker 同步写入，避免 `onChange` 晚一拍：新球形尚未进 `visited` 时会闪空页。
    private var formationSelection: Binding<Int> {
        Binding(
            get: { selectedFormation },
            set: { newValue in
                visitedFormations.insert(newValue)
                selectedFormation = newValue
            }
        )
    }

    private func formationScroll(for index: Int) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                scrollAnchor(.top, formationIndex: index)
                if compactTitle != nil {
                    Text(display.name)
                        .font(.btTitle2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, Spacing.lg)
                        .padding(.top, Spacing.md)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("tutorialFullTitle")
                }
                if display.isFallback {
                    Text(language.text(.tutorialFallback))
                        .font(.btCallout)
                        .padding(.horizontal, Spacing.lg)
                        .padding(.trailing, Spacing.lg + ScrollControlsMetrics.textClearance)
                        .accessibilityIdentifier("tutorialTranslationFallback")
                }
                VStack(alignment: .leading, spacing: 0) {
                    // Tutorials are bounded documents. Lay out every section to avoid
                    // lazy height estimation and anchor correction during deep scrolling.
                    VStack(alignment: .leading, spacing: Spacing.xl) {
                        sectionList(for: index)
                    }
                }
                .padding(.top, Spacing.md)
                .padding(.bottom, ScrollControlsMetrics.readingBottomPadding)
                scrollAnchor(.bottom, formationIndex: index)
            }
            #if DEBUG
            .onGeometryChange(for: Bool.self) { geometry in
                // Measure the entire document, including the optional notice.
                // Allow for subpoint rounding at rest and overscroll at the top.
                (geometry.bounds(of: .scrollView)?.minY ?? 0) > 1
            } action: { scrolled in
                if scrolled {
                    scrolledFormations.insert(index)
                } else {
                    scrolledFormations.remove(index)
                }
            }
            #endif
        }
    }

    private enum ScrollControlsMetrics {
        static let touchDiameter: CGFloat = 44
        static let spacing: CGFloat = Spacing.sm
        static let edgeInset: CGFloat = Spacing.lg
        static let trailingInset: CGFloat = Spacing.sm
        // Keep the complete reading column to the left of both buttons at any
        // scroll position. Cards already have an outer and an inner margin.
        static let textClearance = max(0, touchDiameter + trailingInset + Spacing.xs - 2 * Spacing.lg)
        static let readingGap: CGFloat = Spacing.md
        // At the bottom anchor the last paragraph ends above the entire control
        // stack. Keep this clearance derived from the same metrics as the overlay.
        static let readingBottomPadding = touchDiameter * 2 + spacing + edgeInset + readingGap
    }

    private enum ScrollEndpoint: String {
        case top, bottom

        var key: CueLanguage.Key { self == .top ? .tutorialTop : .tutorialBottom }
        var symbol: String { self == .top ? "arrow.up.to.line" : "arrow.down.to.line" }
        var accessibilityID: String {
            self == .top ? "tutorialScrollTopButton" : "tutorialScrollBottomButton"
        }
    }

    private struct SectionAnchor: Hashable {
        let formationIndex: Int
        let sectionIndex: Int
    }

    private struct ScrollAnchor: Hashable {
        let formationIndex: Int
        let endpoint: ScrollEndpoint
    }

    private func scrollAnchor(_ endpoint: ScrollEndpoint, formationIndex: Int) -> some View {
        Color.clear
            .frame(height: 0)
            .id(ScrollAnchor(formationIndex: formationIndex, endpoint: endpoint))
            .accessibilityHidden(true)
    }

    private func scrollButton(to endpoint: ScrollEndpoint, proxy: ScrollViewProxy) -> some View {
        Button {
            // Each unique target belongs to one retained ScrollView. Only the
            // selected formation receives the jump; the other offsets stay intact.
            let anchor = ScrollAnchor(formationIndex: selectedFormation, endpoint: endpoint)
            withAnimation(reduceMotion ? nil : BTMotion.easeInOutChrome) {
                proxy.scrollTo(anchor, anchor: endpoint == .top ? .top : .bottom)
            }
        } label: {
            Label(language.text(endpoint.key), systemImage: endpoint.symbol)
                .labelStyle(.iconOnly)
                .font(.btHeadline)
                .frame(width: ScrollControlsMetrics.touchDiameter,
                       height: ScrollControlsMetrics.touchDiameter)
                .background(.regularMaterial, in: Circle())
                .padding(.trailing, extraHitWidth)
                .padding(.vertical, extraHitWidth / 2)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.btPrimary)
        .accessibilityLabel(language.text(endpoint.key))
        .accessibilityIdentifier(endpoint.accessibilityID)
    }

    @ViewBuilder
    private func sectionList(for formationIndex: Int) -> some View {
        let available = formations
        let formation = available.indices.contains(formationIndex) ? available[formationIndex] : nil
        let sections = formation?.sections ?? []
        let originals = drill.tutorial?.formations?.first { $0.id == formation?.id }?.sections
            ?? drill.tutorial?.sections
        // Keep section identity scoped to its formation when switching content.
        ForEach(Array(sections.enumerated()), id: \.offset) { index, section in
            // Chrome, testing IDs and ordinals follow the source, never a localized label.
            let source = originals.flatMap { $0.indices.contains(index) ? $0[index] : nil } ?? section
            sectionCard(section, source: source)
                .id(SectionAnchor(formationIndex: formationIndex, sectionIndex: index))
                #if DEBUG
                .onGeometryChange(for: Bool.self) { geometry in
                    guard let viewport = geometry.bounds(of: .scrollView) else { return false }
                    return viewport.midY >= 0 && viewport.midY < geometry.size.height
                } action: { atCenter in
                    if atCenter { readingSections[formationIndex] = index }
                }
                #endif
        }
    }

    // MARK: - Formation Picker (multi-formation only, always visible)

    private var formationPicker: some View {
        let titles = formations.enumerated().map { index, formation in
            formation.title ?? "\(contentLanguage.text(.historyLayoutColumn)) \(index + 1)"
        }
        return ViewThatFits(in: .horizontal) {
            // Each native segment gets the same width. Reserve the widest title in every slot.
            HStack(spacing: 0) {
                ForEach(titles.indices, id: \.self) { _ in
                    ZStack {
                        ForEach(titles.indices, id: \.self) { Text(titles[$0]) }
                    }
                    .font(.btFootnote14)
                    .padding(.horizontal, Spacing.sm)
                }
            }
            .fixedSize(horizontal: true, vertical: false)
            .hidden()
            .accessibilityHidden(true)
            .frame(maxWidth: .infinity, minHeight: 44)
            .overlay { formationSegments(titles, compact: false) }

            VStack(spacing: Spacing.xs) {
                formationSegments(titles, compact: true)
                if titles.indices.contains(selectedFormation) {
                    Text(titles[selectedFormation])
                        .font(.btCallout)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("tutorialSelectedFormation")
                }
            }
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.sm)
        .frame(maxWidth: .infinity)
        .background(.btBG)
    }

    private func formationSegments(_ titles: [String], compact: Bool) -> some View {
        let kind = contentLanguage.text(.historyLayoutColumn)
        return Picker(kind, selection: formationSelection) {
            ForEach(titles.indices, id: \.self) { index in
                let parts = titles[index].split(separator: "：", maxSplits: 1)
                let short = parts.count == 2 && parts[0].hasPrefix(kind) && parts[0].count <= 5
                    ? String(parts[0]) : "\(kind) \(index + 1)"
                Text(compact ? short : titles[index])
                    .accessibilityLabel(titles[index])
                    .tag(index)
            }
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("tutorialFormationPicker")
    }

    // MARK: - Section Card

    private static var sectionIcons: [String: String] { DrillTutorialSectionChrome.icons }
    private static var sectionColors: [String: Color] { DrillTutorialSectionChrome.colors }

    /// 条目标签配色（ADR-P11-15「应用课」模板：为什么/怎么打/自检；其余标签用中性色）。
    private static let itemLabelColors: [String: Color] = [
        "为什么": .blue,
        "怎么打": .btPrimary,
        "自检": .orange,
    ]

    /// F-TU-06：「第N杆 / 开局…」主结构识别（不重开 DR-019 色议题）。
    private static func isShotStructureTitle(_ title: String) -> Bool {
        if title.contains("开局") { return true }
        return title.hasPrefix("第") && title.contains("杆")
    }

    /// 解析「第3杆」「第一杆」中的杆序号；解析失败返回 nil（仍走阶梯字号）。
    private static func shotStructureIndex(from title: String) -> Int? {
        guard title.hasPrefix("第"),
              let end = title.firstIndex(of: "杆") else { return nil }
        let raw = String(title[title.index(after: title.startIndex)..<end])
        if let n = Int(raw) { return n }
        let cn: [Character: Int] = [
            "一": 1, "二": 2, "三": 3, "四": 4, "五": 5,
            "六": 6, "七": 7, "八": 8, "九": 9, "十": 10,
        ]
        if raw.count == 1, let n = cn[raw.first!] { return n }
        if raw == "十" { return 10 }
        if raw.hasPrefix("十"), raw.count == 2, let ones = cn[raw.last!] {
            return 10 + ones
        }
        if raw.hasSuffix("十"), raw.count == 2, let tens = cn[raw.first!] {
            return tens * 10
        }
        return nil
    }

    private func sectionCard(_ section: TutorialSection, source: TutorialSection) -> some View {
        let isShot = Self.isShotStructureTitle(source.title)
        let icon = isShot
            ? (source.title.contains("开局") ? "flag.fill" : "number.circle.fill")
            : (Self.sectionIcons[source.title] ?? "doc.text.fill")
        let accentColor = Self.sectionColors[source.title] ?? .btPrimary
        let shotIndex = Self.shotStructureIndex(from: source.title)

        return VStack(alignment: .leading, spacing: Spacing.md) {
            Group {
                HStack(spacing: Spacing.sm) {
                    if isShot, let shotIndex {
                        Text("\(shotIndex)")
                            .font(.btCaption2)
                            .fontWeight(.bold)
                            .foregroundStyle(Color.btBGSecondary)
                            .frame(width: 28, height: 28)
                            .background(Color.btText.opacity(0.85))
                            .clipShape(Circle())
                            .accessibilityHidden(true)
                    } else {
                        Image(systemName: icon)
                            .font(.btFootnote14)
                            .foregroundStyle(isShot ? Color.btText : accentColor)
                            .frame(width: 28, height: 28)
                            .background((isShot ? Color.btText : accentColor).opacity(0.12))
                            .clipShape(Circle())
                            .accessibilityHidden(true)
                    }

                    Text(section.title)
                        .fixedSize(horizontal: false, vertical: true)
                        .font(isShot ? .btTitle2 : .btHeadline)
                        .foregroundStyle(.btText)
                        #if DEBUG && targetEnvironment(simulator)
                        .readerLanguageTestTrigger("tutorialSection_\(source.title)", language: language)
                        #endif
                }

                // content 可缺省或为空串（纯 items 节，如「常见错误与纠正」）：两者都不出段落块。
                if let content = section.content, !content.isEmpty {
                    paragraphs(content)
                }

                if let params = section.params {
                    TutorialReadout(params: params, language: contentLanguage,
                                    identifier: "tutorialParams_" + (section.image ?? source.title))
                }

                if let items = section.items {
                    VStack(alignment: .leading, spacing: Spacing.md) {
                        ForEach(Array(items.enumerated()), id: \.offset) { offset, item in
                            itemRow(item, sourceLabel: source.items?[offset].label ?? item.label)
                        }
                    }
                }
            }
            .padding(.trailing, ScrollControlsMetrics.textClearance)

            // F-TU-01: `image != nil` 但加载失败时显示弱占位（失败 chrome），图注仍可出现。
            if let imageName = section.image {
                let uiImage = artwork.image(named: imageName)
                let hasClip = section.clip.flatMap {
                    DrillContentService.shared.tutorialClipURL(named: $0)
                } != nil
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    if let uiImage {
                        Button {
                            openViewer(at: imageName)
                        } label: {
                            Image(uiImage: uiImage)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(maxWidth: .infinity)
                                .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
                                .overlay(
                                    RoundedRectangle(cornerRadius: BTRadius.sm)
                                        .stroke(.btSeparator, lineWidth: 0.5)
                                )
                                .overlay {
                                    if hasClip {
                                        playBadge
                                    } else {
                                        // F-TU-04：静态配图弱放大角标。
                                        staticExpandBadge
                                    }
                                }
                        }
                        .buttonStyle(BTPressableStyle.row)
                        .accessibilityLabel(section.title)
                        .accessibilityIdentifier("tutorialPoster_\(imageName)")
                    } else {
                        missingImagePlaceholder
                    }

                    if let caption = section.caption {
                        Text(caption)
                            .padding(.trailing, ScrollControlsMetrics.textClearance)
                            .font(.btCaption)
                            .foregroundStyle(.btTextSecondary)
                    }
                }
            }
        }
        .padding(Spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        .padding(.horizontal, Spacing.lg)
        .accessibilityIdentifier("tutorialSection_\(source.title)")
    }

    // MARK: - Section building blocks

    /// 正文：按空行分段渲染，段内支持 inline markdown（**加粗** 等）。
    private func paragraphs(_ content: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            ForEach(Array(content.components(separatedBy: "\n\n").enumerated()), id: \.offset) { _, para in
                Text(Self.inlineMarkdown(para))
                    .font(.btCallout)
                    .foregroundStyle(.btText)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(5)
            }
        }
    }

    private static func inlineMarkdown(_ text: String) -> AttributedString {
        (try? AttributedString(
            markdown: text,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(text)
    }

    /// 「标签 + 正文」条目行：彩色小标签胶囊 + 段落。
    private func itemRow(_ item: TutorialItem, sourceLabel: String) -> some View {
        let color = Self.itemLabelColors[sourceLabel] ?? Color.btTextSecondary
        return HStack(alignment: .top, spacing: Spacing.sm) {
            Text(item.label)
                .font(.btCaption2)
                .fontWeight(.semibold)
                .foregroundStyle(color)
                .padding(.horizontal, Spacing.sm)
                .padding(.vertical, 3)
                .background(color.opacity(0.12))
                .clipShape(Capsule())
                .padding(.top, 1)

            Text(Self.inlineMarkdown(item.text))
                .font(.btCallout)
                .foregroundStyle(.btText)
                .fixedSize(horizontal: false, vertical: true)
                .lineSpacing(5)
        }
    }

    // MARK: - Media (poster + optional motion clip)

    /// 动态片段的播放角标（海报上居中），点击进全屏循环播放（决策 poster_tap）。
    private var playBadge: some View {
        Image(systemName: "play.circle.fill")
            .font(.btDisplay)
            .symbolRenderingMode(.palette)
            .foregroundStyle(.white, .black.opacity(0.35))
            .shadow(color: .black.opacity(0.4), radius: 6, y: 1)
            .accessibilityHidden(true)
    }

    /// F-TU-04：静态配图可放大弱角标（右下，不抢 clip 播放标）。
    private var staticExpandBadge: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.btCaption2)
                    .fontWeight(.semibold)
                    .foregroundStyle(.white)
                    .padding(Spacing.xs)
                    .background(.black.opacity(0.45), in: Circle())
                    .padding(Spacing.sm)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// F-TU-01：配图字段存在但 Bundle 加载失败时的弱占位（不进 Viewer）。
    private var missingImagePlaceholder: some View {
        VStack(spacing: Spacing.sm) {
            Image(systemName: "photo")
                .font(.btTitle)
                .foregroundStyle(.btTextTertiary)
            Text(language.text(.tutorialMissing))
                .font(.btCaption)
                .foregroundStyle(.btTextSecondary)
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 120)
        .background(.btBGTertiary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
        .overlay(
            RoundedRectangle(cornerRadius: BTRadius.sm)
                .stroke(.btSeparator, lineWidth: 0.5)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(language.text(.tutorialMissing))
    }

    private func openViewer(at imageName: String) {
        let available = formations
        guard available.indices.contains(selectedFormation) else { return }
        let formation = available[selectedFormation]
        let items = Self.mediaItems(for: formation.sections, artwork: artwork)
        guard let start = items.firstIndex(where: { $0.id == imageName }) else { return }
        viewer = TutorialMediaViewer.Presentation(formationID: formation.id, startIndex: start)
    }

    /// 收集一组 section 里可全屏浏览的视觉素材（按出现顺序，仅含海报可加载者）。
    static func mediaItems(for sections: [TutorialSection], artwork: TutorialArtworkScope) -> [TutorialMediaItem] {
        sections.compactMap { section in
            guard let imageName = section.image,
                  let poster = artwork.image(named: imageName) else { return nil }
            let clipURL = section.clip.flatMap { DrillContentService.shared.tutorialClipURL(named: $0) }
            // Legacy non-pilot images still carry their own footer.
            var params: TutorialShotParams?
            #if DEBUG
            if TutorialPilotArtwork.includes(imageName) { params = section.params }
            #endif
            return TutorialMediaItem(id: imageName, poster: poster, clipURL: clipURL,
                                     caption: section.caption, params: params)
        }
    }
}

// MARK: - Resolved Formation (unified single/multi-formation model)

private struct ResolvedFormation: Identifiable {
    let id: String
    /// nil 表示单球形（合成的默认球形），不显示分段标签。
    let title: String?
    let sections: [TutorialSection]
}

// MARK: - Tutorial Media Item

struct TutorialMediaItem: Identifiable {
    /// 用 section 的 image 名做稳定标识。
    let id: String
    let poster: UIImage
    /// 非空表示这是动态演示（mp4），全屏时循环播放；nil 则为可缩放静态图。
    let clipURL: URL?
    let caption: String?
    let params: TutorialShotParams?
}

// MARK: - Fullscreen Media Viewer (gallery paging + zoom + swipe-to-dismiss)

private struct TutorialGallery: View {
    let drill: DrillContent
    let artwork: TutorialArtworkScope
    let formationID: String
    let startIndex: Int
    @Environment(\.cueLanguage) private var language

    var body: some View {
        let display = CueDrillText.resolve(drill: drill, language: language)
        let sections = display.formations?.first { $0.id == formationID }?.sections ?? display.sections ?? []
        TutorialMediaViewer(items: TutorialReader.mediaItems(for: sections, artwork: artwork),
                            startIndex: startIndex,
                            language: display.isLocalized ? language : .simplified)
    }
}

struct TutorialMediaViewer: View {
    struct Presentation: Identifiable {
        let id = UUID()
        let formationID: String
        let startIndex: Int
    }

    let items: [TutorialMediaItem]
    @State private var index: Int
    /// F-TU-10：fullScreenCover 进场短 opacity/scale 过渡。
    @State private var entranceReady = false
    @Environment(\.dismiss) private var dismiss

    let language: CueLanguage
    @Environment(\.cueLanguage) private var interfaceLanguage

    init(items: [TutorialMediaItem], startIndex: Int, language: CueLanguage) {
        self.language = language
        self.items = items
        _index = State(initialValue: max(0, min(startIndex, items.count - 1)))
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.ignoresSafeArea()

            if items.contains(where: { $0.params != nil }) {
                // Keep controls away from the corner pockets, including on the opening diagram.
                VStack(spacing: 0) {
                    topBar
                    pages
                }
            } else {
                pages.ignoresSafeArea()
                topBar
            }
        }
        .statusBarHidden()
        .opacity(entranceReady ? 1 : 0)
        .scaleEffect(entranceReady ? 1 : 0.98)
        .onAppear {
            withAnimation(BTMotion.springPanel) {
                entranceReady = true
            }
        }
    }

    private var pages: some View {
        TabView(selection: $index) {
            ForEach(Array(items.enumerated()), id: \.offset) { i, item in
                TutorialMediaPage(item: item, language: language, isActive: i == index, onDismiss: { dismiss() })
                    .tag(i)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
    }

    private var topBar: some View {
        HStack {
            if items.count > 1 {
                // F-TU-07：保留 n/N，关闭系统页点，避免双重进度。
                Text("\(index + 1) / \(items.count)")
                    .font(.btFootnote)
                    .accessibilityIdentifier("tutorialMediaPosition")
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(.horizontal, Spacing.md)
                    .padding(.vertical, Spacing.xs)
                    .background(.black.opacity(0.35), in: Capsule())
                    #if DEBUG && targetEnvironment(simulator)
                    .readerLanguageTestTrigger("tutorialMediaPosition", language: interfaceLanguage)
                    #endif
            }
            Spacer()
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    // F-TU-08：关闭钮收编 Font.bt*。
                    .font(.btDisplaySmall)
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, .white.opacity(0.25))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(interfaceLanguage.text(.tutorialCloseImage))
            .accessibilityIdentifier("tutorialMediaClose")
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.top, Spacing.sm)
    }
}

/// 单页媒体：媒体 + caption 共享下滑偏移（F-TU-03）。
private struct TutorialMediaPage: View {
    let item: TutorialMediaItem
    let language: CueLanguage
    let isActive: Bool
    let onDismiss: () -> Void

    @State private var dismissDrag: CGFloat = 0

    private var dismissOpacity: Double {
        Double(max(0.4, 1.0 - abs(dismissDrag) / 400.0))
    }

    var body: some View {
        VStack(spacing: Spacing.md) {
            if let clipURL = item.clipURL {
                ZoomableContainer(
                    swipeToDismiss: true,
                    onDismiss: onDismiss,
                    dismissDrag: $dismissDrag
                ) {
                    LoopingPlayerView(url: clipURL, isActive: isActive)
                }
            } else {
                ZoomableContainer(
                    swipeToDismiss: true,
                    onDismiss: onDismiss,
                    dismissDrag: $dismissDrag
                ) {
                    Image(uiImage: item.poster)
                        .resizable()
                        .scaledToFit()
                }
            }

            if let params = item.params {
                TutorialReadout(params: params, language: language,
                                identifier: "tutorialMediaParams_" + item.id)
                    .environment(\.colorScheme, .dark)
                    .padding(.horizontal, Spacing.lg)
            }

            if let caption = item.caption {
                Text(caption)
                    .font(.btCaption)
                    .foregroundStyle(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Spacing.xl)
                    .padding(.bottom, Spacing.xxl)
            }
        }
        // F-TU-03：caption 与媒体一体跟手下滑 / 淡出。
        .offset(y: dismissDrag)
        .opacity(dismissOpacity)
    }
}

// MARK: - Zoomable Container (reusable: pinch + double-tap zoom, drag pan, optional swipe-down dismiss)

/// 通用「可缩放容器」（ADR-P12-02）：把任意内容（图片 / 视频播放层）包成可捏合/双击放大、
/// 放大后拖动平移；`swipeToDismiss` 开启时未放大状态下纵向下滑关闭（横向留给 TabView 翻页）。
/// 内部不依赖内容类型，故精讲静态图、精讲 clip、详情页示范视频可共用同一套缩放逻辑。
struct ZoomableContainer<Content: View>: View {
    private let swipeToDismiss: Bool
    private let onDismiss: (() -> Void)?
    /// When non-nil, parent owns dismiss offset/opacity (F-TU-03); this view only drives the binding.
    private let externalDismissDrag: Binding<CGFloat>?
    private let content: Content

    init(swipeToDismiss: Bool = false,
         onDismiss: (() -> Void)? = nil,
         dismissDrag: Binding<CGFloat>? = nil,
         @ViewBuilder content: () -> Content) {
        self.swipeToDismiss = swipeToDismiss
        self.onDismiss = onDismiss
        self.externalDismissDrag = dismissDrag
        self.content = content()
    }

    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    @State private var internalDismissDrag: CGFloat = 0

    private let maxScale: CGFloat = 4
    private let dismissThreshold: CGFloat = 120

    private var dismissDragValue: CGFloat {
        externalDismissDrag?.wrappedValue ?? internalDismissDrag
    }

    private func setDismissDrag(_ value: CGFloat) {
        if let externalDismissDrag {
            externalDismissDrag.wrappedValue = value
        } else {
            internalDismissDrag = value
        }
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .scaleEffect(scale)
            // Parent applies dismiss offset when `externalDismissDrag` is set (F-TU-03).
            .offset(
                x: offset.width,
                y: offset.height + (externalDismissDrag == nil ? dismissDragValue : 0)
            )
            .opacity(
                swipeToDismiss && scale <= 1 && externalDismissDrag == nil
                    ? Double(max(0.4, 1.0 - abs(dismissDragValue) / 400.0))
                    : 1.0
            )
            // Reject 1x horizontal drags before recognition, rather than merely
            // doing nothing in onChanged after the pager has already lost the touch.
            .overlay {
                TutorialMediaPanSurface(scale: scale, allowsDismiss: swipeToDismiss,
                                        onChanged: updateDrag, onEnded: finishDrag)
            }
            .simultaneousGesture(magnification)
            .onTapGesture(count: 2) { toggleZoom() }
            // F-TU-02：不对手势 onChanged 驱动值挂隐式 animation；松手/双击才用 spring。
    }

    private var magnification: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    scale = min(max(lastScale * value, 1), maxScale)
                }
            }
            .onEnded { _ in
                lastScale = scale
                if scale <= 1 {
                    withAnimation(.interactiveSpring()) { resetPan() }
                }
            }
    }

    private func updateDrag(_ translation: CGSize) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            if scale > 1 {
                offset = CGSize(width: lastOffset.width + translation.width,
                                height: lastOffset.height + translation.height)
            } else if swipeToDismiss {
                setDismissDrag(max(0, translation.height))
            }
        }
    }

    private func finishDrag(_ translation: CGSize, cancelled: Bool) {
        if scale > 1 {
            lastOffset = offset
        } else if !cancelled, swipeToDismiss,
                  translation.height > dismissThreshold,
                  translation.height > abs(translation.width) {
            onDismiss?()
        } else {
            withAnimation(.interactiveSpring()) { setDismissDrag(0) }
        }
    }

    private func toggleZoom() {
        withAnimation(.interactiveSpring()) {
            if scale > 1 {
                scale = 1; lastScale = 1; resetPan()
            } else {
                scale = 2.5; lastScale = 2.5
            }
        }
    }

    private func resetPan() {
        offset = .zero
        lastOffset = .zero
    }
}

/// A directional recognizer rejects horizontal drags before recognition at 1x,
/// so the enclosing page TabView can receive them on every supported iOS version.
private struct TutorialMediaPanSurface: UIViewRepresentable {
    let scale: CGFloat
    let allowsDismiss: Bool
    let onChanged: (CGSize) -> Void
    let onEnded: (CGSize, Bool) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isMultipleTouchEnabled = true
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.dragged(_:)))
        pan.maximumNumberOfTouches = 1
        pan.cancelsTouchesInView = false
        pan.delegate = context.coordinator
        view.addGestureRecognizer(pan)
        view.isAccessibilityElement = true
        view.accessibilityIdentifier = "tutorialMediaZoom"
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.parent = self
        let language = context.environment.cueLanguage
        view.accessibilityLabel = language.text(.tutorialMedia)
        view.accessibilityValue = language.tutorialZoom(percent: Int((scale * 100).rounded()))
    }

    static func shouldBegin(scale: CGFloat, allowsDismiss: Bool, velocity: CGPoint) -> Bool {
        scale > 1 || (allowsDismiss && velocity.y > abs(velocity.x))
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: TutorialMediaPanSurface
        init(_ parent: TutorialMediaPanSurface) { self.parent = parent }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            return TutorialMediaPanSurface.shouldBegin(
                scale: parent.scale, allowsDismiss: parent.allowsDismiss,
                velocity: pan.velocity(in: pan.view?.window)
            )
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            guard let scroll = other.view as? UIScrollView,
                  other === scroll.panGestureRecognizer,
                  let view = gestureRecognizer.view else { return false }
            // Paging waits for our direction decision. A 1x horizontal drag fails
            // immediately; a zoomed pan or downward dismissal stays in this page.
            return view.isDescendant(of: scroll)
        }

        @objc func dragged(_ pan: UIPanGestureRecognizer) {
            let translation = pan.translation(in: pan.view?.window)
            let delta = CGSize(width: translation.x, height: translation.y)
            switch pan.state {
            case .began, .changed: parent.onChanged(delta)
            case .ended: parent.onEnded(delta, false)
            case .cancelled, .failed: parent.onEnded(delta, true)
            default: break
            }
        }
    }
}

// MARK: - Looping Player (muted, no controls, auto loop)

private struct LoopingPlayerView: UIViewRepresentable {
    let url: URL
    let isActive: Bool

    func makeUIView(context: Context) -> LoopingPlayerUIView {
        LoopingPlayerUIView(url: url)
    }

    func updateUIView(_ uiView: LoopingPlayerUIView, context: Context) {
        if isActive { uiView.play() } else { uiView.pause() }
    }

    static func dismantleUIView(_ uiView: LoopingPlayerUIView, coordinator: ()) {
        uiView.pause()
    }
}

private final class LoopingPlayerUIView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    private var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    private let queuePlayer = AVQueuePlayer()
    private var looper: AVPlayerLooper?

    init(url: URL) {
        super.init(frame: .zero)
        let item = AVPlayerItem(url: url)
        looper = AVPlayerLooper(player: queuePlayer, templateItem: item)
        queuePlayer.isMuted = true
        playerLayer.player = queuePlayer
        playerLayer.videoGravity = .resizeAspect
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func play() { queuePlayer.play() }
    func pause() { queuePlayer.pause() }
}

#Preview("Light") {
    NavigationStack {
        DrillTutorialView(drill: DrillContent(
            id: "drill_c001",
            nameZh: "半台直线球",
            nameEn: "Half-Table Straight Shot",
            category: "accuracy",
            subcategory: "straight",
            ballType: ["chinese8"],
            level: "L0",
            difficulty: 1,
            isPremium: false,
            description: "将目标球从半台距离沿直线打入右侧中袋，训练基础瞄准稳定性与出杆方向。",
            coachingPoints: ["保持出杆方向与瞄准线严格一致"],
            standardCriteria: "15球进10球",
            sets: .init(defaultSets: 3, defaultBallsPerSet: 15),
            animation: DrillAnimation(
                cueBall: BallAnimation(start: CanvasPoint(x: 0.5, y: 0.25), path: []),
                targetBall: BallAnimation(start: CanvasPoint(x: 0.5, y: 0.43), path: []),
                pocket: "bottomCenter",
                cueDirection: CanvasPoint(x: 0.5, y: 0.0)
            ),
            tutorial: DrillTutorial(
                tutorialKind: .multiShot,
                sections: [
                TutorialSection(title: "技术原理", content: "示例内容"),
                TutorialSection(title: "动作要领", content: "示例内容"),
                TutorialSection(title: "常见错误与纠正", content: "示例内容"),
                TutorialSection(title: "进阶练习", content: "示例内容"),
            ])
        ))
    }
}

/// Shared section title → icon/color maps for `DrillTutorialView` (v26 W0).
/// Extracted so unit tests can assert ruleset titles have dedicated chrome
/// (not the `doc.text.fill` / `.btPrimary` fallback).
enum DrillTutorialSectionChrome {
    static let icons: [String: String] = [
        "技术原理": "lightbulb.fill",
        "动作要领": "scope",
        "常见错误与纠正": "exclamationmark.triangle.fill",
        "进阶练习": "arrow.up.right.circle.fill",
        // ruleset template (tutorial-migration SKILL §C)
        "怎么摆": "square.grid.3x3.fill",
        "怎么计分": "list.number",
        "失败判定": "xmark.octagon.fill",
        "进阶变体": "arrow.triangle.branch",
    ]

    static let colors: [String: Color] = [
        "技术原理": .blue,
        "动作要领": .btPrimary,
        "常见错误与纠正": .orange,
        "进阶练习": .purple,
        // ruleset template (tutorial-migration SKILL §C)
        "怎么摆": .teal,
        "怎么计分": .indigo,
        "失败判定": .red,
        "进阶变体": .mint,
    ]

    static let rulesetTitles = ["怎么摆", "怎么计分", "失败判定", "进阶变体"]

    static let fallbackIcon = "doc.text.fill"
}
