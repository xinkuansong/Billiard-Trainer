import SwiftUI
import SwiftData

/// Empty automatic numbering is presentation-only noise; never rewrite the stored note.
enum TrainingJournalText {
    static func readable(_ text: String) -> String {
        text.components(separatedBy: .newlines).filter {
            $0.trimmingCharacters(in: .whitespaces).range(of: #"^\d+[.．、)]\s*$"#, options: .regularExpression) == nil
        }.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
    static func hasNotes(_ session: TrainingSession) -> Bool {
        !readable(session.note).isEmpty || session.drillEntries.contains { !readable($0.note).isEmpty }
    }
    static func title(_ session: TrainingSession, fallback: String = "训练心得", language: CueLanguage = .simplified) -> String {
        let title = CueRecordText.sourceTitle(session, language: language)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !title.isEmpty { return title }
        let names = entries(session).map { $0.recordedName(in: language) }.joined(separator: language == .english ? ", " : "、")
        return names.isEmpty ? fallback : names
    }
    static func entries(_ session: TrainingSession) -> [DrillEntry] {
        session.drillEntries.enumerated().sorted {
            $0.element.orderIndex == $1.element.orderIndex ? $0.offset < $1.offset : $0.element.orderIndex < $1.element.orderIndex
        }.map(\.element)
    }
    static func days(_ sessions: [TrainingSession], calendar: Calendar = .current) -> [(date: Date, sessions: [TrainingSession])] {
        Dictionary(grouping: sessions, by: { calendar.startOfDay(for: $0.reportingDate) })
            .map { (date: $0.key, sessions: $0.value.sorted { $0.reportingDate > $1.reportingDate }) }
            .sorted { $0.date > $1.date }
    }

    static func visibleSessions(_ sessions: [TrainingSession], search: String, isPremium: Bool,
                                language: CueLanguage = .simplified, evaluation: TrainingContentEvaluation = .init()) -> [TrainingSession] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return evaluation.measure("journalVisible", inputs: sessions.count) {
            sessions.filter { session in
                HistoryAccessController.isAccessible(session, isPremium: isPremium)
                && hasNotes(session)
                && (query.isEmpty || (language != .simplified && title(session, language: language).localizedCaseInsensitiveContains(query))
                    || ([session.note, title(session)] + session.drillEntries.flatMap { [$0.note, $0.drillNameZh, $0.recordedName(in: language)] })
                    .contains { $0.localizedCaseInsensitiveContains(query) })
            }
        }
    }

    static func dayRecords(_ sessions: [TrainingSession], day: Date, isPremium: Bool, retainedIDs: Set<UUID>,
                           calendar: Calendar = .current, evaluation: TrainingContentEvaluation = .init()) -> [TrainingSession] {
        evaluation.measure("journalRecords", inputs: sessions.count) {
            sessions.filter {
                calendar.isDate($0.reportingDate, inSameDayAs: day)
                && HistoryAccessController.isAccessible($0, isPremium: isPremium)
                && (hasNotes($0) || retainedIDs.contains($0.id))
            }.sorted { $0.reportingDate > $1.reportingDate }
        }
    }

    static func editingDrafts(_ records: [TrainingSession]) -> [UUID: TrainingJournalDraft] {
        Dictionary(uniqueKeysWithValues: records.map { session in
            (session.id, TrainingJournalDraft(sessionID: session.id, note: session.note,
                entryNotes: Dictionary(uniqueKeysWithValues: session.drillEntries.map { ($0.id, $0.note) })))
        })
    }
}

private extension CueLanguage {
    var journalDate: Date.FormatStyle {
        let region = Locale.current.region.map { "-" + $0.identifier } ?? ""
        let locale = Locale(identifier: rawValue + region)
        return Date.FormatStyle(locale: locale, calendar: .current, timeZone: .current)
    }

    func journalCount(_ key: Key, _ count: Int) -> String {
        text(key).replacingOccurrences(of: "{count}", with: String(count))
    }
}

struct TrainingNotesView: View {
    @Environment(\.cueLanguage) private var language
    let ownerKey: String
    @Query private var sessions: [TrainingSession]
    @EnvironmentObject private var subscription: SubscriptionManager
    @State private var search = ""
    @State private var showSubscription = false
    @State private var selectedDay: Date?
    @Environment(\.modelContext) private var context
    #if DEBUG
    @Environment(\.trainingDerivedWorkProbe) private var workProbe
    #endif

