import Foundation

/// The language of display strings only. Never use it as the region, time zone or stored training unit.
enum CueLanguage: String, CaseIterable, Sendable {
    case simplified = "zh-Hans", traditional = "zh-Hant", english = "en"

    static let preferenceKey = "app.language.v1"
    static let system = "system"
    static var available: Set<Self> {
        #if DEBUG
        Set(allCases)
        #else
        [.simplified]
        #endif
    }

    var nativeName: String {
        switch self {
        case .simplified: "简体中文"
        case .traditional: "繁體中文"
        case .english: "English"
        }
    }

    static func resolve(_ preference: String, preferred: [String] = Locale.preferredLanguages,
                        enabled: Set<Self> = available, report: (String) -> Void = { NSLog("%@", $0) }) -> Self {
        if let choice = Self(rawValue: preference), enabled.contains(choice) { return choice }
        let fallback = resolveSystem(preferred, enabled: enabled)
        #if DEBUG
        if preference != system {
            // Never log unrecognized defaults verbatim or overwrite a temporarily disabled choice.
            let reason = Self(rawValue: preference).map { "disabled \($0.rawValue)" } ?? "unknown"
            report("\(preferenceKey): \(reason), using \(fallback.rawValue)")
        }
        #endif
        return fallback
    }

    private static func resolveSystem(_ preferred: [String], enabled: Set<Self>) -> Self {
        for identifier in preferred {
            let parts = identifier.lowercased().split(whereSeparator: { $0 == "-" || $0 == "_" })
            guard let code = parts.first else { continue }
            let candidate: Self
            switch code {
            case "en": candidate = .english
            case "zh":
                let tags = parts.dropFirst().prefix { $0.count > 1 }
                if tags.contains("hans") { candidate = .simplified }
                else if tags.contains("hant") { candidate = .traditional }
                else { candidate = tags.contains(where: { ["tw", "hk", "mo"].contains($0) }) ? .traditional : .simplified }
            default: continue
            }
            if enabled.contains(candidate) { return candidate }
        }
        return enabled.contains(.english) ? .english : enabled.contains(.simplified) ? .simplified :
            enabled.contains(.traditional) ? .traditional : .simplified
    }

    /// App-side snapshot for notification scheduling, including paths outside SwiftUI.
    static var current: Self {
        resolve(UserDefaults.standard.string(forKey: preferenceKey) ?? system)
    }

    func notificationText(weekly: Bool, appName: String = "") -> (title: String, body: String) {
        let title: Key = weekly ? .weeklyNoticeTitle : .restNoticeTitle
        let body: Key = weekly ? .weeklyNoticeBody : .restNoticeBody
        #if DEBUG
        if self != .simplified {
            let table = Self.translations[rawValue]
            if table?[title.rawValue] == nil || table?[body.rawValue] == nil {
                return Self.simplified.notificationText(weekly: weekly, appName: appName)
            }
        }
        #endif
        return (text(title), text(body).replacingOccurrences(of: "{app}", with: appName))
    }

