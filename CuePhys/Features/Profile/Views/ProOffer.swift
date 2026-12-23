import SwiftUI

/// Keep the account paywall in the full iPad window, including Split View.
struct MembershipPresentation: ViewModifier {
    @Binding var isPresented: Bool
    var initialProductID: String?
    var handlesAccountConsent = false

    func body(content: Content) -> some View {
        if UIDevice.current.userInterfaceIdiom == .pad {
            content.fullScreenCover(isPresented: $isPresented) { offer }
        } else {
            content.sheet(isPresented: $isPresented) { offer }
        }
    }

    private var offer: some View {
        SubscriptionView(initialProductID: initialProductID, handlesAccountConsent: handlesAccountConsent)
    }
}

/// The purchase and account pages share one catalogue. StoreKit stays in the host.
struct ProOffer<TopBar: View, Account: View, Footer: View>: View {
    let status: Bool
    let unlocked: Bool
    let subtitle: String
    @ViewBuilder let topBar: TopBar
    @ViewBuilder let account: Account
    @ViewBuilder let footer: Footer
    @Environment(\.cueLanguage) private var language
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var plans: [OfficialPlan] = []
    @State private var drills: [DrillContent] = []
    @State private var panel: Panel?

    private var largeEnglishOffer: Bool {
        !status && language == .english && typeSize.isAccessibilitySize
    }

    private enum Panel: String, Identifiable, CaseIterable {
        case plans, drills, tools
        var id: String { rawValue }
        var title: CueLanguage.Key {
            switch self {
            case .plans: .offerPlans
            case .drills: .offerGuides
            case .tools: .offerTools
            }
        }
    }

    private static var tools: [(AngleRoute, CueLanguage.Key, CueLanguage.Key)] {
        let entries: [(AngleRoute, CueLanguage.Key, CueLanguage.Key)] = [
            (.separationAngleAtlas, .offerSeparation, .offerSeparationDetail),
            (.cushionEnglishAtlas, .offerSpin, .offerSpinDetail),
            (.positionPlaySolver, .offerSolver, .offerSolverDetail),
            (.planThree, .offerThree, .offerThreeDetail),
            (.snakePractice, .offerSnake, .offerSnakeDetail),
            (.ballExtraction, .offerPhoto, .offerPhotoDetail),
            (.bankShot, .offerBank, .offerBankDetail),
            (.diamondSystem, .offerDiamond, .offerDiamondDetail)
        ]
        return entries.filter { $0.0.requiresPremium }
    }

    var body: some View {
        offerLayout
            .background {
                CueBrand.deep.ignoresSafeArea()
                if UIDevice.current.userInterfaceIdiom == .pad {
                    DailyTableOrientation(landscape: false, allowsTabletRotation: true, restoresPreviousOwner: true)
                }
            }
            .foregroundStyle(CueBrand.paper)
            .task {
                guard plans.isEmpty else { return }
                let catalogue = await PlanContentService.shared.loadAllPlans()
                let library = await DrillContentService.shared.loadFallbackDrills()
                guard !Task.isCancelled else { return }
                plans = catalogue.filter(\.isPremium)
                drills = library.filter(\.isPremium)
            }
            .sheet(item: $panel) { detail($0) }
    }

    @ViewBuilder
    private var offerLayout: some View {
        if largeEnglishOffer {
            // Wrapped restore text reserves its full height above the scrollable content.
            VStack(spacing: 0) {
                topBar.padding(.bottom, Spacing.sm)
                catalogue
            }
        } else {
            catalogue
        }
    }