    init(ownerKey: String) {
        self.ownerKey = ownerKey
        _sessions = Query(filter: #Predicate<TrainingSession> { $0.ownerKey == ownerKey && $0.kind == "drill" }, sort: \TrainingSession.date, order: .reverse)
    }
    private var historyAccessSummary: some View {
        HStack {
            Text(subscription.isPremium ? language.text(.summaryJournalAll)
                 : language.journalCount(.summaryJournalRecent, HistoryAccessController.freeDaysLimit))
                .font(.btFootnote).foregroundStyle(.btTextSecondary)
            Spacer()
            BTProBadge(isUnlocked: subscription.isPremium)
                .accessibilityLabel(language.text(.summaryPro))
                .accessibilityValue(language.text(subscription.isPremium ? .summaryUnlocked : .summaryLockedBadge))
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    var body: some View {
        #if DEBUG
        let evaluation = TrainingContentEvaluation(probe: workProbe, scope: "journal.list")
        #else
        let evaluation = TrainingContentEvaluation()
        #endif
        let visible = TrainingJournalText.visibleSessions(sessions, search: search, isPremium: subscription.isPremium, language: language, evaluation: evaluation)
        let days = TrainingJournalText.days(visible)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Spacing.xl) {
                if subscription.isPremium {
                    historyAccessSummary
                } else {
                    Button { showSubscription = true } label: { historyAccessSummary }
                        .buttonStyle(.plain)
                }
                if visible.isEmpty {
                    BTEmptyState(icon: "book.closed", title: language.text(search.isEmpty ? .summaryJournalEmpty : .summaryJournalNoMatch),
                                 subtitle: language.text(.summaryJournalHelp))
                }
                ForEach(days, id: \.date) { day in
                    Button { selectedDay = day.date } label: {
                        VStack(alignment: .leading, spacing: Spacing.xl) {
                            JournalDateHeader(date: day.date, count: day.sessions.count)
                            ForEach(Array(day.sessions.prefix(2).enumerated()), id: \.element.id) { index, session in
                                if index > 0 { Divider().overlay(Color.btSeparator) }
                                VStack(alignment: .leading, spacing: Spacing.sm) {
                                    JournalSessionHeading(session: session)
                                    Text(summary(session)).font(.btBody).lineSpacing(Spacing.xs).lineLimit(2)
                                }
                            }
                            HStack {
                                Text(day.date.formatted(language.journalDate.year().month())).font(.btCaption).foregroundStyle(.btTextSecondary)
                                Spacer()
                                Text(day.sessions.count > 2
                                     ? language.journalCount(.summaryJournalReadAll, day.sessions.count)
                                     : language.text(.summaryJournalRead))
                                Image(systemName: "chevron.right").font(.btCaption)
                            }.font(.btSubheadlineMedium).foregroundStyle(.btPrimary)
                        }.journalPaper().contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityIdentifier("trainingNotes.day")
                }
            }.padding(Spacing.lg).padding(.bottom, Spacing.sm)
        }.background(Color.btBG)
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(language.text(.summaryJournalSearch)))
        .navigationTitle(language.text(.trainingNotes)).navigationBarTitleDisplayMode(.inline).tint(.btPrimary)
        .toolbar(.hidden, for: .tabBar)
        .sheet(isPresented: $showSubscription) { SubscriptionView() }
        .task {
            #if DEBUG && targetEnvironment(simulator)
            if ProcessInfo.processInfo.arguments.contains("-journal.fixture"),
               ProcessInfo.processInfo.arguments.contains("-v50.inMemoryStore") {
                do { try TrainingJournalFixture.seed(context: context, ownerKey: ownerKey) }
                catch { assertionFailure("Journal fixture: \(error)") }
            }
            #endif
        }
        .navigationDestination(item: $selectedDay) { day in
            TrainingNoteCollectionDetail(ownerKey: ownerKey, day: day)
        }
    }
    #if DEBUG
    /// Hosts the same production detail body without changing app navigation.
    static func detailForDiagnostics(ownerKey: String, day: Date) -> some View {
        TrainingNoteCollectionDetail(ownerKey: ownerKey, day: day)
    }
    #endif
    private func summary(_ session: TrainingSession) -> String {
        let note = TrainingJournalText.readable(session.note)
        let entries = TrainingJournalText.entries(session).filter { !TrainingJournalText.readable($0.note).isEmpty }
        let separator = language == .english ? ": " : "："
        let snippets = entries.map { "\($0.recordedName(in: language))\(separator)\(TrainingJournalText.readable($0.note))" }
        return note.isEmpty ? snippets.joined(separator: "\n") : note
    }
}

private struct TrainingNoteCollectionDetail: View {
    @Environment(\.cueLanguage) private var language
    let ownerKey: String
    let day: Date
    @Query private var sessions: [TrainingSession]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var subscription: SubscriptionManager
    @State private var saving = false
    @State private var editing = false
    @State private var drafts: [UUID: TrainingJournalDraft] = [:]
    @State private var retainedIDs: Set<UUID> = []
    @State private var selectedRecord: TrainingTodaySnapshot.Selection?
    @State private var focusedField: String?
    @State private var error: CueLanguage.Key?
    #if DEBUG
    @Environment(\.trainingDerivedWorkProbe) private var workProbe
    #endif