    enum Key: String, CaseIterable {
        case homeSavedExpand, homeSavedCollapse, homeFreeSession
        case homePlanTraining, homeTemplate, homeTemplateTraining
        case homeNoTemplates, homeTemplatesSubtitle, homeNewTemplate
        case homeEditTemplate, homeTemplateScheduled, homeTemplateEmpty
        case homePracticedOnce, homePracticedMany
        case homeManageTemplate, homeAlreadyScheduled, homeDeleteTemplate
        case homeDeleteTemplateFailed, homeDeleteWarning, homeProgressError
        case homeOK, homePlanReadFailed, homeSkipFailed
        case homePreviousFailed, homeRecordReadFailed, homeRecordsUnavailable
        case homeReaddTraining, homeManualSaved, homeEarlierCarry
        case homeEarlierOne, homeEarlierOther, homeAllLevels
        case homeMixedLevels, homeOneStage, homeManyStages
        case homeOneLesson, homeManyLessons, homePlanIssue
        case homeActivated, homePlanOriginal, homeAttemptOne
        case homeAttemptMany, homeRackOne, homeRackMany
        case homeChooseTraining, homeChoosePrompt, homeChooseHint
        case homeChooseOrder, homeChooseDrill, homeChooseDrills
        case homeChooseStartOne, homeChooseStartMany, planDetailStart
        case planDetailSwitch, planDetailArrange, planDetailReview
        case planDetailLoad, planDetailInvalid, planDetailActivate
        case planDetailConfirm, planDetailReplace, planDetailConfirmName
        case planDetailUnlock, planDetailStageOne, planDetailStageMany
        case planDetailLessonOne, planDetailLessonMany, planDetailPerLesson
        case planDetailFinished, planDetailPace, planDetailWeekOne
        case planDetailWeekMany, planDetailOutline, planDetailOutlineTotal
        case planDetailStage, planDetailStageLabel, planDetailDay
        case planDetailMinutes, planDetailCombined, planDetailRecap
        case planDetailCurrent, planDetailPreviewed, planDetailNotStarted
        case planDetailMissingDrill, planDetailOriginal, planDetailViewDrill
        case planDetailOpenDrill, planDetailExpand, planDetailCollapse
        case planDetailCollapsed, planDetailLayout, planDetailLayouts
        case planDetailRepeat, planDetailSequence, planDetailSelected
        case planDetailUnselected, planDetailSelection, planDetailRepeats
        case planDetailAdvanceOne, planDetailAdvanceMany, planDetailAhead
        case planDetailStartFirst, planDetailAlreadyScheduled, planDetailAddFailed
        case planDetailProgressFailed, planDetailReadFailed, planDetailSwitchFailed
        case planDetailUnavailable, planDetailLogin, planDetailChecking
        case planDetailPro, planDetailEntrySeries, planDetailAimSeries
        case planDetailBasicSeries, planDetailNextSeries, planDetailPositionSeries
        case planDetailMidSeries, planDetailMidNextSeries, planDetailCombinedSeries
        case planDetailAdvancedSeries, planDetailExpertSeries, planDetailTrainingSeries
        case homePlanned, homeDone, homeLesson
        case homeRecommendation, homeAddLesson, homeChoosePlan
        case homeFreeInstead, homeCarry, homeCarryOne
        case homeCarryOther, homeAddToday, homeAdded
        case homeAddedLesson, homeCarryFailed, homeLessonUnavailable
        case homeLessonFailed, homeStartFailed, homeReorderFailed
        case homeRemoveActive, homeRemoveFailed
        case homeSlogan, homeActive, homePending, homeReminder
        case homeHelp, homeWeekly, homeWeek, homeStreak
        case homeLoading, homeDaysOne, homeDaysOther, homeWeekSummary
        case homeToday, homeMon, homeTue, homeWed
        case homeThu, homeFri, homeSat, homeSun
        case homeWeekday, homeTrained, homeUntrained, homeRunout
        case homeResumeRunout, homeRunoutDone, homeRunoutPending, homeRunoutHint
        case homeRunoutEight, homeRunoutNine, homeRunoutDrill, homeTodaySchedule
        case homeAllDone, homeCompletedOne, homeCompletedOther, homeEnded
        case homeSuggested, homeEstimate, homeRecorded, homeUnavailable
        case homeMissing, homeScheduled, homeMoveUp, homeMoveDown
        case homeManage, homeDrillHint, homeViewRecord, homePlans
        case homeFreeShort, homeFree
        case scheduleRunning, scheduleEnded, scheduleCompleted, scheduleAbandoned, schedulePending
        case scheduleExpanded, scheduleCollapsed, scheduleCollapseHint, scheduleExpandHint, finishCurrentTraining
        case restRemainingProgress, returnToTraining, extendRest
        case restNoticeTitle, restNoticeBody, weeklyNoticeTitle, weeklyNoticeBody
        case reminderBusy, reminderDayRequired, reminderRestoreFailed, reminderSaveFailed
        case loginHero, loginHeadline, loginBenefits
        case loginApple, loginWeChat, loginGuest
        case loginBusy, loginCancelAuthorization, loginTerms
        case loginPrivacy, loginLegalNotice, loginLegalPending
        case loginAgeQuestion, loginAgeEligible, loginAgeUnder
        case loginAgeSkip, loginAgeLocal, loginUnlinked
        case loginLinkApple, loginLinkWeChat, loginCreate
        case loginChooseMethod, accountSecurity, accountApple
        case accountWeChat, accountLink, accountLinked
        case accountAuthorizing, accountUnavailable, accountNoWeChat
        case accountAppleTip, accountDelete, accountDeleting
        case accountDeleteConfirm, accountDeleteWarning, accountDeleteFailed
        case accountDeleteRetry, accountRetry, accountCancel
        case loginTap, loginGuestMode
        case historySegment, historyStatistics, historyPreviousMonth
        case historyNextMonth, historyCalendarLoading, historyCalendarFailed
        case historyEmptyMonth, historyPreviousPage, historyNextPage
        case historyPage, historyEmpty, historyGetStarted
        case historyNoReadableRecords, historyNoSession, historyManual
        case historyManualTag, historyRecord, historyManyDrills
        case historyMinutes, historyDetail, historyBasicsShort
        case historyBasics, historyAccuracy, historyCueAction
        case historySeparation, historyPositioning, historyForceControl
        case historySpecial, historyCombined, historyOfficial
        case historyTemplates, historySource, historyOpenSource
        case historyMissingSource, historyEditManual, historyDeleteRecord
        case historyDeleteQuestion, historyDeleteManualWarning, historyDeleteWarning
        case historyDelete, historyCancel, historySave
        case historyDone, historyActionFailed, historyEditNotes
        case historyShareImage, historyNotesFailed, historyRecordMissing
        case historyScoreFailed, historyDeleteFailed, historyShotsMade
        case historySets, historySuccessRate, historyMinuteUnit
        case historyTimeRange, historyDate, historyTotalMade
        case historySetNumber, historyItemNote, historyItemNoteLabel
        case historyEditData, historyCannotSave, historySetColumn
        case historyMadeColumn, historyTotalColumn, historyDurationColumn
        case historyLayoutColumn, historyMadeLabel, historyTotalLabel
        case historyDurationLabel, historyLayoutLabel, historyUnselected
        case historyTargetInvalid, historyTotalOverflow, historyMadeInvalid, historyMadeTooHigh
        case historySecondsInvalid, historyOneInvalid, historyManyInvalid
        case historyChineseEight, historyNineBall, historySnooker
        case summarySaved, summarySaving, summarySaveTraining
        case summaryCreateImage, summarySaveAndViewHistory, summaryViewHistory, summaryDuration
        case summaryUnderOne, summaryUnderOneMinute, summaryMinute
        case summaryDrills, summarySets, summarySuccesses
        case summarySuccessRate, summaryDetails, summaryItemNote
        case summarySetNumber, summaryLevel0, summaryLevel1
        case summaryLevel2, summaryLevel3, summaryLevel4
        case summarySave, summaryCancel, summarySkip
        case summaryDone, summaryHideKeyboard, summaryReturn
        case summaryNotePrompt, summaryNoteTechnique, summaryNotePlaceholder
        case summaryCharacterOne, summaryCharacterMany, summaryCharacterHint
        case summaryJournalAll, summaryJournalRecent, summaryJournalEmpty
        case summaryJournalNoMatch, summaryJournalHelp, summaryJournalRead
        case summaryJournalReadAll, summaryJournalSearch, summarySessionNotes
        case summaryNoSessionNotes, summaryDrillNotes, summaryShowRecord
        case summaryNoDayNotes, summaryEditNotes, summaryNotesDetail
        case summaryEdit, summaryNotSaved, summaryDismiss
        case summarySaveRetry, summaryChangedAccount, summaryLocked
        case summaryUnavailable, summarySessionOne, summarySessionMany
        case summaryManual, summaryMinutes, summaryDrillUnit
        case summarySetUnit, summarySuccessUnit, summaryUnlocked
        case summaryLockedBadge, summaryPro
        case trainingOwnerRestart, trainingOwnerSave, trainingNotLoaded
        case trainingNotStarted, trainingScheduleChanged, trainingSaveRetry
        case tutorialTop, tutorialBottom, tutorialClose, tutorialCloseImage, tutorialMedia, tutorialZoom
        case tutorialFallback, tutorialMissing, tutorialUnavailable, tutorialRetry
        case training, drills, practice, history, profile
        case general, display, language, automatic, appearance, light, dark, frameRate, fps, frameHelp
        case preview, setsOne, setsOther, trainingDay
        case startTraining, continueTraining, trainShort, continueShort, planFallback
        case halfTableStraight, stopShots
        case warmup, focused, shotOne, shotOther, guide, guideHint, writeNotes
        case restSettings, editRest, restDuration, confirm, timeSets, showRate, selected, notSelected
        case layoutProgress, runProgress, shotProgress, drillProgress
        case drillCountOne, drillCountOther
        case end, exit, back, endTraining, askEndTraining, askExitTraining
        case endTrainingMessage, exitTrainingMessage
        case trainingNotes, trainingSummary, saveFailed, acknowledge
        case trainingTime, pauseTimer, resumeTimer, skipTimer, restoreTimer
        case timerSkipped, restore, pause, resume
        case minimize, more, add, notes, switchView
        case minimizeTraining, moreOptions, addDrill, editNotes
        case showDrill, showOverview
        case rest, restBetweenSets, restEnded, finishRest, minimizeRest
        case expandRest, skipRest, secondOne, secondOther
        case emptyTraining
        case drillRunning, drillFinished, totalMade, tableLayout
        case replayIdle, replayArranging, replayObserving, replayTransitioning
        case replayAiming, replayMoving, replayHolding, replayFinished
        case replay2D, replay3D, replayTable, replayControls
        case replayShow, replay, replayPauseAfter
    }

