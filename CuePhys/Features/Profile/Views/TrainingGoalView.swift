import SwiftUI
import SwiftData

/// Weekly goals count drill + cognitive; the profile overview includes all
/// recorded activity, using the history page's practice/draft boundary.
enum TrainingGoalMetrics {

    struct MonthlyOverview: Equatable {
        let trainingDays: Int
        let durationMinutes: Int
        let longestStreak: Int

        var formattedDuration: String {
            let hours = durationMinutes / 60
            let minutes = durationMinutes % 60
            if hours > 0 { return "\(hours)h\(minutes)m" }
            return "\(minutes)m"
        }
    }

    /// 计入目标的会话子集。
    static func goalCounting(_ sessions: [TrainingSession]) -> [TrainingSession] {
        sessions.filter { TrainingSessionKind.countsTowardGoal($0.kind) }
    }

    /// `since` 之后（含）有计入目标的会话的自然日天数。
    static func daysTrained(_ sessions: [TrainingSession],
                            since: Date,
                            calendar: Calendar) -> Int {
        let days = goalCounting(sessions)
            .filter { $0.reportingDate >= since }
            .map { calendar.startOfDay(for: $0.reportingDate) }
        return Set(days).count
    }

    struct Progress: Equatable {
        let daysTrainedThisWeek: Int
        let weeklyProgress: CGFloat
        let monthlyRateText: String
    }

    /// One content evaluation shares one clock and each distinct since query.
    /// The original lower-bound-only reportingDate contract remains unchanged.
    static func progress(_ sessions: [TrainingSession], at now: Date, calendar: Calendar, weeklyGoalDays: Int,
                         evaluation: TrainingContentEvaluation = .init()) -> Progress {
        let weekDays: Int
        if let weekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start {
            weekDays = evaluation.measure("goalWeekDays", inputs: sessions.count) {
                daysTrained(sessions, since: weekStart, calendar: calendar)
            }
        } else { weekDays = 0 }
        let weeklyProgress = weeklyGoalDays > 0 ? min(CGFloat(weekDays) / CGFloat(weeklyGoalDays), 1.0) : 0
        var monthlyRateText = "—"
        if let monthStart = calendar.dateInterval(of: .month, for: now)?.start {
            let weeksElapsed = max(1, calendar.dateComponents([.weekOfMonth], from: monthStart, to: now).weekOfMonth ?? 1)
            let totalGoalDays = weeksElapsed * weeklyGoalDays
            if totalGoalDays > 0 {
                let trainedDays = evaluation.measure("goalMonthDays", inputs: sessions.count) {
                    daysTrained(sessions, since: monthStart, calendar: calendar)
                }
                let rate = Int(min(Double(trainedDays) / Double(totalGoalDays) * 100, 100))
                monthlyRateText = "\(rate)%"
            }
        }
        return Progress(daysTrainedThisWeek: weekDays, weeklyProgress: weeklyProgress, monthlyRateText: monthlyRateText)
    }

    /// Current calendar month's activity across training, simulation and tools.
    /// Weekly goals and accuracy statistics keep their independent definitions.
    @MainActor
    static func monthlyOverview(_ sessions: [TrainingSession],
                                at date: Date,
                                calendar: Calendar) -> MonthlyOverview {
        guard let month = calendar.dateInterval(of: .month, for: date) else {
            return MonthlyOverview(trainingDays: 0, durationMinutes: 0, longestStreak: 0)
        }

        let counted = sessions.filter {
            $0.reportingDate >= month.start && $0.reportingDate < month.end
                && HistoryViewModel.hasRecordedActivity($0)
        }
        let trainedDays = Set(counted.map { calendar.startOfDay(for: $0.reportingDate) })
        let durationMinutes = counted.reduce(0) { $0 + $1.totalDurationMinutes }

        var longestStreak = 0
        var currentStreak = 0
        var previousDay: Date?

        for day in trainedDays.sorted() {
            if let previousDay,
               let expectedDay = calendar.date(byAdding: .day, value: 1, to: previousDay),
               calendar.isDate(day, inSameDayAs: expectedDay) {
                currentStreak += 1
            } else {
                currentStreak = 1
            }
            longestStreak = max(longestStreak, currentStreak)
            previousDay = day
        }

        return MonthlyOverview(
            trainingDays: trainedDays.count,
            durationMinutes: durationMinutes,
            longestStreak: longestStreak
        )
    }
}

struct TrainingGoalView: View {
    let ownerKey: String
    @ObservedObject private var prefs = UserPreferences.shared
    @ObservedObject var profile: OwnerProfileStore
    @Query private var sessions: [TrainingSession]
    @Environment(\.calendar) private var calendar
    @EnvironmentObject private var authState: AuthState
    @State private var reminderError: String?
    @State private var isUpdatingReminder = false
    @State private var reminderAuthorization: TrainingReminderAuthorization = .notDetermined
    #if DEBUG
    @Environment(\.trainingDerivedWorkProbe) private var workProbe
    #endif