    init(ownerKey: String, day: Date) {
        self.ownerKey = ownerKey
        self.day = day
        _sessions = Query(filter: #Predicate<TrainingSession> { $0.ownerKey == ownerKey && $0.kind == "drill" }, sort: \TrainingSession.date, order: .reverse)
    }
    private func currentRecords(evaluation: TrainingContentEvaluation = .init()) -> [TrainingSession] {
        TrainingJournalText.dayRecords(sessions, day: day, isPremium: subscription.isPremium,
                                      retainedIDs: retainedIDs, evaluation: evaluation)
    }
    var body: some View {
        #if DEBUG
        let evaluation = TrainingContentEvaluation(probe: workProbe, scope: "journal.detail")
        #else
        let evaluation = TrainingContentEvaluation()
        #endif
        let records = currentRecords(evaluation: evaluation)
        let firstID = records.first?.id
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.xxl) {
                    JournalDateHeader(date: day, count: records.count)
                    ForEach(records) { session in
                        if session.id != firstID { Divider() }
                        VStack(alignment: .leading, spacing: Spacing.xl) {
                            JournalSessionHeading(session: session)
                            VStack(alignment: .leading, spacing: Spacing.md) {
                                sectionTitle(language.text(.summarySessionNotes))
                                if editing {
                                    noteEditor(session: session, entry: nil)
                                } else {
                                    let text = TrainingJournalText.readable(session.note)
                                    Text(text.isEmpty ? language.text(.summaryNoSessionNotes) : text).foregroundStyle(text.isEmpty ? Color.btTextSecondary : Color.btText)
                                }
                            }
                            let entries = TrainingJournalText.entries(session).filter { editing || !TrainingJournalText.readable($0.note).isEmpty }
                            if !entries.isEmpty {
                                VStack(alignment: .leading, spacing: Spacing.lg) {
                                    sectionTitle(language.text(.summaryDrillNotes))
                                    ForEach(entries) { entry in
                                        VStack(alignment: .leading, spacing: Spacing.sm) {
                                            Text(entry.recordedName(in: language)).font(.btHeadline)
                                            if editing { noteEditor(session: session, entry: entry) }
                                            else { Text(TrainingJournalText.readable(entry.note)) }
                                        }
                                    }
                                }
                            }
                            if !editing {
                                Button {
                                    selectedRecord = .init(id: session.id)
                                } label: {
                                    HStack {
                                        Text(language.text(.summaryShowRecord))
                                        Image(systemName: "chevron.right").font(.btCaption)
                                    }.font(.btSubheadlineMedium).foregroundStyle(.btPrimary).frame(minHeight: 44)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain).accessibilityIdentifier("trainingNotes.record")
                            }
                        }
                    }
                    if records.isEmpty { Text(language.text(.summaryNoDayNotes)).foregroundStyle(.btTextSecondary) }
                    Text(day.formatted(language.journalDate.year().month().day())).font(.btCaption).foregroundStyle(.btTextSecondary)
                        .accessibilityIdentifier("trainingNotes.reportingDate")
                }.font(.btBody).lineSpacing(Spacing.xs).journalPaper().padding(Spacing.lg)
            }.background(Color.btBG).scrollDismissesKeyboard(.interactively)
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
                if let focusedField { withAnimation { proxy.scrollTo(focusedField, anchor: .center) } }
            }
        }
        .disabled(saving)
        // Give the record and its editor their own stack, as on Training Home.
        // A sheet keeps the day mounted, so recheck it after edits or deletion.
        .sheet(item: $selectedRecord, onDismiss: {
            if currentRecords().isEmpty { dismiss() }
        }) { record in
            NavigationStack {
                TrainingDetailView(sessionId: record.id, ownerKey: ownerKey)
            }
        }
        .navigationTitle(language.text(editing ? .summaryEditNotes : .summaryNotesDetail)).navigationBarTitleDisplayMode(.inline).tint(.btPrimary)
        .toolbar(.hidden, for: .tabBar).navigationBarBackButtonHidden(editing)
        .toolbar {
            if editing {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language.text(.summaryCancel)) { focusedField = nil; editing = false; drafts = [:] }.disabled(saving)
                }
            }
            if editing {
                ToolbarItem(placement: .confirmationAction) {
                    Button(language.text(.summarySave), action: save).disabled(saving).accessibilityIdentifier("trainingNotes.save")
                }
            } else if !records.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: beginEditing) {
                        (Text(Image(systemName: "pencil")) + Text(" " + language.text(.summaryEdit))).font(.btSubheadlineMedium)
                    }.accessibilityIdentifier("trainingNotes.edit")
                }
            }
        }
        .alert(language.text(.summaryNotSaved), isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button(language.text(.summaryDismiss), role: .cancel) {}
        } message: { if let error { Text(language.text(error)) } }
        .onAppear { if currentRecords().isEmpty { dismiss() } }
    }
    private func sectionTitle(_ title: String) -> some View {
        Text(title).font(.btSubheadlineSemibold).foregroundStyle(.btPrimary)
    }
    private func noteEditor(session: TrainingSession, entry: DrillEntry?) -> some View {
        let key = entry?.id.uuidString ?? session.id.uuidString
        let identifier = entry.map { "trainingNotes.entry.\($0.orderIndex)" } ?? "trainingNotes.editor"
        return BTNumberedNoteEditor(text: Binding(get: {
            if let entry { return drafts[session.id]?.entryNotes[entry.id] ?? "" }
            return drafts[session.id]?.note ?? ""
        }, set: { value in
            if let entry { drafts[session.id]?.entryNotes[entry.id] = value }
            else { drafts[session.id]?.note = value }
        }), isFocused: Binding(get: { focusedField == key }, set: { value in
            if value { focusedField = key } else if focusedField == key { focusedField = nil }
        }), expandsWithContent: true, identifier: identifier, dismissIdentifier: "trainingNotes.dismissKeyboard")
        .frame(minHeight: 88, alignment: .topLeading).padding(Spacing.md)
        .overlay(RoundedRectangle(cornerRadius: BTRadius.sm).stroke(Color.btSeparator, lineWidth: 0.5))
        .accessibilityLabel(entry?.recordedName(in: language) ?? language.text(.summarySessionNotes))
        .id(key)
    }
    private func beginEditing() {
        #if DEBUG
        let evaluation = TrainingContentEvaluation(probe: workProbe, scope: "journal.beginEditing")
        #else
        let evaluation = TrainingContentEvaluation()
        #endif
        let records = currentRecords(evaluation: evaluation)
        retainedIDs = Set(records.map(\.id))
        drafts = TrainingJournalText.editingDrafts(records)
        editing = true
    }
    private func save() {
        guard !saving else { return }
        focusedField = nil; saving = true
        let snapshot = Array(drafts.values)
        Task { @MainActor in
            defer { saving = false }
            do {
                try await TrainingUtilityStore.saveJournal(context: context, ownerKey: ownerKey,
                    drafts: snapshot, isPremium: subscription.isPremium)
                editing = false; drafts = [:]
            } catch is CancellationError { }
            catch {
                switch error as? TrainingUtilityStore.Failure {
                case .ownerChanged: self.error = .summaryChangedAccount
                case .historyLocked: self.error = .summaryLocked
                case .recordUnavailable: self.error = .summaryUnavailable
                case .invalid, nil: self.error = .summarySaveRetry
                }
            }
        }
    }
}