    #if DEBUG
    typealias Tables = [String: [String: String]]

    static let translations = loadTranslations(read: {
        guard let url = Bundle.main.url(forResource: "CueLanguagePilot", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try Data(contentsOf: url)
    }, report: { NSLog("%@", $0) })

    /// Validate once at load time. A malformed value must not discard its siblings or another locale.
    static func loadTranslations(read: () throws -> Data, report: (String) -> Void) -> Tables {
        let file = "CueLanguagePilot.json"
        let packet: CueTranslationObject
        do {
            packet = try CueTranslationObject(read())
        } catch {
            report("\(file): \(error)")
            return [:]
        }

        var result = Tables()
        for language in [Self.traditional, .english] {
            let path = "\(file)/\(language.rawValue)"
            guard !packet.duplicateTables.contains(language.rawValue) else {
                report("\(path): duplicate table")
                continue
            }
            guard let table = packet.root[language.rawValue] as? [String: Any] else {
                report("\(path): missing or invalid table")
                continue
            }
            // Reject a wholesale swap only on positive evidence from all three settings labels.
            // Missing or revised copy still goes through the per-key checks below.
            let other = language == .english
                ? ["language": "語言", "general": "一般設定", "automatic": "跟隨系統"]
                : ["language": "Language", "general": "General", "automatic": "System default"]
            if other.allSatisfy({ table[$0.key] as? String == $0.value }) {
                report("\(path): wrong locale")
                continue
            }
            var valid = [String: String]()
            for key in Key.allCases {
                let name = key.rawValue
                guard packet.duplicateFields[language.rawValue]?.contains(name) != true else {
                    report("\(path)/\(name): duplicate key")
                    continue
                }
                guard let value = table[name] as? String else {
                    report("\(path)/\(name): \(table[name] == nil ? "missing" : "invalid type")")
                    continue
                }
                guard CueTranslationObject.readable(value) else {
                    report("\(path)/\(name): blank or invalid control character")
                    continue
                }
                guard markers(value) == markers(Self.simplified.text(key)) else {
                    report("\(path)/\(name): invalid placeholders")
                    continue
                }
                valid[name] = value
            }
            result[language.rawValue] = valid
        }
        return result
    }

    func presentationLanguage(requiring keys: [Key], in tables: Tables = Self.translations) -> Self {
        guard self != .simplified, let table = tables[rawValue],
              keys.allSatisfy({ table[$0.rawValue] != nil }) else { return .simplified }
        return self
    }

    // Order can differ, but repeats, unmatched braces and stray format specifiers must also be counted.
    private static func markers(_ value: String) -> [String] {
        guard !value.contains("｛"), !value.contains("｝"), !value.contains("％") else { return ["invalid fullwidth marker"] }
        guard value.contains("{") || value.contains("}") || value.contains("%") else { return [] }
        return value.matches(of: #/\{[A-Za-z]+\}|[{}]|%[-+A-Za-z0-9@$.#*]*/#).map { String($0.output) }.sorted()
    }

    func text(_ key: Key, in tables: Tables) -> String {
        tables[rawValue]?[key.rawValue] ?? Self.simplified.text(key)
    }
    #endif

    func text(_ key: Key) -> String {
        #if DEBUG
        if self != .simplified { return text(key, in: Self.translations) }
        #endif
        switch key {
        case .homeSavedExpand: return "轻点展开训练内容"
        case .homeSavedCollapse: return "轻点折叠训练内容"
        case .homeFreeSession: return "自由训练 · 第{count}次"
        case .homePlanTraining: return "计划训练"
        case .homeTemplate: return "模版"
        case .homeTemplateTraining: return "训练模版"
        case .homeNoTemplates: return "还没有模版"
        case .homeTemplatesSubtitle: return "创建你自己的训练方案"
        case .homeNewTemplate: return "新建模版"
        case .homeEditTemplate: return "编辑模版，{title}"
        case .homeTemplateScheduled: return "已在今日安排"
        case .homeTemplateEmpty: return "暂无训练动作"
        case .homePracticedOnce: return "已练 {count} 次"
        case .homePracticedMany: return "已练 {count} 次"
        case .homeManageTemplate: return "管理模版，{title}"
        case .homeAlreadyScheduled: return "已在今日安排"
        case .homeDeleteTemplate: return "删除模版"
        case .homeDeleteTemplateFailed: return "删除失败，请稍后重试"
        case .homeDeleteWarning: return "确定要删除「{title}」吗？此操作不可撤销。"
        case .homeProgressError: return "无法调整计划进度"
        case .homeOK: return "好"
        case .homePlanReadFailed: return "计划读取失败，请稍后重试"
        case .homeSkipFailed: return "计划结构读取失败，无法跳过这一天"
        case .homePreviousFailed: return "计划结构读取失败，无法回退这一天"
        case .homeRecordReadFailed: return "训练记录读取失败，请稍后重试"
        case .homeRecordsUnavailable: return "训练记录暂时无法读取，请稍后重试"
        case .homeReaddTraining: return "训练内容暂时无法读取，请重新加入"
        case .homeManualSaved: return "已补记训练，可在记录页查看"
        case .homeEarlierCarry: return "之前有未完成训练"
        case .homeEarlierOne: return "之前有 {count} 项未完成"
        case .homeEarlierOther: return "之前有 {count} 项未完成"
        case .homeAllLevels: return "全部"
        case .homeMixedLevels: return "综合"
        case .homeOneStage: return "{count} 阶段"
        case .homeManyStages: return "{count} 阶段"
        case .homeOneLesson: return "{count} 课"
        case .homeManyLessons: return "{count} 课"
        case .homePlanIssue: return "第 {count} 期"
        case .homeActivated: return "已激活"
        case .homePlanOriginal: return "简中原文"
        case .homeAttemptOne: return "{count}次"
        case .homeAttemptMany: return "{count}次"
        case .homeRackOne: return "{count}局"
        case .homeRackMany: return "{count}局"
        case .homeChooseTraining: return "选择训练内容"
        case .homeChoosePrompt: return "请选择训练内容"
        case .homeChooseHint: return "勾选本次要练的内容，将按编号依次训练。"
        case .homeChooseOrder: return "调整{title}的顺序"
        case .homeChooseDrill: return "{count} 个动作"
        case .homeChooseDrills: return "{count} 个动作"
        case .homeChooseStartOne: return "开始训练（{count} 项）"
        case .homeChooseStartMany: return "开始训练（{count} 项）"
        case .planDetailStart: return "开始此计划"
        case .planDetailSwitch: return "切换到此计划"
        case .planDetailArrange: return "编排今天"
        case .planDetailReview: return "选择课程复练"
        case .planDetailLoad: return "无法加载计划"
        case .planDetailInvalid: return "计划数据可能已损坏"
        case .planDetailActivate: return "激活训练计划"
        case .planDetailConfirm: return "确定激活"
        case .planDetailReplace: return "当前已有激活的训练计划，激活新计划将替换旧计划。确定要继续吗？"
        case .planDetailConfirmName: return "确定要开始「{name}」吗？激活后会从第一课开始建议，不会清空今日已有安排。"
        case .planDetailUnlock: return "解锁此计划"
        case .planDetailStageOne: return "{count} 个阶段"
        case .planDetailStageMany: return "{count} 个阶段"
        case .planDetailLessonOne: return "{count} 节课"
        case .planDetailLessonMany: return "{count} 节课"
        case .planDetailPerLesson: return "每课约 {count} 分钟"
        case .planDetailFinished: return "主线已完成，可随时复练"
        case .planDetailPace: return "按每周 {count} 练"
        case .planDetailWeekOne: return "预计约 {count} 周完成"
        case .planDetailWeekMany: return "预计约 {count} 周完成"
        case .planDetailOutline: return "课程安排"
        case .planDetailOutlineTotal: return "共 {index} 阶段 · {count} 课"
        case .planDetailStage: return "第 {count} 阶段"
        case .planDetailStageLabel: return "阶段"
        case .planDetailDay: return "第 {count} 天"
        case .planDetailMinutes: return "约 {count} 分钟"
        case .planDetailCombined: return "综合/实战"
        case .planDetailRecap: return "复盘记录"
        case .planDetailCurrent: return "当前"
        case .planDetailPreviewed: return "提前练过"
        case .planDetailNotStarted: return "未开始"
        case .planDetailMissingDrill: return "动作暂不可用"
        case .planDetailOriginal: return "简中原文"
        case .planDetailViewDrill: return "查看{name}动作详情"
        case .planDetailOpenDrill: return "查看动作详情"
        case .planDetailExpand: return "展开{name}球形剂量"
        case .planDetailCollapse: return "收起{name}球形剂量"
        case .planDetailCollapsed: return "已收起"
        case .planDetailLayout: return "球形{count}"
        case .planDetailLayouts: return "{count} 球形"
        case .planDetailRepeat: return "逐位重复"
        case .planDetailSequence: return "整链走位"
        case .planDetailSelected: return "已选择"
        case .planDetailUnselected: return "未选择"
        case .planDetailSelection: return "将加入 {count} 项"
        case .planDetailRepeats: return "复练 {count} 课"
        case .planDetailAdvanceOne: return "完成后最多推进 {count} 课"
        case .planDetailAdvanceMany: return "完成后最多推进 {count} 课"
        case .planDetailAhead: return "{count} 课为提前练习，不会跳过中间课程"
        case .planDetailStartFirst: return "请先开始此计划"
        case .planDetailAlreadyScheduled: return "所选课程已在今日安排"
        case .planDetailAddFailed: return "加入失败，请稍后重试"
        case .planDetailProgressFailed: return "读取计划进度失败，请重试"
        case .planDetailReadFailed: return "读取已完成课程失败，请重试"
        case .planDetailSwitchFailed: return "切换失败，已保留原计划，请稍后重试"
        case .planDetailUnavailable: return "训练内容暂不可用，请重新选择"
        case .planDetailLogin: return "请先登录并确认 Pro 权益"
        case .planDetailChecking: return "正在确认 Pro 权益，请稍后重试"
        case .planDetailPro: return "所选内容需要 Pro，请先开通或恢复购买"
        case .planDetailEntrySeries: return "入门系列"
        case .planDetailAimSeries: return "准度入门"
        case .planDetailBasicSeries: return "初级系列"
        case .planDetailNextSeries: return "进阶系列"
        case .planDetailPositionSeries: return "走位进阶"
        case .planDetailMidSeries: return "中级系列"
        case .planDetailMidNextSeries: return "中级进阶"
        case .planDetailCombinedSeries: return "综合系列"
        case .planDetailAdvancedSeries: return "高级系列"
        case .planDetailExpertSeries: return "专业系列"
        case .planDetailTrainingSeries: return "训练系列"
        case .homePlanned: return "今日训练已安排"
        case .homeDone: return "今日训练已完成"
        case .homeLesson: return "第 {count} 课"
        case .homeRecommendation: return "官方建议 · 未加入"
        case .homeAddLesson: return "加入今日安排"
        case .homeChoosePlan: return "选择一个计划开始训练"
        case .homeFreeInstead: return "或直接进行自由训练"
        case .homeCarry: return "昨日有未完成训练"
        case .homeCarryOne: return "昨日有 {count} 项未完成"
        case .homeCarryOther: return "昨日有 {count} 项未完成"
        case .homeAddToday: return "加入今天"
        case .homeAdded: return "已加入今天"
        case .homeAddedLesson: return "已加入今日安排"
        case .homeCarryFailed: return "加入失败，请稍后重试"
        case .homeLessonUnavailable: return "当前课程暂时无法加载"
        case .homeLessonFailed: return "无法加入当前课程，请重试"
        case .homeStartFailed: return "无法开始这项训练，请重新编排"
        case .homeReorderFailed: return "调整顺序失败"
        case .homeRemoveActive: return "进行中的训练不能删除"
        case .homeRemoveFailed: return "删除失败，请稍后重试"
        case .homeSlogan: return "让每一杆，都更有把握。"
        case .homeActive: return "今日训练进行中"
        case .homePending: return "今日训练待安排"
        case .homeReminder: return "训练提醒"
        case .homeHelp: return "使用帮助"
        case .homeWeekly: return "本周训练"
        case .homeWeek: return "本周"
        case .homeStreak: return "连续"
        case .homeLoading: return "正在加载训练记录"
        case .homeDaysOne: return "{count} 天"
        case .homeDaysOther: return "{count} 天"
        case .homeWeekSummary: return "本周训练 {goal}，连续训练 {streak}"
        case .homeToday: return "今天"
        case .homeMon: return "一"
        case .homeTue: return "二"
        case .homeWed: return "三"
        case .homeThu: return "四"
        case .homeFri: return "五"
        case .homeSat: return "六"
        case .homeSun: return "日"
        case .homeWeekday: return "周{day}"
        case .homeTrained: return "已训练"
        case .homeUntrained: return "未训练"
        case .homeRunout: return "每日清台"
        case .homeResumeRunout: return "继续清台"
        case .homeRunoutDone: return "今日已清"
        case .homeRunoutPending: return "未开始"
        case .homeRunoutHint: return "打开单人清台挑战"
        case .homeRunoutEight: return "中八"
        case .homeRunoutNine: return "9 球"
        case .homeRunoutDrill: return "{count} 球"
        case .homeTodaySchedule: return "今日安排"
        case .homeAllDone: return "全部完成"
        case .homeCompletedOne: return "已完成 {index} / {count} 动作"
        case .homeCompletedOther: return "已完成 {index} / {count} 动作"
        case .homeEnded: return "本次训练已结束"
        case .homeSuggested: return "建议课尚未加入"
        case .homeEstimate: return "预计共 {count} 分钟"
        case .homeRecorded: return "已记录用时 {count} 分钟"
        case .homeUnavailable: return "部分内容暂不可用"
        case .homeMissing: return "训练内容暂时无法读取"
        case .homeScheduled: return "已编排"
        case .homeMoveUp: return "上移"
        case .homeMoveDown: return "下移"
        case .homeManage: return "管理{title}"
        case .homeDrillHint: return "查看动作详情，返回后保留今日安排位置"
        case .homeViewRecord: return "查看训练记录"
        case .homePlans: return "官方计划"
        case .homeFreeShort: return "自由"
        case .homeFree: return "自由训练"
        case .scheduleRunning: return "进行中"
        case .scheduleEnded: return "已结束"
        case .scheduleCompleted: return "已完成"
        case .scheduleAbandoned: return "已放弃"
        case .schedulePending: return "待训练"
        case .scheduleExpanded: return "已展开"
        case .scheduleCollapsed: return "已折叠"
        case .scheduleCollapseHint: return "轻点折叠课程内容"
        case .scheduleExpandHint: return "轻点展开课程内容"
        case .finishCurrentTraining: return "请先结束当前训练，再开始其他训练。"
        case .restRemainingProgress: return "休息剩余进度"
        case .returnToTraining: return "继续训练 {time}，点击返回"
        case .extendRest: return "增加 30 秒休息时间"
        case .restNoticeTitle: return "组间休息结束"
        case .restNoticeBody: return "可以开始下一组训练了。"
        case .weeklyNoticeTitle: return "今天练一会儿球吧"
        case .weeklyNoticeBody: return "打开 {app}，继续完成你的每周训练目标。"
        case .reminderBusy: return "提醒正在更新，请稍后重试"
        case .reminderDayRequired: return "请至少选择一天"
        case .reminderRestoreFailed: return "提醒未生效，请重新保存提醒设置。"
        case .reminderSaveFailed: return "提醒设置失败，请稍后重试"
        case .loginHero: return "球路计算 · 训练记录 · 数据复盘"
        case .loginHeadline: return "看懂球路，练出结果"
        case .loginBenefits: return "登录后可开启训练数据云同步，并购买或恢复会员。"
        case .loginApple: return "通过 Apple 登录"
        case .loginWeChat: return "通过微信登录"
        case .loginGuest: return "暂不登录，先体验"
        case .loginBusy: return "正在登录"
        case .loginCancelAuthorization: return "取消授权"
        case .loginTerms: return "《用户协议》"
        case .loginPrivacy: return "《隐私政策》"
        case .loginLegalNotice: return "登录即表示同意以上协议"
        case .loginLegalPending: return "用户协议与隐私政策发布后将在此提供可访问链接"
        case .loginAgeQuestion: return "你是否已满 14 周岁？"
        case .loginAgeEligible: return "已满 14 周岁"
        case .loginAgeUnder: return "不满 14 周岁，继续本机训练"
        case .loginAgeSkip: return "暂不回答，继续本机训练"
        case .loginAgeLocal: return "你可以继续本机训练。未满 14 周岁暂不开放登录、云同步和购买。"
        case .loginUnlinked: return "尚未关联 CuePhys 账号"
        case .loginLinkApple: return "已有账号请用原方式登录，再到“我的 → 账号安全”绑定 Apple。首次使用可以创建账号。"
        case .loginLinkWeChat: return "已有账号请用原方式登录，再到“我的 → 账号安全”绑定微信。首次使用可以创建账号。"
        case .loginCreate: return "创建新账号"
        case .loginChooseMethod: return "返回选择登录方式"
        case .accountSecurity: return "账号安全"
        case .accountApple: return "Apple登录"
        case .accountWeChat: return "微信登录"
        case .accountLink: return "绑定"
        case .accountLinked: return "已绑定"
        case .accountAuthorizing: return "授权中…"
        case .accountUnavailable: return "暂未开放"
        case .accountNoWeChat: return "未安装微信"
        case .accountAppleTip: return "建议绑定 Apple。这样即使无法使用微信，你也能登录原账号，查看训练记录、使用会员权益。"
        case .accountDelete: return "注销账号"
        case .accountDeleting: return "正在注销…"
        case .accountDeleteConfirm: return "确认注销"
        case .accountDeleteWarning: return "将永久删除你的账号和云端数据，本地数据保留。此操作不可撤销。"
        case .accountDeleteFailed: return "注销失败"
        case .accountDeleteRetry: return "注销失败，请检查网络后重试。"
        case .accountRetry: return "重试"
        case .accountCancel: return "取消"
        case .loginTap: return "点击登录"
        case .loginGuestMode: return "游客模式 · 点击登录"
        case .historySegment: return "历史"
        case .historyStatistics: return "统计"
        case .historyPreviousMonth: return "上个月"
        case .historyNextMonth: return "下个月"
        case .historyCalendarLoading: return "正在加载日历…"
        case .historyCalendarFailed: return "日历暂时无法更新，请重试"
        case .historyEmptyMonth: return "本月暂无记录"
        case .historyPreviousPage: return "上一页"
        case .historyNextPage: return "下一页"
        case .historyPage: return "第 {count} 页"
        case .historyEmpty: return "还没有训练记录"
        case .historyGetStarted: return "去开始第一次练球吧"
        case .historyNoReadableRecords: return "暂无可显示的记录"
        case .historyNoSession: return "当天无训练记录"
        case .historyManual: return "补记训练"
        case .historyManualTag: return "补记"
        case .historyRecord: return "训练记录"
        case .historyManyDrills: return "{name} 等 {count} 项"
        case .historyMinutes: return "{count} 分钟"
        case .historyDetail: return "训练详情"
        case .historyBasicsShort: return "基础"
        case .historyBasics: return "基础功训练"
        case .historyAccuracy: return "准度练习"
        case .historyCueAction: return "杆法专项训练"
        case .historySeparation: return "分离角训练"
        case .historyPositioning: return "走位训练"
        case .historyForceControl: return "控力训练"
        case .historySpecial: return "特殊球路训练"
        case .historyCombined: return "综合训练"
        case .historyOfficial: return "官方计划"
        case .historyTemplates: return "我的模版"
        case .historySource: return "训练来源"
        case .historyOpenSource: return "{source}，可查看来源"
        case .historyMissingSource: return "{source}，来源已删除"
        case .historyEditManual: return "编辑补记"
        case .historyDeleteRecord: return "删除记录"
        case .historyDeleteQuestion: return "删除这条训练记录？"
        case .historyDeleteManualWarning: return "删除后无法恢复，补记的用时与心得会一并移除。"
        case .historyDeleteWarning: return "删除后无法恢复，本次训练的组数与心得会一并移除。"
        case .historyDelete: return "删除"
        case .historyCancel: return "取消"
        case .historySave: return "保存"
        case .historyDone: return "完成"
        case .historyActionFailed: return "操作失败"
        case .historyEditNotes: return "编辑心得"
        case .historyShareImage: return "生成分享图"
        case .historyNotesFailed: return "心得未能保存，请重试。"
        case .historyRecordMissing: return "训练记录已不存在。"
        case .historyScoreFailed: return "成绩未能保存，请重试。"
        case .historyDeleteFailed: return "记录未能删除，请重试。"
        case .historyShotsMade: return "进球"
        case .historySets: return "组"
        case .historySuccessRate: return "成功率"
        case .historyMinuteUnit: return "分钟"
        case .historyTimeRange: return "时段"
        case .historyDate: return "日期"
        case .historyTotalMade: return "累计进球 {count}"
        case .historySetNumber: return "第{count}组"
        case .historyItemNote: return "本项心得"
        case .historyItemNoteLabel: return "本项心得，{note}"
        case .historyEditData: return "编辑数据"
        case .historyCannotSave: return "无法保存"
        case .historySetColumn: return "组"
        case .historyMadeColumn: return "进球"
        case .historyTotalColumn: return "总数"
        case .historyDurationColumn: return "用时秒"
        case .historyLayoutColumn: return "球形"
        case .historyMadeLabel: return "第{count}组进球数"
        case .historyTotalLabel: return "第{count}组总数"
        case .historyDurationLabel: return "第{count}组用时秒"
        case .historyLayoutLabel: return "第{count}组球形，{layout}"
        case .historyUnselected: return "未选择"
        case .historyTotalOverflow: return "本次训练总数过大，请检查各组总数"
        case .historyTargetInvalid: return "总数需为大于 0 的整数"
        case .historyMadeInvalid: return "进球数需为 0 或正整数"
        case .historyMadeTooHigh: return "进球数不能大于总数（{count}）"
        case .historySecondsInvalid: return "用时需为 0 或正整数秒，留空表示未记录"
        case .historyOneInvalid: return "有 {count} 处数据不合法，请先修正标红的组。"
        case .historyManyInvalid: return "有 {count} 处数据不合法，请先修正标红的组。"
        case .historyChineseEight: return "中式八球"
        case .historyNineBall: return "美式九球"
        case .historySnooker: return "斯诺克"
        case .summarySaved: return "已保存"
        case .summarySaving: return "保存中…"
        case .summarySaveTraining: return "保存训练"
        case .summaryCreateImage: return "生成分享图"
        case .summarySaveAndViewHistory: return "保存并查看历史"
        case .summaryViewHistory: return "查看历史记录"
        case .summaryDuration: return "训练时长"
        case .summaryUnderOne: return "不足 1"
        case .summaryUnderOneMinute: return "不足 1 分钟"
        case .summaryMinute: return "分钟"
        case .summaryDrills: return "训练项目"
        case .summarySets: return "总组数"
        case .summarySuccesses: return "成功次数"
        case .summarySuccessRate: return "整体成功率"
        case .summaryDetails: return "训练明细"
        case .summaryItemNote: return "本项心得"
        case .summarySetNumber: return "第 {index} 组"
        case .summaryLevel0: return "入门"
        case .summaryLevel1: return "初级"
        case .summaryLevel2: return "中级"
        case .summaryLevel3: return "高级"
        case .summaryLevel4: return "专家"
        case .summarySave: return "保存"
        case .summaryCancel: return "取消"
        case .summarySkip: return "跳过"
        case .summaryDone: return "完成"
        case .summaryHideKeyboard: return "收起键盘"
        case .summaryReturn: return "返回训练"
        case .summaryNotePrompt: return "1、您可以输入一些今天的训练感悟"
        case .summaryNoteTechnique: return "2、还可以记录需要注意的技术要点"
        case .summaryNotePlaceholder: return "在此开始记录..."
        case .summaryCharacterOne: return "{count} 字"
        case .summaryCharacterMany: return "{count} 字"
        case .summaryCharacterHint: return "{index} 字 · 建议精简至 {count} 字以内"
        case .summaryJournalAll: return "展示全部训练心得"
        case .summaryJournalRecent: return "展示最近 {count} 天的心得"
        case .summaryJournalEmpty: return "还没有训练心得"
        case .summaryJournalNoMatch: return "没有找到相关心得"
        case .summaryJournalHelp: return "训练结束后记下收获，也可以在补记训练时添加心得。"
        case .summaryJournalRead: return "翻阅心得"
        case .summaryJournalReadAll: return "翻阅全部 {count} 次心得"
        case .summaryJournalSearch: return "搜索心得或训练内容"
        case .summarySessionNotes: return "整次训练心得"
        case .summaryNoSessionNotes: return "暂无整次心得"
        case .summaryDrillNotes: return "动作心得"
        case .summaryShowRecord: return "查看这次训练记录"
        case .summaryNoDayNotes: return "这一天暂无可查看的心得。"
        case .summaryEditNotes: return "编辑心得"
        case .summaryNotesDetail: return "心得详情"
        case .summaryEdit: return "编辑"
        case .summaryNotSaved: return "未能保存"
        case .summaryDismiss: return "知道了"
        case .summarySaveRetry: return "保存失败，请稍后再试。已保留你的填写内容。"
        case .summaryChangedAccount: return "账号已变化，请返回后重新打开。"
        case .summaryLocked: return "这条记录已超出当前可查看的历史范围，请开通 Pro 后再编辑。"
        case .summaryUnavailable: return "这条训练记录已不存在，请返回后重新查看。"
        case .summarySessionOne: return "{count}次训练"
        case .summarySessionMany: return "{count}次训练"
        case .summaryManual: return "补记"
        case .summaryMinutes: return "{count}分钟"
        case .summaryDrillUnit: return "项"
        case .summarySetUnit: return "组"
        case .summarySuccessUnit: return "次"
        case .summaryUnlocked: return "已解锁"
        case .summaryLockedBadge: return "未解锁"
        case .summaryPro: return "Pro 内容"
        case .trainingOwnerRestart: return "账号已切换，请重新开始训练"
        case .trainingOwnerSave: return "账号已切换，不能保存到其他账号"
        case .trainingNotLoaded: return "训练内容尚未加载完成，请稍后重试"
        case .trainingNotStarted: return "请先开始对应课程再保存"
        case .trainingScheduleChanged: return "今日安排已变更，请返回后重新进入"
        case .trainingSaveRetry: return "训练记录保存失败，请确认设备存储空间充足后重试"
        case .tutorialTop: return "回到顶部"
        case .tutorialBottom: return "跳到末尾"
        case .tutorialClose: return "关闭"
        case .tutorialCloseImage: return "关闭图片预览"
        case .tutorialMedia: return "精讲媒体"
        case .drillRunning: return "训练进行中"
        case .drillFinished: return "本项训练完成"
        case .totalMade: return "共进球 {index}/{count}"
        case .tableLayout: return "球台示意"
        case .replayIdle: return "等待回放"
        case .replayArranging: return "切换球形"
        case .replayObserving: return "观察球形"
        case .replayTransitioning: return "转镜中"
        case .replayAiming: return "瞄准中"
        case .replayMoving: return "球运动中"
        case .replayHolding: return "杆间停留"
        case .replayFinished: return "播放结束"
        case .replay2D: return "切换到2D俯视"
        case .replay3D: return "切换到3D视角"
        case .replayTable: return "球桌回放"
        case .replayControls: return "回放控制已显示"
        case .replayShow: return "轻点显示回放控制"
        case .replay: return "回放"
        case .replayPauseAfter: return "本杆结束后暂停"
        case .tutorialZoom: return "缩放 {count}%"
        case .tutorialFallback: return "此精讲暂以简体中文显示。"
        case .tutorialMissing: return "配图暂缺"
        case .tutorialUnavailable: return "暂时无法打开精讲"
        case .tutorialRetry: return "当前训练项的精讲内容暂不可用，请稍后再试。"
        case .layoutProgress: return "球形 {index}/{count}"
        case .runProgress: return "第 {index} 遍"
        case .shotProgress: return "第 {index}/{count} 杆"
        case .drillProgress: return "第 {index} 项，共 {count} 项"
        case .drillCountOne: return "共 {count} 项"
        case .drillCountOther: return "共 {count} 项"
        case .end: return "结束"
        case .exit: return "退出"
        case .back: return "返回"
        case .endTraining: return "结束训练"
        case .askEndTraining: return "结束训练？"
        case .askExitTraining: return "退出训练？"
        case .endTrainingMessage: return "结束后可以记录本次训练心得。"
        case .exitTrainingMessage: return "训练尚未开始，退出将返回上一页。"
        case .trainingNotes: return "训练心得"
        case .trainingSummary: return "训练总结"
        case .saveFailed: return "保存失败"
        case .acknowledge: return "确定"
        case .trainingTime: return "训练时间 {time}"
        case .pauseTimer: return "暂停计时"
        case .resumeTimer: return "继续计时"
        case .skipTimer: return "跳过计时"
        case .restoreTimer: return "恢复计时"
        case .timerSkipped: return "已跳过计时"
        case .restore: return "恢复"
        case .pause: return "暂停"
        case .resume: return "继续"
        case .minimize: return "最小化"
        case .more: return "更多"
        case .add: return "添加"
        case .notes: return "心得"
        case .switchView: return "切换"
        case .minimizeTraining: return "最小化训练"
        case .moreOptions: return "更多选项"
        case .addDrill: return "添加训练动作"
        case .editNotes: return "记录心得"
        case .showDrill: return "切换到单项视图"
        case .showOverview: return "切换到总览视图"
        case .rest: return "休息"
        case .restBetweenSets: return "组间休息"
        case .restEnded: return "休息结束"
        case .finishRest: return "完成休息"
        case .minimizeRest: return "最小化组间休息"
        case .expandRest: return "展开组间休息 {time}"
        case .skipRest: return "跳过休息 {time}"
        case .secondOne: return "{count}秒"
        case .secondOther: return "{count}秒"
        case .emptyTraining: return "从动作库挑选想练习的动作，开始记录训练"
        case .startTraining: return "开始训练"
        case .continueTraining: return "继续训练"
        case .trainShort: return "训练"
        case .continueShort: return "继续"
        case .planFallback: return "此计划暂以简体中文显示。"
        case .halfTableStraight: return "半台直线球"
        case .stopShots: return "定杆停点"
        case .warmup: return "热身"
        case .focused: return "专项训练"
        case .shotOne: return "{count} 球"
        case .shotOther: return "{count} 球"
        case .guide: return "精讲"
        case .guideHint: return "查看动作精讲"
        case .writeNotes: return "记录本项心得..."
        case .restSettings: return "休息设置"
        case .editRest: return "设置"
        case .restDuration: return "休息时长"
        case .confirm: return "确定"
        case .timeSets: return "每组计时"
        case .showRate: return "显示成功率"
        case .selected: return "已选"
        case .notSelected: return "未选"
        case .training: return "训练"
        case .drills: return "动作库"
        case .practice: return "练习"
        case .history: return "记录"
        case .profile: return "我的"
        case .general: return "通用设置"
        case .display: return "显示"
        case .language: return "语言"
        case .automatic: return "跟随系统"
        case .appearance: return "外观"
        case .light: return "浅色"
        case .dark: return "深色"
        case .frameRate: return "帧率"
        case .fps: return "{count} 帧"
        case .frameHelp: return "用于球桌画面，默认 60 帧。更高帧率更流畅，也更耗电；实际表现受设备与运行状态影响。"
        case .preview: return "语言预览仅覆盖部分界面，其他内容仍显示简体中文。"
        case .setsOne, .setsOther: return "{count} 组"
        case .trainingDay: return "训练日为 {date}"
        }
    }

    func countText(_ key: Key, _ count: Int) -> String {
        text(key).replacingOccurrences(of: "{count}", with: String(count))
    }

    // CurrentWeekDays starts on Monday even when the display language starts weeks on Sunday.
    var homeWeekdays: [String] {
        [Key.homeMon, .homeTue, .homeWed, .homeThu, .homeFri, .homeSat, .homeSun].map(text)
    }

    func practiceCountLabel(_ count: Int) -> String {
        countText(count == 1 ? .homePracticedOnce : .homePracticedMany, count)
    }

    /// Labels, both values and the combined VoiceOver sentence use the same language.
    func weeklyLanguage(goal: Int, streak: Int?) -> Self {
        #if DEBUG
        return presentationLanguage(requiring: [.homeWeek, .homeStreak,
            goal == 1 ? .homeDaysOne : .homeDaysOther,
            streak == 1 ? .homeDaysOne : .homeDaysOther,
            streak == nil ? .homeLoading : .homeWeekSummary])
        #else
        return .simplified
        #endif
    }

    func homeDays(_ days: Int?) -> String {
        text(days == 1 ? .homeDaysOne : .homeDaysOther)
            .replacingOccurrences(of: "{count}", with: days.map(String.init) ?? "—")
    }

    func homeGoal(trained: Int?, goal: Int) -> String {
        (trained.map(String.init) ?? "—") + " / " + homeDays(goal)
    }

    func homeCompleted(_ completed: Int, total: Int) -> String {
        progress(total == 1 ? .homeCompletedOne : .homeCompletedOther, index: completed, count: total)
    }

    func tutorialZoom(percent: Int) -> String {
        countText(.tutorialZoom, percent)
    }

    func drillCount(_ count: Int) -> String {
        countText(count == 1 ? .drillCountOne : .drillCountOther, count)
    }

    func progress(_ key: Key, index: Int, count: Int) -> String {
        countText(key, count).replacingOccurrences(of: "{index}", with: String(index))
    }

    func run(_ index: Int) -> String {
        text(.runProgress).replacingOccurrences(of: "{index}", with: String(index))
    }

    func timeLabel(_ key: Key, time: String) -> String {
        text(key).replacingOccurrences(of: "{time}", with: time)
    }

    func restAction(expand: Bool, seconds: Int) -> String {
        let action: Key = expand ? .expandRest : .skipRest
        let duration: Key = seconds == 1 ? .secondOne : .secondOther
        #if DEBUG
        if self != .simplified {
            let table = Self.translations[rawValue]
            if table?[action.rawValue] == nil || table?[duration.rawValue] == nil {
                return Self.simplified.restAction(expand: expand, seconds: seconds)
            }
        }
        #endif
        return timeLabel(action, time: countText(duration, seconds))
    }

    func sets(_ count: Int) -> String {
        text(count == 1 ? .setsOne : .setsOther).replacingOccurrences(of: "{count}", with: String(count))
    }

    func shots(_ count: Int) -> String {
        text(count == 1 ? .shotOne : .shotOther).replacingOccurrences(of: "{count}", with: String(count))
    }

    func frameRate(_ value: Int) -> String {
        text(.fps).replacingOccurrences(of: "{count}", with: String(value))
    }

    func trainingDay(formattedDate: String) -> String {
        text(.trainingDay).replacingOccurrences(of: "{date}", with: formattedDate)
    }
}

#if DEBUG
/// Pilot packets have two levels of keys (header/strings or language/field).
/// Foundation validates JSON syntax but collapses repeated keys, so retain conflicts
/// from the original UTF-8 before trusting either level of the resulting dictionary.
struct CueTranslationObject {
    let root: [String: Any]
    private(set) var duplicateTables = Set<String>()
    private(set) var duplicateFields = [String: Set<String>]()

    enum Invalid: Error {
        case root
        case duplicate(String)
    }

    init(_ data: Data) throws {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              String(data: data, encoding: .utf8) != nil, !data.contains(0)
        else { throw Invalid.root }
        self.root = root

        // Skip entire string values (including escaped quotes) and nested invalid values.
        // Decode escaped key spellings with Foundation, e.g. "name\u005Ah" and "nameZh".
        let bytes = Array(data)
        var depth = 0, index = 0
        var parent = ""
        var tables = Set<String>(), fields = Set<String>()
        while index < bytes.count {
            let token = bytes[index]
            index += 1
            switch token {
            case 123, 91: depth += 1  // { [
            case 125, 93: depth -= 1  // } ]
            case 34:
                let start = index
                var escaped = false
                while index < bytes.count, bytes[index] != 34 {
                    if bytes[index] == 92 {
                        escaped = true
                        index += 1
                    }
                    index += 1
                }
                guard index < bytes.count else { throw Invalid.root }
                let end = index
                index += 1
                while index < bytes.count, [9, 10, 13, 32].contains(bytes[index]) { index += 1 }
                guard depth <= 2, index < bytes.count, bytes[index] == 58 else { continue }
                let key = escaped
                    ? try JSONDecoder().decode(String.self, from: Data(bytes[(start - 1)...end]))
                    : String(decoding: bytes[start..<end], as: UTF8.self)
                if depth == 1 {
                    parent = key
                    fields.removeAll(keepingCapacity: true)
                    if !tables.insert(key).inserted { duplicateTables.insert(key) }
                } else if !fields.insert(key).inserted {
                    duplicateFields[parent, default: []].insert(key)
                }
            default: break
            }
        }
    }

    func completePacket() throws -> [String: Any] {
        if let key = duplicateTables.sorted().first { throw Invalid.duplicate(key) }
        for (parent, keys) in duplicateFields {
            if let key = keys.sorted().first { throw Invalid.duplicate(parent + "/" + key) }
        }
        return root
    }

    static func readable(_ value: String) -> Bool {
        var visible = false
        for scalar in value.unicodeScalars {
            let p = scalar.properties
            if p.isWhitespace { continue }
            if p.generalCategory == .control { return false }
            if !p.isDefaultIgnorableCodePoint, p.generalCategory != .nonspacingMark,
               p.generalCategory != .enclosingMark, p.generalCategory != .format { visible = true }
        }
        return visible
    }
}
#endif