    private var catalogue: some View {
        GeometryReader { geo in
            let wide = geo.size.width >= 860 && geo.size.width > geo.size.height
            let compact = geo.size.height < 740
            let tablet = geo.size.width >= 640 && geo.size.height >= 790
            let inset: CGFloat = geo.size.width < 380 ? 16 : 24
            let width = wide ? geo.size.width * 0.53 : geo.size.width
            ZStack(alignment: .top) {
                HStack(spacing: 0) {
                    if wide {
                        hero(wide: true, compact: compact)
                            .frame(width: geo.size.width - width)
                    }
                    VStack(spacing: 0) {
                        ScrollViewReader { reader in
                            ScrollView {
                                VStack(spacing: 0) {
                                    if !wide {
                                        hero(wide: false, compact: compact)
                                            .frame(height: compact ? 156 : geo.size.height * (tablet ? 0.335 : 0.255))
                                    }
                                    VStack(spacing: compact ? 6 : 14) {
                                        highlights(compact: compact, tablet: tablet)
                                        comparison(compact: compact, tablet: tablet)
                                        Button {
                                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                                                reader.scrollTo("pro.benefits", anchor: .top)
                                            }
                                        } label: {
                                            Label(language.text(.offerViewAll), systemImage: "chevron.down")
                                                .font(.subheadline).frame(minHeight: 44)
                                        }
                                        .buttonStyle(.plain).foregroundStyle(CueBrand.paper.opacity(0.72))
                                        .accessibilityIdentifier("subscription.allBenefits")
                                        account
                                        ProBenefitsSections(isUnlocked: unlocked)
                                            .padding(.top, status || wide ? 12 : 58)
                                            .id("pro.benefits")
                                    }
                                    .padding(.horizontal, inset).padding(.bottom, 32)
                                    .frame(maxWidth: 650)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .overlay(alignment: .top) {
                                if !status && !wide && !largeEnglishOffer {
                                    LinearGradient(colors: [CueBrand.deep.opacity(0.86), .clear],
                                                   startPoint: .top, endPoint: .bottom)
                                        .frame(height: 64).allowsHitTesting(false)
                                }
                            }
                            .accessibilityIdentifier(status ? "subscription.statusScroll" : "subscription.scroll")
                        }
                        footer
                            .padding(.horizontal, inset).padding(.vertical, 8).frame(maxWidth: 600)
                    }
                    .frame(width: width)
                    .padding(.top, wide && !status && !largeEnglishOffer ? 58 : 0)
                }
                if !largeEnglishOffer { topBar }
            }
        }
    }

    private func hero(wide: Bool, compact: Bool) -> some View {
        GeometryReader { geo in
            let size: CGFloat = wide ? min(49, geo.size.width * 0.083) :
                (compact ? 24 : min(52, max(31, geo.size.width * 0.066)))
            let height = wide ? min(geo.size.height, geo.size.width * 1.24) : geo.size.height
            ZStack(alignment: .bottomLeading) {
                let zoom: CGFloat = wide ? 1.54 : (geo.size.width < 600 ? 1.11 : 1)
                BrandPoster(name: "pro")
                    .frame(width: geo.size.width * zoom, height: height)
                    .offset(x: geo.size.width * (1 - zoom) * (wide ? 0.70 : 0.07))
                    .frame(width: geo.size.width, height: height, alignment: .leading)
                    .clipped()
                    .mask(LinearGradient(stops: [
                        .init(color: .black, location: 0.46), .init(color: .clear, location: 1)
                    ], startPoint: .top, endPoint: .bottom))
                    .overlay(LinearGradient(colors: [CueBrand.deep.opacity(0.57), .clear],
                                            startPoint: .leading, endPoint: .trailing))
                    .mask(LinearGradient(colors: [.black, .black, .black, wide ? .clear : .black],
                                         startPoint: .leading, endPoint: .trailing))
                VStack(spacing: 0) {
                    CueBrand.mark(size * (wide ? 2.8 : compact ? 2.3 : 3.2), premium: true)
                        .frame(height: size * (wide ? 2.45 : compact ? 1.94 : 2.65))
                    HStack(spacing: size * 0.20) {
                        Text(verbatim: "CuePhys")
                        Text(verbatim: "Pro").foregroundStyle(CueBrand.gold)
                    }.font(.system(size: size, weight: .bold)).tracking(-size * 0.052)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(status ? "CuePhys Pro" : language.text(.profileUnlock)
                            .replacingOccurrences(of: "{app}", with: AppMetadata.displayName))
                    Text(subtitle).font(size >= 40 ? .title3 : .subheadline.weight(.medium)).foregroundStyle(CueBrand.gold)
                        .multilineTextAlignment(.center).padding(.top, compact ? 3 : 8)
                        .lineLimit(2).minimumScaleFactor(0.8)
                }
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .frame(maxWidth: geo.size.width * 0.60)
                .padding(.bottom, wide ? height * 0.16 : (size >= 40 ? 34 : 8))
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private func highlights(compact: Bool, tablet: Bool) -> some View {
        VStack(spacing: 0) {
            ForEach(Panel.allCases) { section in
                let total = section == .plans ? plans.count : (section == .drills ? drills.count : Self.tools.count)
                let lessons = plans.flatMap(\.stages).flatMap(\.lessons).count
                if section != .plans { Divider().overlay(.white.opacity(0.1)) }
                Button { panel = section } label: {
                    Group {
                        if largeEnglishOffer {
                            VStack(alignment: .leading, spacing: Spacing.sm) {
                                HStack {
                                    Text(total == 0 ? "–" : String(total))
                                        .font(.headline).monospacedDigit().foregroundStyle(CueBrand.gold)
                                    Spacer()
                                    Image(systemName: "chevron.right").font(.footnote).opacity(0.6)
                                }
                                Text(language.text(section.title)).font(.headline)
                                Text(summary(section, lessons: lessons))
                                    .font(.footnote).foregroundStyle(CueBrand.paper.opacity(0.72))
                            }
                        } else {
                            HStack(spacing: compact ? 10 : 16) {
                                HStack(alignment: .lastTextBaseline, spacing: 4) {
                                    Text(total == 0 ? "–" : String(total))
                                        .font(.system(size: compact ? 31 : (tablet ? 52 : 38), weight: .semibold, design: .rounded))
                                    if language != .english {
                                        Text(language.text(section == .plans ? .offerPlanUnit : .offerItemUnit)).font(.subheadline.bold())
                                    }
                                }.foregroundStyle(CueBrand.gold).frame(width: language == .english ? (tablet ? 74 : 52) : (compact ? 66 : (tablet ? 105 : 78)), alignment: .trailing)
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(language.text(section.title)).font(tablet ? .title2.bold() : .headline)
                                    Text(summary(section, lessons: lessons))
                                        .font(tablet ? .body : .footnote).foregroundStyle(CueBrand.paper.opacity(0.72))
                                }.frame(maxWidth: .infinity, alignment: .leading)
                                Image(systemName: "chevron.right").font(.footnote).opacity(0.6)
                            }
                        }
                    }
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 8).frame(minHeight: compact ? 59 : (tablet ? 103 : 76)).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("subscription.catalog.\(section)")
            }
        }
    }

    private func summary(_ section: Panel, lessons: Int) -> String {
        switch section {
        case .plans: lessons > 0 ? language.countText(.offerLessons, lessons) : language.text(.offerPlanTopics)
        case .drills: language.text(.offerGuideExamples)
        case .tools: language.text(.offerToolExamples)
        }
    }

    @ViewBuilder
    private func comparison(compact: Bool, tablet: Bool) -> some View {
        let racks = TrainingProject.multiBall.freeDailyLimit
        let rows = [
            [language.text(status && unlocked ? .offerMyBenefits : .offerBenefits), language.text(.offerFree), "Pro"],
            [language.text(.offerRunout), language.text(.offerOneRack), language.text(.offerUnlimitedRacks)],
            [language.text(.offerCategories), language.countText(.offerQuestions, TrainingProject.ordinaryFreeDailyLimit),
             language.text(.offerUnlimitedQuestions)],
            [language.text(.offerPosition), racks == 1 ? language.text(.offerOneRack) : language.countText(.offerRacks, racks),
             language.text(.offerUnlimitedRacks)],
            [language.text(.offerHistory), language.countText(.offerDays, HistoryAccessController.freeDaysLimit),
             language.text(.offerAllHistory)]
        ]
        if largeEnglishOffer {
            VStack(alignment: .leading, spacing: Spacing.md) {
                Text(rows[0][0]).font(.headline).accessibilityAddTraits(.isHeader)
                ForEach(rows.indices.dropFirst(), id: \.self) { i in
                    Divider().overlay(.white.opacity(0.1))
                    VStack(alignment: .leading, spacing: Spacing.sm) {
                        Text(rows[i][0]).font(.headline)
                        Text(rows[0][1] + " · " + rows[i][1]).foregroundStyle(CueBrand.paper.opacity(0.72))
                        Text(rows[0][2] + " · " + rows[i][2]).fontWeight(.semibold).foregroundStyle(CueBrand.gold)
                    }
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            VStack(spacing: 0) {
                ForEach(rows.indices, id: \.self) { i in
                    HStack(spacing: 0) {
                        ForEach(0..<3, id: \.self) { col in
                            Text(rows[i][col])
                                .font(tablet ? (i == 0 ? .title2 : .title3) : (i == 0 && col != 1 ? .headline : (compact ? .footnote : .subheadline)))
                                .fontWeight(col == 2 ? .semibold : .regular)
                                .foregroundStyle(col == 2 ? CueBrand.gold : CueBrand.paper.opacity(col == 1 ? 0.72 : 1))
                                .multilineTextAlignment(col == 0 ? .leading : .center)
                                .minimumScaleFactor(0.82)
                                .frame(maxWidth: .infinity, alignment: col == 0 ? .leading : .center)
                        }
                    }.frame(minHeight: compact ? 30 : (tablet ? 51 : 37)).padding(.vertical, 1)
                        .accessibilityElement(children: .combine)
                }
            }
            .background(alignment: .trailing) {
                GeometryReader { area in
                    RoundedRectangle(cornerRadius: 13).fill(CueBrand.gold.opacity(0.07))
                        .frame(width: area.size.width / 3).frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
        }
    }

    private func detail(_ section: Panel) -> some View {
        NavigationStack {
            List {
                switch section {
                case .plans:
                    ForEach(plans) { plan in
                        let copy = CuePlanText.resolve(planID: plan.id, language: language)
                        DisclosureGroup(copy.text("nameZh", fallback: plan.nameZh)) {
                            ForEach(plan.stages) { stage in
                                Section(copy.text(stage.id + "/title", fallback: stage.title)) {
                                    ForEach(stage.lessons) { lesson in
                                        Text(copy.text(lesson.id + "/title", fallback: lesson.title))
                                    }
                                }
                            }
                        }
                    }
                case .drills:
                    ForEach(drills) { drill in
                        Text(CueDrillText.resolve(drill: drill, language: language).name)
                    }
                case .tools:
                    ForEach(Self.tools, id: \.0) { item in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(language.text(item.1)).foregroundStyle(CueBrand.gold)
                            Text(language.text(item.2)).font(.subheadline)
                        }
                    }
                }
            }
            .listStyle(.plain).scrollContentBackground(.hidden)
            .background(CueBrand.deep.ignoresSafeArea())
            .navigationTitle(language.text(section.title)).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(language.text(.layoutFinish)) { panel = nil }.accessibilityIdentifier("subscription.catalog.done")
                }
            }
        }.preferredColorScheme(.dark).tint(CueBrand.gold)
    }
}