private struct JournalDateHeader: View {
    @Environment(\.cueLanguage) private var language
    let date: Date
    let count: Int
    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(alignment: .center, spacing: Spacing.md) {
                Text(String(format: "%02d", Calendar.current.component(.day, from: date))).font(.btJournalDay).foregroundStyle(.btPrimary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(date.formatted(language.journalDate.weekday(.wide))).font(.btBody)
                    Text(date.formatted(language.journalDate.year().month())).font(.btFootnote).foregroundStyle(.btTextSecondary)
                }.accessibilityElement(children: .ignore)
                    .accessibilityLabel(date.formatted(language.journalDate.year().month(.wide).day().weekday(.wide)))
                Spacer(minLength: Spacing.sm)
                Text(language.journalCount(count == 1 ? .summarySessionOne : .summarySessionMany, count)).font(.btFootnote).foregroundStyle(.btTextSecondary)
            }
            Rectangle().fill(Color.btPrimary).frame(width: Spacing.xxl, height: 1)
        }
    }
}

private struct JournalSessionHeading: View {
    @Environment(\.cueLanguage) private var language
    let session: TrainingSession
    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(spacing: Spacing.xs) {
                if session.isManualTraining { Text(language.text(.summaryManual)) }
                else { Text(session.date, format: .dateTime.hour().minute()); Text("·") }
                Text(language.journalCount(.summaryMinutes, session.totalDurationMinutes))
            }.font(.btFootnote).foregroundStyle(.btTextSecondary)
            Text(TrainingJournalText.title(session, fallback: language.text(.trainingNotes), language: language)).font(.btHeadline).foregroundStyle(.btText)
        }
    }
}