    init(ownerKey: String = DeviceGuestIdentity.ownerKey(), profile: OwnerProfileStore? = nil) {
        self.ownerKey = ownerKey
        _profile = ObservedObject(wrappedValue: profile ?? OwnerProfileStore(ownerKey: ownerKey))
        _sessions = Query(filter: #Predicate { $0.ownerKey == ownerKey })
    }

    var body: some View {
        ZStack {
            Color.btBG.ignoresSafeArea()

            ScrollView {
                VStack(spacing: Spacing.lg) {
                    progressSection
                    weeklyGoalSection
                    reminderSection
                }
                .padding(.horizontal, Spacing.lg)
                .padding(.top, Spacing.sm)
                .padding(.bottom, Spacing.xxxl)
            }
        }
        .navigationTitle("训练目标")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .alert("无法开启提醒", isPresented: Binding(
            get: { reminderError != nil },
            set: { if !$0 { reminderError = nil } }
        )) {
            Button("知道了", role: .cancel) { reminderError = nil }
        } message: {
            Text(reminderError ?? "请在系统设置中允许 \(AppMetadata.displayName) 发送通知。")
        }
    }

    // MARK: - Progress Ring

    private var progressSection: some View {
        #if DEBUG
        let evaluation = TrainingContentEvaluation(probe: workProbe, scope: "goal.progress")
        #else
        let evaluation = TrainingContentEvaluation()
        #endif
        let progress = TrainingGoalMetrics.progress(sessions, at: Date(), calendar: calendar,
                                                    weeklyGoalDays: profile.weeklyGoalDays, evaluation: evaluation)
        return VStack(spacing: Spacing.lg) {
            ZStack {
                Circle()
                    .stroke(Color.btPrimary.opacity(0.15), lineWidth: 10)
                    .frame(width: 120, height: 120)

                Circle()
                    .trim(from: 0, to: progress.weeklyProgress)
                    .stroke(Color.btPrimary, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .frame(width: 120, height: 120)
                    .rotationEffect(.degrees(-90))
                    .animation(BTMotion.springPanel, value: progress.weeklyProgress)

                VStack(spacing: 2) {
                    Text("\(progress.daysTrainedThisWeek)")
                        .font(.btStatNumber)
                        .foregroundStyle(.btPrimary)
                    Text("/ \(profile.weeklyGoalDays) 天")
                        .font(.btCaption)
                        .foregroundStyle(.btTextSecondary)
                }
            }

            HStack(spacing: Spacing.xxl) {
                VStack(spacing: 2) {
                    Text("\(progress.daysTrainedThisWeek) / \(profile.weeklyGoalDays)")
                        .font(.btHeadline)
                        .foregroundStyle(.btText)
                    Text("本周训练")
                        .font(.btCaption)
                        .foregroundStyle(.btTextSecondary)
                }

                Divider().frame(height: 32)

                VStack(spacing: 2) {
                    Text(progress.monthlyRateText)
                        .font(.btHeadline)
                        .foregroundStyle(.btSuccess)
                    Text("本月达成率")
                        .font(.btCaption)
                        .foregroundStyle(.btTextSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.xl)
        .padding(.horizontal, Spacing.lg)
        .background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
    }

    // MARK: - Weekly Goal

    private var weeklyGoalSection: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("每周训练天数")
                .font(.btSubheadlineMedium)
                .foregroundStyle(.btTextSecondary)
                .padding(.leading, Spacing.xs)

            VStack(spacing: 0) {
                ForEach(1...7, id: \.self) { days in
                    Button {
                        Task<Void, Never> {
                            await profile.setWeeklyGoalDays(days, authState: authState)
                        }
                    } label: {
                        HStack {
                            Text("\(days) 天")
                                .font(.btBody)
                                .foregroundStyle(.btText)

                            Spacer()

                            BTSelectionIndicator(isSelected: profile.weeklyGoalDays == days)
                                .font(.btSubheadlineMedium)
                        }
                        .padding(.horizontal, Spacing.lg)
                        .padding(.vertical, Spacing.md)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if days < 7 {
                        Divider().padding(.leading, Spacing.lg)
                    }
                }
            }
            .background(Color.btBGSecondary)
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        }
    }

    // MARK: - Reminder

    private var reminderSection: some View {
        NavigationLink {
            TrainingReminderView()
        } label: {
            HStack {
                Label("训练提醒", systemImage: "bell")
                Spacer()
                Text(prefs.reminderEnabled ? "已开启" : "未开启").foregroundStyle(.btTextSecondary)
                Image(systemName: "chevron.right").foregroundStyle(.btTextSecondary)
            }.font(.btBody).padding(Spacing.lg).background(Color.btBGSecondary)
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        }.buttonStyle(.plain)
    }

}

#Preview("Training Goal") {
    NavigationStack {
        TrainingGoalView()
    }
    .environmentObject(AuthState())
    .modelContainer(for: TrainingSession.self, inMemory: true)
}

#Preview("Training Goal Dark") {
    NavigationStack {
        TrainingGoalView()
    }
    .environmentObject(AuthState())
    .modelContainer(for: TrainingSession.self, inMemory: true)
    .preferredColorScheme(.dark)
}
