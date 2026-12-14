import SwiftUI

@main struct Lab: App {
    @StateObject private var session = Session()
    var body: some Scene {
        WindowGroup {
            Course(session: session)
                .environment(\.locale, Locale(identifier: session.lesson.language.resolved.rawValue))
                .tint(Color("btPrimary"))
        }
    }
}

struct Course: View {
    @ObservedObject var session: Session
    @State private var settings = false
    @State private var history = false
    @State private var tips = false
    private let brand = Color("btPrimary")
    private let muted = Color("btTextSecondary")
    private var state: Lesson { session.lesson }
    private func t(_ key: String) -> String { state.language.text(key) }
    private func label(_ key: String) -> Text { Text(verbatim: t(key)) }
    private func duration(_ seconds: Int) -> String { String(format: "%02d:%02d",seconds/60,seconds%60) }
    private func heading(_ title: String) -> some View {
        Text(verbatim: title).font(.system(.largeTitle, design: .rounded, weight: .bold))
            .accessibilityAddTraits(.isHeader).fixedSize(horizontal: false, vertical: true)
    }
    private func link(_ key: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(t(key), systemImage: icon).font(.headline).frame(minHeight: 44)
        }.accessibilityIdentifier(key)
    }
    private func figure(_ name:String, _ ext:String) -> Image {
        guard let path = Bundle.main.path(forResource:name,ofType:ext),
              let decoded = UIImage(contentsOfFile:path) else { preconditionFailure("Figure missing: \(name)") }
        return Image(uiImage:decoded)
    }
    private func thumbnail(_ warm: Bool) -> some View {
        figure(warm ? "drill_c001" : "drill_c010","png").resizable().scaledToFit()
            .frame(maxWidth: 470).frame(maxWidth: .infinity)
            .accessibilityLabel(t(warm ? "warm" : "lesson"))
    }
    private var toolbar: some View {
        HStack {
            if state.chapter != nil || history {
                Button { session.update { $0.chapter = nil }; history = false } label: {
                    Image(systemName: "chevron.backward").frame(width: 44,height: 44)
                }.accessibilityLabel(t("back")).accessibilityIdentifier("close")
            } else {
                Button { history = true } label: {
                    Image(systemName:"clock.arrow.circlepath").frame(width:44,height:44)
                }.accessibilityLabel(t("history")).accessibilityIdentifier("history")
            }
            Spacer()
            Text(verbatim:"CuePhys").font(.headline.bold()).foregroundStyle(Color("btText"))
            Spacer()
            Button { settings = true } label: {
                Image(systemName:"globe").frame(width:44,height:44)
            }.accessibilityLabel(t("language")).accessibilityIdentifier("language")
        }.foregroundStyle(brand).padding(.horizontal,Spacing.lg)
    }
    var body: some View {
        VStack(spacing:0) {
            toolbar
            ScrollView {
                VStack(alignment:.leading, spacing:Spacing.lg) {
                    if session.issue { label("issue") }
                    else if history { log }
                    else if let n = state.chapter { guide(n) }
                    else {
                        switch state.page {
                        case .home: home
                        case .train: training
                        case .review, .done: summary
                        }
                    }
                }.padding(Spacing.lg).frame(maxWidth:640,alignment:.leading).frame(maxWidth:.infinity)
            }
            .id("\(state.page)-\(state.chapter ?? -1)-\(history)-\(state.index)")
            .safeAreaInset(edge:.bottom, spacing:0) {
                if !session.issue && !history {
                    VStack(spacing:Spacing.sm) { actions }.padding(.horizontal,Spacing.lg).padding(.vertical,Spacing.sm)
                        .frame(maxWidth:640).frame(maxWidth:.infinity).background(.regularMaterial)
                }
            }
        }
        .background(Color("btBG").ignoresSafeArea())
        .sheet(isPresented:$settings) {
            NavigationStack {
                List {
                    Section {
                        ForEach(Language.allCases,id:\.self) { option in
                            Button {
                                session.update { $0.language = option }; settings = false
                            } label: {
                                HStack {
                                    VStack(alignment:.leading) {
                                        Text(verbatim:option == .auto ? t("auto") : option.name)
                                        if option == .auto { Text(verbatim:option.name).font(.footnote).foregroundStyle(muted) }
                                    }
                                    Spacer()
                                    if state.language == option { Image(systemName:"checkmark").foregroundStyle(brand) }
                                }.foregroundStyle(Color("btText")).frame(minHeight:44).contentShape(Rectangle())
                            }.accessibilityIdentifier("choose."+option.rawValue)
                                .accessibilityAddTraits(option == state.language ? .isSelected : [])
                        }
                    } footer: { label("explain") }
                }.navigationTitle(t("language")).navigationBarTitleDisplayMode(.inline)
                    .toolbar { Button(t("close")) { settings = false } }
            }.presentationDetents([.large])
        }
    }
    @ViewBuilder private var home: some View {
        Text(verbatim:t("plan")+" · "+t("stage")).font(.subheadline.bold()).foregroundStyle(brand)
        heading(t("lesson"))
        Label(t("duration"),systemImage:"clock").foregroundStyle(muted)
        thumbnail(false)
        VStack(alignment:.leading,spacing:Spacing.lg) {
            ForEach(0..<3,id:\.self) { n in
                HStack(alignment:.top,spacing:Spacing.md) {
                    Text(verbatim:"0\(n+1)").monospacedDigit().font(.headline).foregroundStyle(brand)
                    VStack(alignment:.leading,spacing:Spacing.xs) {
                        Text(verbatim:t("phase\(n)")+" · \([20,50,5][n]) "+t("minute")).font(.subheadline.weight(.semibold)).foregroundStyle(brand)
                        label(["warm","lesson","review"][n]).font(.headline)
                        if n < 2 { label("dose\(n)").foregroundStyle(muted).font(.subheadline) }
                    }
                }
            }
        }.card()
        link("read",icon:"book") { session.update { $0.chapter = 0 } }
    }
    @ViewBuilder private var training: some View {
        let warm = state.isWarm
        let number = warm ? state.index+1 : state.index-4
        let count = warm ? 5 : 7
        Text(verbatim:t(warm ? "phase0":"phase1")+" · "+String(format:t("set"),number,count))
            .font(.headline).foregroundStyle(brand).accessibilityIdentifier("set")
        heading(t(state.titleKey))
        ProgressView(value:Double(number),total:Double(count)).accessibilityLabel(t(state.titleKey))
        HStack {
            TimelineView(.periodic(from: .now, by: 1)) { tick in
                Label(duration(state.elapsed(tick.date)),systemImage:"timer").monospacedDigit()
                    .accessibilityIdentifier("elapsed")
            }
            Spacer()
            Button {
                session.update { if $0.started == nil { $0.started = Date() } else { $0.pause() } }
            } label: { Image(systemName:state.started == nil ? "play.fill":"pause.fill").frame(width:44,height:44) }
                .accessibilityLabel(t(state.started == nil ? "resume":"pause")).accessibilityIdentifier("timer")
        }
        thumbnail(warm)
        VStack(alignment:.leading,spacing:Spacing.sm) {
            label("title").font(.headline).foregroundStyle(brand)
            label(warm ? "goal0":"goal1").fixedSize(horizontal:false,vertical:true)
                .accessibilityIdentifier("goal")
            DisclosureGroup(isExpanded:$tips) {
                ForEach(warm ? [0]:[1,2,3],id:\.self) { i in
                    label("tip\(i)").padding(.top,Spacing.sm).frame(maxWidth:.infinity,alignment:.leading)
                }
            } label: { label("tips").font(.headline).frame(minHeight:44) }
        }.card()
        if !warm { link("read",icon:"book") { session.update { $0.chapter = $0.index-3 } } }
        if state.index>0 && !state.editing {
            link("prev",icon:"arrow.backward") { session.update { $0.index -= 1 } }
        }
    }
    private func adjust(_ change: Int) -> some View {
        let key = change>0 ? "inc":"dec"
        return Button {
            session.update { value in
                let pos=value.index
                value.scores[pos]=min(value.total,max(0,value.scores[pos]+change))
            }
        } label: { Image(systemName:change>0 ? "plus":"minus").font(.title3.bold()).frame(width:48,height:48).background(Color("btPrimaryMuted"),in:Circle()) }
            .disabled(change>0 ? state.scores[state.index]>=state.total : state.scores[state.index]<=0)
            .accessibilityIdentifier(key).accessibilityLabel(t(key))
    }
    @ViewBuilder private var actions: some View {
        if let n=state.chapter {
            HStack {
                link("older",icon:"arrow.left") { session.update { $0.chapter = n-1 } }.disabled(n==0)
                Spacer()
                Text(verbatim:"\(n+1)/11").font(.footnote).monospacedDigit()
                Spacer()
                link(n==10 ? "return":"newer",icon:n==10 ? "checkmark":"arrow.right") { session.update { $0.chapter = n==10 ? nil:n+1 } }
            }.labelStyle(.iconOnly).buttonStyle(.bordered).controlSize(.large)
        } else {
            if state.page == .train {
                VStack(spacing:Spacing.xs) {
                    label("made").font(.subheadline.weight(.medium))
                    HStack {
                        adjust(-1)
                        Spacer()
                        Text(verbatim:"\(state.scores[state.index]) / \(state.total)")
                            .font(.system(.title,design:.rounded,weight:.bold)).monospacedDigit()
                            .accessibilityIdentifier("score")
                        Spacer()
                        adjust(1)
                    }
                }
            }
            let key = state.page == .home ? "start" : state.page == .review ? "save" : state.page == .done ? "startOver" : state.editing || state.index==11 ? "review" : state.index==4 ? "toMain" : "next"
            Button {
                session.update { value in
                    switch value.page {
                    case .home,.done: value.start()
                    case .train: value.advance()
                    case .review: value.finish()
                    }
                }
                tips = false
            } label: { label(key).font(.headline).foregroundStyle(Color(uiColor:.systemBackground)).frame(maxWidth:.infinity,minHeight:36).multilineTextAlignment(.center) }
                .buttonStyle(.borderedProminent).accessibilityIdentifier("action")
        }
    }
    @ViewBuilder private var summary: some View {
        heading(t(state.page == .review ? "phase2":"done"))
        if state.page == .review { label("edit").foregroundStyle(muted) }
        ForEach(0..<2,id:\.self) { n in
            let range = n==0 ? 0..<5 : 5..<12
            VStack(alignment:.leading,spacing:Spacing.md) {
                label(n==0 ? "warm":"lesson").font(.headline)
                Text(verbatim:"\(state.scores[range].reduce(0,+)) / \(Lesson.targets[range].reduce(0,+))")
                    .font(.title.bold()).monospacedDigit().foregroundStyle(brand).accessibilityIdentifier("total\(n)")
                if state.page == .review {
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:84))]) {
                        ForEach(Array(range),id:\.self) { i in
                            Button { session.update { $0.index=i; $0.editing=true; $0.page = .train } }
                            label: { Text(verbatim:"\(state.scores[i]) / \(Lesson.targets[i])").monospacedDigit().frame(minHeight:44) }
                            .accessibilityIdentifier("edit\(i)")
                            .accessibilityHint(String(format:t("set"),i-range.lowerBound+1,range.count))
                        }
                    }
                }
            }.card()
        }
        label("note").foregroundStyle(muted)
        if state.page == .done { link("history",icon:"clock.arrow.circlepath") { history = true } }
    }
    @ViewBuilder private var log: some View {
        heading(t("history"))
        label(state.history.isEmpty ? "empty":"snapshot").foregroundStyle(muted)
        ForEach(state.history) { item in
            VStack(alignment:.leading,spacing:Spacing.sm) {
                Text(item.date,style:.date).font(.subheadline).foregroundStyle(muted)
                Text(verbatim:item.title).font(.title2.bold()).accessibilityIdentifier("savedTitle")
                Text(verbatim:item.goal)
                ForEach(0...1,id:\.self) { n in
                    let range = n == 0 ? 0..<5 : 5..<12
                    Text(verbatim:t("phase\(n)")+" · \(item.scores[range].reduce(0,+)) / \(item.targets[range].reduce(0,+))").monospacedDigit()
                }
                Label(duration(item.seconds),systemImage:"timer")
            }.card()
        }
    }
    @ViewBuilder private func guide(_ n:Int) -> some View {
        let part=Reading.part(n,state.language.resolved)
        label("guide").font(.headline).foregroundStyle(brand)
        Text(verbatim:part.title).font(.title.bold()).accessibilityAddTraits(.isHeader).accessibilityIdentifier("chapter")
        if let asset=part.image {
            let ratio:CGFloat = 1440.0/2560.0
            Color.clear.aspectRatio(ratio,contentMode:.fit)
                .overlay(alignment:.top) {
                    GeometryReader { bounds in
                        // The seven shot figures include a 160 px Chinese footer.
                        // Fit the width only so the 2560 px viewport excludes it.
                        let sourceHeight: CGFloat = part.params == nil ? 2560 : 2720
                        figure(asset,"heic").resizable()
                            .frame(width: bounds.size.width, height: bounds.size.width * sourceHeight / 1440)
                    }
                }.clipped().frame(maxWidth:300).frame(maxWidth:.infinity)
                .accessibilityElement(children:.ignore).accessibilityLabel(part.title)
            Text(verbatim:part.caption ?? "").font(.subheadline).foregroundStyle(muted)
        }
        if let shot=part.params {
            let spin=String(format:t("low"),Int((abs(shot.spinY)/0.5*100).rounded()))
            ViewThatFits(in:.horizontal) {
                HStack(spacing:Spacing.lg) { readout(spin,shot.velocity) }.fixedSize(horizontal:true,vertical:false)
                VStack(alignment:.leading,spacing:Spacing.sm) { readout(spin,shot.velocity) }
            }.card()
        }
        Text(verbatim:part.content).lineSpacing(Spacing.xs).fixedSize(horizontal:false,vertical:true)
    }
    @ViewBuilder private func readout(_ spin:String,_ speed:Double) -> some View {
        Text(verbatim:t("tip")+" · "+spin).accessibilityIdentifier("spin")
        Text(verbatim:t("speed")+" · "+String(format:"%.1f m/s",speed)).monospacedDigit()
    }
}
private extension View {
    func card() -> some View {
        frame(maxWidth:.infinity,alignment:.leading).padding(Spacing.lg)
            .background(Color("btBGSecondary"),in:RoundedRectangle(cornerRadius:BTRadius.lg))
    }
}
#Preview("Light") { Course(session:Session()).preferredColorScheme(.light) }
#Preview("Dark") { Course(session:Session()).preferredColorScheme(.dark) }