private extension View {
    func journalPaper() -> some View {
        self.foregroundStyle(Color.btText).padding(Spacing.xl).frame(maxWidth: .infinity, alignment: .leading)
            .background(JournalPaperBackground())
    }
}

private struct JournalPaperBackground: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: BTRadius.md).fill(Color.btJournalPaper)
                .overlay(RoundedRectangle(cornerRadius: BTRadius.md).stroke(Color.btSeparator.opacity(0.35), lineWidth: 0.5))
                .offset(x: 2, y: 4)
            RoundedRectangle(cornerRadius: BTRadius.md).fill(Color.btJournalPaper)
            Canvas { context, size in drawGrain(context: context, size: size) }
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
    private func drawGrain(context: GraphicsContext, size: CGSize) {
        var grain = Path()
        let rows = Int(size.height / 9), columns = Int(size.width / 9)
        for row in 0..<max(0, rows) {
            for column in 0..<max(0, columns) {
                let offsetX = (row * 7 + column * 3) % 7
                let offsetY = (column * 5 + row * 3) % 7
                let x = CGFloat(column * 9 + offsetX), y = CGFloat(row * 9 + offsetY)
                grain.addRect(CGRect(x: x, y: y, width: 0.6, height: 0.6))
            }
        }
        context.fill(grain, with: .color(Color.btText.opacity(0.035)))
    }
}

#Preview("Light") {
    NavigationStack { TrainingNotesView(ownerKey: DeviceGuestIdentity.ownerKey()) }
        .modelContainer(ModelContainerFactory.makeInMemoryContainer()).environmentObject(SubscriptionManager.shared)
}
#Preview("Dark") {
    NavigationStack { TrainingNotesView(ownerKey: DeviceGuestIdentity.ownerKey()) }
        .modelContainer(ModelContainerFactory.makeInMemoryContainer()).environmentObject(SubscriptionManager.shared).preferredColorScheme(.dark)
}

#if DEBUG && targetEnvironment(simulator)
private enum TrainingJournalFixture {
    static func seed(context: ModelContext, ownerKey: String) throws {
        guard try context.fetchCount(FetchDescriptor<TrainingSession>()) == 0 else { return }
        let calendar = Calendar.current
        for (offset, hour, title, note) in [(0, 19, "五分点、小角度带塞", "今天开始放慢出杆节奏。击球后多停一会儿，母球的路线看得更清楚了。"),
                                          (-3, 16, "底袋直线出杆、直线推白球", "重心保持稳定，出杆比上次更顺了。"),
                                          (-3, 10, "五分点、四球走位", "先想好路线，再俯身出杆。"),
                                          (-4, 10, "空编号训练", "1. ")] {
            let record = TrainingSession(ownerKey: ownerKey)
            let day = calendar.date(byAdding: .day, value: offset, to: Date())!
            record.date = calendar.date(bySettingHour: hour, minute: 30, second: 0, of: day)!
            record.sourceTitleSnapshot = title; record.totalDurationMinutes = 45; record.note = note
            if offset == 0 {
                record.drillEntries = [DrillEntry(drillId: "fixture-five", drillNameZh: "五分点", orderIndex: 0, note: "瞄准后保持头部稳定，送杆要完整。"),
                                       DrillEntry(drillId: "fixture-spin", drillNameZh: "小角度带塞", orderIndex: 1, note: "先控制力度，再调整旋转。")]
            }
            context.insert(record)
        }
        try context.saveTrainingChanges()
    }
}
#endif
