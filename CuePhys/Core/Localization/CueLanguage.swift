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
        case shareTitle, shareBackground, shareFont
        case shareOptions, shareHideRate, shareFriend
        case shareTimeline, sharePhotos, shareProcessing
        case shareNotice, sharePhotoDenied, sharePhotoRestricted, sharePhotoFailed
        case shareCharcoal, shareMonochrome, shareNightBlue
        case shareDeepPurple, shareRounded, shareOverview
        case shareBestSet, shareSpread, shareHiddenOne
        case shareHiddenMany, shareFoldedOne, shareFoldedMany
        case shareTagline, shareScan, shareWeChatMissing
        case shareWeChatUnavailable, shareWeChatBusy, shareInvalidImage
        case shareLargeImage, shareWeChatUnconfirmed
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
        case ageNotice, ageBandConfirm, ageBandEdit, ageAccept
        case guestExit, guestContinue, ageCorrection, ageCorrectionHelp
        case loginLinkApple, loginLinkWeChat, loginCreate
        case loginChooseMethod, accountSecurity, accountApple
        case accountWeChat, accountLink, accountLinked
        case accountAuthorizing, accountUnavailable, accountNoWeChat
        case accountAppleTip, accountDelete, accountDeleting
        case accountDeleteConfirm, accountDeleteWarning, accountDeleteFailed
        case accountDeleteRetry, accountRetry, accountCancel
        case loginFailed, accountLinkFailed, accountLinkConflict
        case accountSignInAgain, accountOffline, accountTimeout
        case accountConnectionFailed, accountServiceUnavailable, accountWeChatUnavailable
        case accountWeChatInstall, accountWeChatBusy, accountWeChatTimeout
        case accountWeChatDenied
        case profileEditInfo, profileOpenInfo, introHeader
        case introSkip, introStep, profileCurrentSport
        case profileOffline, profileReconnect, profilePro
        case profileFree, profileGuestWarning, profileUnlock
        case profilePromo, profileMore, profileFavorites
        case profileGoals, profileWeeklyOne, profileWeeklyMany
        case profileBenefits, profileManage, profileLifetime
        case profileUpgrade, profileAbout, profileSignOut
        case profileGuestLocal, profileGuestSpoken, profileVersion
        case profileLocalGuest, profileLocalDetails, proPurchaseLimits, proRestoreLimits
        case profileMonth, profileIncludes, profileDays
        case profileDuration, profileStreak, profileLongest
        case profileDayUnit, profileDaysUnit, profileHourUnit
        case profileMinuteUnit, profileHourOne, profileHourMany
        case profileMinuteOne, profileMinuteMany, profileActiveForever
        case profileRenewalPending, profileValidUntil, profileRefreshSubscription
        case profileRefreshPro, profileNoSubscription, recordsRetry
        case recordsLoading, profileDefaultPhoto, profileUserPhoto
        case profilePhotoWithGender, profileEightBallImage, profileNineBallImage
        case profilePhotoLoading, profilePhotoUploading, profilePhotoDeleting
        case profileTitle, profileSummary, profileSaveFailed
        case profileRetry, profileCheckFields, profileChanged
        case profileNameTooLong, profileNameLength, profileInvalidBirthday
        case profileAccountChanged, profileNamePrompt, profileEditName
        case profileBasics, profileGender, profileUnset
        case profileMale, profileFemale, profilePrivate
        case profileAge, profileAgeValue, profileBirthday
        case profileDateOfBirth, profileAgeHint, profileClearBirthday
        case profileMainSport, profileZhuifen, profileBoth
        case profileOther, profileYears, profileFirstYear
        case profileOneToThree, profileThreeToFive, profileFivePlus
        case profileLinkedAccounts, profileWeChat, profileNotLinked
        case profileIntroProgress, profileIntroSport, profileIntroYears
        case profileIntroGender, profileIntroPrivate, profileIntroAge
        case profileUnderFourteen, profileAgeRange, profileOverFiftyFive
        case profileStart, avatarLoadFailed, avatarSaveFailed
        case avatarDeleteFailed, avatarCacheFailed, avatarReadFailed
        case avatarReadOther, avatarPhotoAccess, avatarPhotoRetry
        case avatarInvalidImage, avatarTooLarge, avatarWrongAccount
        case avatarChoose, avatarRemove, avatarPreview
        case avatarZoom, avatarCrop, avatarUse
        case syncConsentTitle, syncConsentEnable, syncConsentDecline
        case syncConsentBody, syncMergeTitle, syncMergeAccept
        case syncMergeDecline, syncMergeBody, syncFailureTitle
        case syncNoticeOK, syncInspectionFailed, syncMigrationFailed
        case syncIncomplete, deletionComplete, deletionApplePending
        case deletionAppleManual, deletionGuestRecovery, deletionAvatarCache
        case syncDataManagement, syncGuestHelp, syncGuestLocalOnly, syncCloudToggle, syncOffDetails
        case syncScope, syncNow, syncBusy
        case syncAwaitingMerge, syncInProgress, syncStopped
        case syncTestAccount, syncContinuing, syncUpToDate
        case syncAdded, syncSessionOne, syncSessionMany
        case syncScoreOne, syncScoreMany, syncClearCache
        case syncClearConfirm, syncClearWarning, syncCacheCalculating
        case syncDataExport, syncExportSoon, introSlogan
        case introLoading, introSkipTour, introContinue
        case introGetStarted, introAboutYou, introAim
        case introSeparation, introSpin, introPosition
        case introRunout, introPlans, introAimMessage
        case introSeparationMessage, introSpinMessage, introPositionMessage
        case introRunoutMessage, introPlansMessage, introAimImage
        case introSeparationImage, introSpinImage, introPositionImage
        case introRunoutImage, introPlansImage, introAimCaption
        case introSeparationCaption, introPlansCaption
        case proRestore, proPurchaseState, proHero
        case proLoading, proReload, proOnce
        case proLoginHint, proCheckAccount, proWaiting
        case proOwned, proProcessing, proReloadProduct
        case proPrice, proUnavailable, proSimulatorSetup
        case proPayment, proWaitHint, proReselect
        case proAccounts, proTerms, proPrivacy
        case proLegalPending, proSimFree, proSimPro
        case proSimLogin, proLogin, proSimOwned
        case proSimLock, proSimUnlock, proPending
        case proConfirming, proSwitched, proFailed
        case proPurchaseRestricted, proPurchaseUnavailable, proPurchaseNetwork
        case proRestored, proMissing, proNetwork
        case proTimeout, proLoadFailed, proNoOwner
        case proOtherOwner, proLoginPurchase, proCannotBuy
        case proVerification, proLoginRestore, proRestoreFailed, proRestoreUnresolved
        case proUnlocked, proLocked, proStatusDetail
        case proManage, proUpgrade, proLifetime
        case proAnnual, proMonthly, proMember
        case proUnlockAction, loginAgeRequired, proBenefitHeading
        case introFilmAimTitle, introFilmAimBody
        case introFilmSeparationTitle, introFilmSeparationBody
        case introFilmSpinTitle, introFilmSpinBody
        case introFilmPositionTitle, introFilmPositionBody
        case introFilmRunoutTitle, introFilmRunoutBody
        case introFilmPlansTitle, introFilmPlansBody
        case introClipPause, introClipPlay, introClipReplay
        case introClipFollow, introClipOverhead, introDailyChallenge
        case offerUnlocks, offerLifetime, offerNoRenewal
        case offerViewAll, offerPlans, offerGuides
        case offerTools, offerPlanUnit, offerItemUnit
        case offerPlanTopics, offerLessons, offerGuideExamples
        case offerToolExamples, offerMyBenefits, offerBenefits
        case offerFree, offerRunout, offerOneRack
        case offerRacks, offerUnlimitedRacks, offerCategories
        case offerQuestions, offerUnlimitedQuestions, offerPosition
        case offerHistory, offerDays, offerAllHistory
        case offerSeparation, offerSeparationDetail, offerSpin
        case offerSpinDetail, offerSolver, offerSolverDetail
        case offerThree, offerThreeDetail, offerSnake
        case offerSnakeDetail, offerPhoto, offerPhotoDetail
        case offerBank, offerBankDetail, offerDiamond
        case offerDiamondDetail
        case proBenefitOffer, proBenefitActive, proBenefitUnlocked
        case proBenefitGroupAccuracy, proBenefitGroupControl, proBenefitGroupPosition
        case proBenefitGroupAdvanced, proBenefitQuestionOne, proBenefitQuestionMany
        case proBenefitRackOne, proBenefitRackMany, proBenefitPracticeTerms
        case proBenefitDaily, proBenefitDailyDetail, proBenefitPlans
        case proBenefitPlansDetail, proBenefitDrills, proBenefitDrillsDetail
        case proBenefitAiming, proBenefitAimingDetail, proBenefitAtlases
        case proBenefitAtlasesDetail, proBenefitPosition, proBenefitSolver
        case proBenefitPlanThree, proBenefitPositionDetail, proBenefitPositionPractice
        case proBenefitPositionPracticeDetail, proBenefitSnake, proBenefitSnakeDetail
        case proBenefitPhoto, proBenefitPhotoDetail, proBenefitBank
        case proBenefitBankTool, proBenefitDiamondTool, proBenefitBankDetail
        case proBenefitAdvancedPractice, proBenefitAdvancedPracticeDetail, proBenefitHistory
        case proBenefitHistoryDetail, proBenefitStatistics, proBenefitStatisticsDetail
        case aboutTagline, aboutContact, aboutFeedback
        case aboutRate, aboutLegal, aboutTerms
        case aboutPending, aboutSubject, aboutDevice
        case aboutSystem, settingsApplySection, settingsApply
        case settingsSound, settingsMusic, settingsMusicHint
        case settingsShotSound, settingsGame, settingsGameHint
        case settingsOn, settingsOff, settingsDisplay
        case settingsView, settingsGrid, settingsCloseup
        case settingsOpacity, settingsPaths, settingsAllPaths
        case settingsBothPaths, settingsAimLine, settings3DPaths
        case settingsAids, settingsSeparation, settingsShowSeparation
        case settingsSeparationHint, settingsRehearsal, settingsRehearsalHint
        case settingsDeveloper, settingsUnlock, settingsSimHint
        case styleEquipment, styleRoom, styleTable
        case styleCloth, styleBall, styleCue
        case styleBreakCue, styleBreakCueHint
        case styleBreakEmber, styleBreakEmberDetail
        case styleBreakObsidian, styleBreakObsidianDetail
        case styleBreakAurora, styleBreakAuroraDetail
        case styleBreakThunder, styleBreakThunderDetail
        case styleBreakPolar, styleBreakPolarDetail
        case styleShowSights, stylePreviewHint, styleBallHint
        case styleCueHint, styleCueFootnote, styleRoomPreview
        case styleTablePreview, styleClothPreview, styleCombination
        case stylePreviewValue, styleDefaultRoom, styleSightsVisible
        case styleSightsHidden, styleCueLabel, styleBallLabel
        case styleRoomTournament, styleRoomTournamentDetail, styleRoomWalnut
        case roomMainLight, roomMainLightOn, roomMainLightOff, roomMainLightHint
        case styleRoomWalnutDetail, styleRoomEastern, styleRoomEasternDetail
        case styleTableCharcoal, styleTableCharcoalDetail, styleTableStandard
        case styleTableStandardDetail, styleTableWalnut, styleTableWalnutDetail
        case styleTableIvory, styleTableIvoryDetail, styleTableBlossom
        case styleTableBlossomDetail, styleClothGreen, styleClothTournamentBlue
        case styleClothMistGray, styleClothBurgundy, styleClothBlueGray
        case styleClothCamel, styleBallModern, styleBallModernDetail
        case styleBallMinimal, styleBallMinimalDetail, styleBallAmerican
        case styleBallAmericanDetail, styleBallBadge, styleBallBadgeDetail
        case styleBallBroadcast, styleBallBroadcastDetail, styleBallVintage
        case styleBallVintageDetail, styleKindSmall, styleKindSmallDetail
        case styleKindLarge, styleKindLargeDetail, styleCueOriginal
        case styleCueOriginalDetail, styleCueInkDragon, styleCueInkDragonDetail
        case styleCuePorcelain, styleCuePorcelainDetail, styleCueLandscape
        case styleCueLandscapeDetail, styleCueBlackGold, styleCueBlackGoldDetail
        case styleCueHeritage, styleCueHeritageDetail, styleCueWave
        case styleCueWaveDetail, styleCueOrbit, styleCueOrbitDetail
        case styleCueRacing, styleCueRacingDetail, styleCueKoi
        case styleCueKoiDetail, styleCueCircuit, styleCueCircuitDetail
        case librarySearch, libraryClear, libraryFavoriteError
        case libraryFavorite, libraryUnfavorite, librarySaved
        case libraryUnsaved, libraryGame, libraryType
        case libraryReset, libraryActive, libraryFilter
        case libraryEight, libraryNine, libraryAny
        case libraryAllTypes, librarySingle, libraryMulti
        case libraryRules, librarySingleBadge, libraryMultiBadge
        case libraryRuleBadge, libraryEmpty, libraryEmptyHint
        case libraryBrowse, libraryNoMatch, libraryFilterHint
        case libraryEmptyCategory, libraryCategoryHint, libraryAccuracy
        case libraryStroke, libraryAngles, libraryPosition
        case librarySpeed, librarySpecial, libraryMixed
        case libraryBasicsCaption, libraryAccuracyCaption, libraryStrokeCaption
        case libraryAnglesCaption, libraryPositionCaption, librarySpeedCaption
        case librarySpecialCaption, libraryMixedCaption, librarySecondary
        case libraryUnavailable, libraryUnavailableHint, libraryTitle
        case libraryFallback, libraryPoints, libraryGuide
        case libraryRequirements, libraryGoal, libraryDose
        case libraryTotalOne, libraryTotalMany, libraryRadar
        case libraryAim, librarySpin, libraryLimit
        case libraryPower, libraryNoData, libraryAdd
        case libraryTry, libraryNewName, libraryCreationFailed
        case libraryAddedToday, libraryAdded, libraryInToday
        case libraryInPlan, libraryIncludes, libraryItemOne
        case libraryItemMany, libraryCreate, librarySuggestion
        case libraryIndependent, libraryTemplateName, libraryTemplateHint
        case libraryLayout, libraryBallOne, libraryBallMany
        case libraryShotOne, libraryShotMany, libraryNoFavorites
        case libraryNoFavoritesHint, libraryShow, libraryRoundOne
        case libraryRoundMany, libraryShortEight
        case libraryCurrentLayout, librarySwitchLayout, replayRate
        case replayStoppedCue, replayStoppedObject, replayStoppedBoard
        case gateRestore, gateChecking, gateRefresh
        case gateExclusive, gateLogin, gatePurchase
        case helpScheduleAnswer, helpBrowsePlans, helpSchedule
        case helpManualAnswer, helpManual, helpReviewSection
        case helpNotesAnswer, helpViewNotes, helpNotes
        case helpReminderAnswer, helpSetReminders, helpReminder
        case helpDataSection, helpRestoreAnswer, helpOpenSettings
        case helpRestore, planListTitle, planListNew
        case planListOfficial, planListCustom, planListEmpty
        case planListPreparing, planListAlreadyToday, planListAddFailed
        case templateEdit, templatePlaceholder, templateEmptyHint
        case templateAddDrill, templateSaveOnly, templateSaveToday
        case templateSettings, templateSettingsFor, templatePasses
        case templateShotsPerSet, templateAttemptsPerSet, templateRacksPerSet
        case templateByLayout, templateTotalShots, templateTotalAttempts
        case templateTotalRacks, templatePassHint, templateRemove
        case templateOwnerChanged, templateIncomplete, templateStorage
        case templateAddFailed, templateScheduledFailed, templateRetryToday
        case pickerTitle, pickerSearch, pickerAdd
        case pickerDeselect, pickerDoneCount, pickerLoading
        case trainingSequenceOne, trainingSequenceMany
        case loginTap, loginGuestMode
        case historySegment, historyStatistics, historyPreviousMonth
        case historyNextMonth, historyCalendarLoading, historyCalendarFailed
        case historyEmptyMonth, historyPreviousPage, historyNextPage
        case historyPage, historyEmpty, historyGetStarted
        case historyQuestionOne, historyQuestionMany, historyAverageError
        case historyAverageUnavailable, historyCorrectPercent, historyToolUse, historyDrillTryout
        case historyActiveMinutes, historyLoadFailed, historyLoadRetry
        case historyReturnToRecords, historyMissingRecordTitle
        case statsWeek, statsMonth, statsYear
        case statsDailyMinutes, statsWeeklyMinutes, statsMonthlyMinutes
        case statsPreviousWeek, statsPreviousMonth, statsPreviousYear
        case statsUnavailable, statsReadRetry, statsRefreshRetry
        case statsPro, statsProBenefits, statsAnglePractice
        case statsNoData, statsNoDataHint, statsDateRange
        case statsOverview, statsTotalMinutes, statsIncluded
        case statsTable, statsCognitive, statsTools
        case statsTrainingDays, statsMeanTraining, statsChartTotal
        case statsChartLine, statsMean, statsManualMinutes
        case statsComparison, statsUnchanged, statsRateTitle
        case statsRateRule, statsNoScores, statsMixedUnits
        case statsBalls, statsRacks, statsAttempts
        case statsNew, statsBallOne, statsRackOne
        case statsAttemptOne, statsSetCount, statsAxisTime
        case statsAxisDuration, markerAngle, markerContact
        case markerKick, markerMasse, markerJump
        case markerBank, markerSafety, markerTwo
        case markerThree, markerSeparation, markerSimulation
        case markerTool, historyTotalQuestions, historyMeanError
        case historySmallestError, historyCorrectRate, historyQuestionsShort
        case historyMeanShort, historyAnswersTitle, historyLegacyMM
        case historyActualAngle, historyYourAngle, historyIndependent
        case historyAssisted, historyPracticeAgain, historyAidUnknown
        case historyMissedThreshold, historyCornerPocket, historySidePocket
        case historyGeometry, historyAimBackwards, historyAimWrongSide
        case historyAimMiss, historyAimAligned, historyAimLeft
        case historyAimRight, historyAimThin, historyAimThick
        case statsAngleHint, statsAngleGroup, statsAngleLatest
        case statsAngleFiltered, statsAngleFilterHint, statsAngleBreakdown
        case statsAngleMeans, statsAngleLegacy, statsAngleCurrent
        case statsAngleAllTime, historyCognitivePrediction, historyTableAngle
        case historyGhostBall, historyThinBand, sceneAngle
        case sceneAimPoint, sceneStraightBand, sceneSmallBand
        case sceneMediumBand, sceneLargeBand, statsAngleWeek
        case statsAngleMonth
        case layoutRetryRead, layoutBack, layoutSaveChanges
        case layoutSaveNew, layoutName, layoutCancel
        case layoutSave, layoutSaveOnlyHint, layoutNameHint
        case layoutFailed, layoutKeepDraft, layoutSaveCopy
        case layoutReload, layoutScaleTitle, layoutScaleSample
        case layoutConfirm, layoutDeleteQuestion, layoutDelete
        case layoutDeleteHint, layoutTools, layoutExpand
        case layoutCancelEdit, layoutApply, layoutResetTitle
        case layoutRecover, layoutTemplates, layoutRestoreOne
        case layoutRestoreAll, layoutRedo, layoutBackToPage
        case layoutRecoverHint, layoutPageDefault, layoutDefaultSettings
        case layoutTemplateSettings, layoutEdit, layoutPin
        case layoutUnpin, layoutDragToolbar, layoutMoveTop
        case layoutMoveBottom, layoutCurrent, layoutUndo
        case layoutReset, layoutSaveTemplate, layoutNoSelection
        case layoutShrink, layoutSize, layoutEnlarge
        case layoutSelectHint, layoutCollapse, layoutInvalidScale
        case layoutBackToList, layoutCloseMenu, layoutReadLegacy
        case layoutReadFailed, layoutInvalidConfiguration, layoutUnsupportedVersion
        case layoutMissingTemplate, layoutUnsupportedPage, layoutConflict
        case layoutRecoveryRequired, layoutDuplicateTemplate, layoutModeMismatch
        case layoutNoCommonControls, layoutWaitingForWindow, layoutWaitingForRotation
        case layoutWaitingForGroups, layoutRequiresOtherWindow, layoutWaitingForControls
        case layoutMeasurementFailed, layoutNotReady, layoutDirectionGroup
        case layoutInstrumentGroup, layoutPrimaryGroup, layoutReplayGroup
        case layoutPlanningGroup, layoutCameraGroup, layoutInfoGroup
        case layoutKeyboardGroup, layoutOpen, layoutBusy
        case layoutMore, layoutGroup, layoutReadOrSaveFailed
        case layoutTipPosition, layoutPower, layoutCueSpeed
        case layoutAim, layoutOverhead, layoutPocketPreview, layoutThirdPerson
        case layoutObserve, layoutFirstPerson, layoutRails
        case layoutRetryShot, layoutReplay, layoutHint
        case layoutSubmit, layoutNextQuestion, layoutAnswer
        case layoutMeasure, layoutRestart, layoutFinish
        case layoutRearrange, layoutBreak, layoutRerack
        case layoutPreviousShot, layoutPreviousStep, layoutNextShot
        case layoutReplaySequence, layoutNewRack, layoutDemoUnavailable
        case layoutPausing, layoutStart, layoutPlayDemo
        case layoutPause, layoutResume, layoutBreaking
        case layoutCalculating, layoutShoot, layoutElevate
        case layoutDemo, layoutSidespinLevel, layoutHeightLevel
        case layoutCancelInput, layoutBackspace, layoutSubmitAnswer
        case layoutDigit, layoutSolverMode, layoutNextSolution
        case layoutRetry, layoutDrawLine, layoutMeasureDistance
        case layoutMeasureAngle, layoutClearMeasurement, layoutSort
        case layoutSortRightLeft, layoutSortLeftRight, layoutDeleteBall
        case layoutDeleteLine, layoutClearConstraints, layoutConstraintTool
        case layoutShooting, layoutRetrySave, layoutRetryCalculation
        case layoutSkip, layoutViewSummary, layoutNewRoute
        case layoutStop, layoutReturnCueBall
        case pillDrag, pillUp, pillDown
        case practiceDefaults, practiceDefaultsHint, practiceCannotContinue
        case practiceReadFailed, practiceRetryOrReset, practiceSetUpAgain
        case freeLimitReached, freeQuestionOne, freeQuestionMany
        case practiceContinuous, practiceDaily, practiceRemaining
        case practiceRemainingMulti, practiceVolume
        case tableMiss, tableCloseupMiss, tableCloseupLines
        case tableFineAim, tableFineAimHint, tableFineScale
        case tableNormalScale, tablePaletteHint, tableCueBall
        case tableNumberedBall, tableOn, tableOff
        case tableDragToPick, tableOneRail, tableManyRails
        case tableOffState, tablePickFirstRail, tableMoveFirstRail
        case tableMoreActions, tableTipPoint, tableTipPower
        case tableUnavailableView, tableLimitReached, tableFreeDaily
        case tableFreeDailyOne, tablePlayFirst, tablePocketMode
        case tableFreeMode, tableSwitchAim, tableSolve
        case tablePrinciple, tableSolveRange, tableClear
        case tableRestore, tableDisplay, tableViewAll
        case tableViewCue, tableViewObject, tableViewPocket
        case tableReturnAim, tableViewpoint, tableViewpointHint
        case tableElevationValue, tableElevationHint, tableElevation
        case tableScoreAction, tableScoreTitle, tableScore
        case tableBallCurrent, tableBallNext, tableDone
        case tableBallLater, tableWindow, tableRequirements
        case tableTrajectoryCount, tableNoRails, tableCollapseRails
        case tableCloseMenu, tableGhost, tablePaths
        case tableBreakGame, tableHideLines, tableView
        case tableGridPrecision, tableGridSnap, tableShowGrid
        case tablePathMode, tableOpacity, tableResetBalls
        case tableClearRole, tableLockedBall, tablePutBack
        case tableChooseRole, tableLocate, tablePlace
        case tablePathLabels, tableRailBlue, tableRailGold
        case tableRailPurple, tableRailCoral, tableRailCyan
        case tableRailOrange, tableRailNumber, tableOptionalRail
        case tableNoSolution, tableTryShot, tableClosePanel
        case tableCameraSelected, tableCameraNotSelected, tableTipShort
        case tableDragShort, tableTipPad, tableTipReadOnly
        case tableTipHint, tableTipHigher, tableTipLower
        case tableTipLeft, tableTipRight, tableTipLimited
        case tableTipCenter, tableTipClose, tableGhostNone
        case tableGhostRing, tableGhostSphere, tableGhostOff
        case tableObjectBall, tableNextShort, tableCueSpeedShort
        case tableShotActiveShort, tableRetryShort, tablePreviousShort
        case scenePocketBottomLeft, scenePocketBottomRight, scenePocketTopLeft
        case scenePocketTopRight, scenePocketLeft, scenePocketRight
        case scenePocketTop, scenePocketBottom, sceneFull
        case sceneThreeQuarter, sceneHalf, sceneQuarter
        case sceneThin, sceneTopView, sceneStaticTopView
        case sceneIdleFPS, sceneIdle, sceneTable
        case sceneAppearance, sceneShown, sceneHidden
        case sceneRate, sceneSelectPocket, sceneObjectLine
        case scenePocketRole, sceneTarget, sceneFirst
        case sceneSecond, sceneBoth, sceneNoTarget
        case sceneBlocked, sceneFewLayouts, sceneFewLayoutsOne
        case sceneRackOne, sceneRackMany, sceneQuestionOne
        case sceneQuestionMany, sceneMasse, sceneJump
        case sceneAccuracy, sceneSeparation, sceneKick
        case sceneDefense, sceneBank, sceneTargetContact
        case sceneTwoBall, sceneThreeBall, sceneMultiBall
        case sceneTipCenter, sceneTipHigh, sceneTipLow
        case sceneTipLeft, sceneTipRight, sceneTipHighLeft
        case sceneTipHighRight, sceneTipLowLeft, sceneTipLowRight
        case sceneBankUnavailable, sceneNoTip, sceneCoverage
        case sceneCoverageNoDetail, sceneDifferentLayouts, sceneQuotaUnavailable
        case sceneThinBand, sceneMixedBand, sceneNextQuestions
        case roomPractice, roomPracticeDetail, roomCalm
        case roomCalmDetail, roomAgain, roomAgainDetail
        case roomControl, roomControlDetail, roomEnjoy
        case roomEnjoyDetail, roomAngle, roomAngleDetail
        case roomRoute, roomRouteDetail, roomNext
        case roomNextDetail, scenePerspectiveSummary
        case practiceGame, practiceMode, practiceInstructions
        case practiceStart, practiceDefaultsRestored, multiEightEndgame
        case multiPlanned, multiIndependent, multiTargetCount
        case multiOwnCount, multiBallCount, multiOpponents
        case multiRandomOpponents, multiPlanningMarkers, multiRotationNote
        case multiEightNote, multiRotationPlan, multiEightPlan
        case multiIndependentNote
        case hudAimMode, hudAimSelection, hudFollowDemo
        case hudTableGroup, hudShotGroup, hudDiagramGroup
        case hudTryoutGroup, hudAimGroup, hudSolutionsGroup
        case hudPracticeGroup, hudHelpGroup, hudFormationGroup
        case hudGameplayGroup, hudAutoSelect, hudYes
        case hudNo, hudContact, hudMenuBack
        case hudBatteryUnavailable, hudBattery, hudBatteryPlugged
        case hudDeviceStatus, hudCollision, hudGeometric
        case hudGrid, hudAutoSnap, hudFit
        case hudClearLines, hudClearObjects, hudScoring
        case hudLastScore, hudShotSettings, hudRetryPrevious
        case hudNextRack, hudEndGame, hudGameEnded
        case hudCancelBreak, hudRepeatBreak, hudSameBreaker
        case hudSwitchBreaker, hudWarning, hudSwitch
        case hudResolveBack, hudFrameRate
        case practiceMatchPath, practicePlayPosition, practicePathScoring
        case practicePositionScoring, practiceSeparationScoring, practiceManualHeight
        case practiceManualSide, practiceShots, practiceManualHint
        case practiceFirstAngle, practiceAngles, practiceAnyAngle
        case practiceAny, practiceCueDistance, practicePocketDistance
        case practicePockets, practiceRailDistance, practiceDistanceNote
        case practiceFirstLayout, practiceLayout, practiceShort
        case practiceMiddle, practiceLong, practiceCueShort
        case practicePocketShort, practiceMiddleRange, practiceLongRange
        case practiceNearRail, practiceFrozenRail, practiceRegenerate
        case practiceChecking, practicePrepareFailed, practiceGrading
        case practicePerfect, practiceVeryGood, practiceGood
        case practiceFair, practicePoor, practiceVeryGoodRange
        case practiceGoodRange, practiceFairRange, practiceGradeDirection
        case practiceScoreRules, practiceGradeMethod, practiceGradeInvalid
        case practiceAimErrors, practiceAngleNote, practiceAimNote
        case practiceAccuracyNote, practiceSeparationNote, practiceTwoPathNote
        case practiceTwoPositionNote, practiceThreeNote, practiceGenericNote
        case practicePresetHeight, practicePresetSide, practiceIncludeHeight
        case practiceIncludeSide, practiceQuestionOptions, practiceTargetSpin
        case practicePresetHint, practiceTargetHint, practicePlayStroke
        case practiceDemo, practiceDemoHint, practiceAnswered
        case practiceFirstAnswerAverage, practicePathsTried, practiceSkipped
        case practiceScoredCount, practiceValidRate, practiceDifficulty
        case practiceValidSamples, practiceFirstShotAverage, practiceScoredQuestions
        case practiceSafetyAverage, practicePocketed, practicePocketRate
        case multiContinueRack, multiDailyLimit, multiSessionEnd
        case multiSessionPlayed, multiProgress, multiRoundProgress
        case multiPlaceCue, multiRotationGoal, multiSolids
        case multiStripes, multiRestartPrompt, multiRetryShot
        case multiResumePractice, multiCheckpointPrompt, multiHandleIssue
        case multiSaveFailed, multiQuotaFailed, multiBankUnavailable
        case multiIncomplete, multiScratch, multiLowest
        case multiMiss, multiOneAtATime, multiEarlyEight
        case multiWrongGroup, multiNoOwnBall, multiNextGone
        case multiNoScore, multiBlocked, multiNoDirect
        case multiCleared, multiAverage, multiPositionScore
        case multiAngle, multiDistance, multiSpace
        case multiDirection, multiZeroScore, multiNoComponents
        case multiChooseFirst, multiChooseFirstPocket, multiChooseSecond
        case multiChooseSecondPocket, multiChooseThird, multiFirstRequired
        case multiSecondRequired, multiEligible, multiOwnFirst
        case multiOpponent, multiEightLast, multiOwn
        case multiEligibleNow, multiPotted, multiTarget
        case multiPocket, multiFreeAim, multiSimulationFailed
        case multiNoPrediction, multiImpossible, multiCut
        case multiCueInWay, multiStatus, multiTargetStatus
        case multiPlanStatus, multiThirdStatus, multiScoredStatus
        case multiOnTable, multiShootHint, multiCalculatingShort
        case positionLoading, positionReviewLast, positionPracticeAlert
        case positionFinish, positionQuestion, positionQuestionNumber
        case positionAverage, positionReference, positionReferenceHint
        case positionActual, positionQuestionAverage, positionLastScore
        case positionThisScore, positionRetryShort, positionCannotPot
        case positionCut, positionCutMissing, positionNoDirectRoute
        case positionObjectMiss, positionFirstMiss, positionWrongFirst
        case positionSecondMoved, positionNextMiss, positionStartFailed
        case positionReferenceFailed, positionShotFailed, positionRecordingLarge
        case positionSaveShotFailed, positionDemoFailed, positionRestoreFailed
        case positionActionUnsaved, positionNextFailed, positionUnsaved
        case positionViewUnsaved, positionOwnerChanged, positionRefBlocked
        case positionRefUnavailable, positionTipBlocked, positionRouteBlocked
        case positionPairPrompt, positionPrevious, positionCurrent
        case positionShotScore, positionShotFailure, positionLegacyDifficulty
        case positionNoPath, positionPathIndex, positionPathAverage
        case contactInstructions, contactMode, contactRail
        case contactRailOne, contactRailTwo, contactRailThree
        case contactTiming, contactBefore, contactAfter
        case contactPocket, contactTolerance, contactForgiving
        case contactNormal, contactSensitive, contactFilters
        case contactFiltersNote, contactHints, contactColors
        case contactPlayback, contactPreparing, contactPrepareFailed
        case contactRequiredOne, contactRequiredTwo, contactRequiredThree
        case contactPrompt, contactPreviousResult, contactCurrentResult
        case contactWon, contactLost, contactSuccess
        case contactIncomplete, contactMissed, contactWrongRail
        case contactWrongRailCount, contactOtherRail, contactWrongOrder
        case contactUnknownRail, contactFailure, contactOutcome
        case threeChooseNextPocket, threeFullTable, threeStage
        case threeFirstShot, threeShotScore, threeEarlyBall
        case threeWrongBall
        case tableWindowPlay, tableWindowSpace, tableEnlargeWindow
        case tableClearPrompt, tableBreakView, tableCloseTransparency
        case tableFinishTransparency, tableOpaque, tableTransparent
        case positionQuestionAvgShort
        case bankInstructions, kickInstructions, railPracticeHint
        case railPracticeCount, railPracticePocket, bankCorner
        case bankPocketHint, bankWindow, bankSideTask
        case bankCornerTask, kickSingleTask, kickPairTask
        case kickManyTask, bankSuccess, kickSuccess
        case bankNotDirect, bankDouble, bankJaw
        case bankCountMismatch, bankMissed, kickNoContact
        case kickDirect, kickUnknown, kickNoRail
        case railRateShort
        case practiceHomeSearch, practiceHomeTopic, practiceHomeSelectTopic
        case practiceHomeSelectedTopic, practiceHomeCushion, practiceHomeSafety
        case practiceHomeControl, practiceHomeAdvanced, practiceHomeStrategy
        case practiceHomeBasicsHint, practiceHomeAccuracyHint, practiceHomeControlHint
        case practiceHomePositionHint, practiceHomeAdvancedHint, practiceHomeStrategyHint
        case practiceHomeRead, practiceHomeQuiz, practiceHomeExplore
        case practiceHomeTool, practiceHomeLookup, practiceHomeIntro
        case practiceHomeApplied, practiceHomeIntegrated, practiceHomeToolAX
        case practiceHomeLookupAX, practiceHomeUnlocked, practiceHomeLocked
        case practiceHomeCardLabel, practiceHomeNoMatch, practiceHomeTopicHint
        case practiceHomeSearchHint, practiceHomeBrowse, practiceHomeAiming
        case practiceHomeAimingPrincipleCard, practiceHomeMethods, practiceHomeAimingMethodsCard
        case practiceHomeSpin, practiceHomeSpinAndEnglishCard, practiceHomeCorrection
        case practiceHomeAimingCorrectionCard, practiceHomeAimChart, practiceHomeContactPointTableCard
        case practiceHomeFeel, practiceHomeBallFeelCard, practiceHomeTolerance
        case practiceHomePocketToleranceCard, practiceHomeAngles, practiceHomeAngleDynamicCard
        case practiceHomeGeometricQuizCard, practiceHomeSceneAimingCard, practiceHomeAimPointTrainingCard
        case practiceHomeAimPointSceneCard, practiceHomeAccuracyCard, practiceHomeSeparationChart
        case practiceHomeSeparationAngleAtlasCard, practiceHomeRailChart, practiceHomeCushionEnglishAtlasCard
        case practiceHomeComposer, practiceHomePositionPlayComposerCard, practiceHomePositionPlaySolverCard
        case practiceHomePlanThreeCard, practiceHomeSeparationPracticeCard, practiceHomeTwoBallPracticeCard
        case practiceHomeThreeBallPracticeCard, practiceHomeMultiBallPracticeCard, practiceHomeSnakePracticeCard
        case practiceHomeCustom, practiceHomeCustomFormationPracticeCard, practiceHomeBallExtractionCard
        case practiceHomeBatch, practiceHomeBatchDrillStudioCard, practiceHomeBankShotCard
        case practiceHomeDiamondSystemCard, practiceHomeMasseJump, practiceHomeMasseJumpCard
        case practiceHomeBankPracticeCard, practiceHomeKickPracticeCard, practiceHomeMassePracticeCard
        case practiceHomeJumpPracticeCard, practiceHomeKBallPracticeCard, practiceHomeDefensePracticeCard
        case theoryNaturalAngle, theoryNaturalAngleCard, theoryStun
        case theoryStunCard, theoryTangent, theoryTangentCard
        case theorySpeeds, theorySpeedsCard, theoryBackward
        case theoryBackwardCard, theoryKeyBall, theoryKeyBallCard
        case theoryClusters, theoryClustersCard, theoryRisk
        case theoryRiskCard, theorySidespin, theorySidespinCard
        case theorySafety, theorySafetyCard, theoryFlow
        case theoryFlowCard, theoryReference, theoryReferenceCard
        case snakeOrder, snakeLeftToRight, snakeRightToLeft
        case snakeByNumber, snakeLeftInstructions, snakeRightInstructions
        case snakeNumberInstructions, snakeQuantity, snakeRecent
        case snakeEmpty, snakeAttempt, snakeFailed
        case snakeStartNew, snakeOtherBall, snakeNoContact
        case snakeEndedEarly, snakeChanged, snakeStatus
        case snakeNext, snakeAimPocket, snakePlaceCue
        case snakeSetup
        case goalMonthlyRate, goalDaysPerWeek, goalRemindersOn
        case goalRemindersOff, goalReminderToggle, goalReminderTime
        case goalReminderDevice, goalReminderRepeat, goalReminderNext
        case goalNotificationsDenied, goalNotificationsAllowed, goalNotificationsOpen
        case goalNotificationsPrompt, goalReminderAlert, goalReminderAllow
        case defenseMode, defensePathMode, defenseFreeMode
        case defensePathNote, defenseFreeNote, defenseQuestions
        case defenseOne, defenseTwoBlack, defenseTwoOwn
        case defenseThree, defensePathFailed, defenseMissingAim
        case defensePrompt, defenseEightDown, defenseOwnDown
        case defenseWrongFirst, defenseNoRail, defenseNoScore
        case defenseNoRoute, defenseInsufficient, defenseResult
        case defenseScored, defenseUnscored, defenseMore
        case defenseSharedBall, defenseOwnBall, defenseOpponentBall
        case defenseWindow, defenseAvg, defenseSafety
        case defensePath, defenseSafetyAX, defensePathAX
        case defenseReferenceHint, defenseSingleHint, defenseChoose
        case defenseRef, defenseRoute, defenseDemo
        case defenseNoRailHit, defenseBottomLeft, defenseBottomRight
        case defenseTopLeft, defenseTopRight, defenseLeft
        case defenseRight, defenseRightLow, defenseRightHigh
        case defenseLeftLow, defenseLeftHigh, defenseBottom
        case defenseTop, defenseRefCue, defenseShotCue
        case defenseRefBall, defenseShotBall, defenseRefCueAX
        case defenseShotCueAX, defenseRefBallAX, defenseShotBallAX
        case manualDate, manualDuration, manualContentExample
        case manualContentTitle, manualContentHint, manualNotesOptional
        case manualNotesPrompt, manualEffect, manualOldDate
        case manualSaveAnyway, manualOldDateMessage, manualInvalid
        case manualOwnerChanged, manualUnavailable
        case startupPreparing, angleRecoveryBanner, angleAnswerUnsaved
        case angleActionUnsaved
        case retiredPracticeTitle, retiredPracticeBody
        case practicePrompt, practiceFinishUnsaved, accuracyRateShort
        case accuracyTipFree, accuracyTipHeight, accuracyTipSide
        case accuracyNoSide, accuracyFixed, accuracyAssigned
        case accuracyClearance, accuracySuccess, accuracyWrongPocket
        case accuracyDirect, accuracyNoResult, accuracyLimit
        case accuracyLimitSummary, accuracyAimBlocked, accuracyShotUnsaved
        case accuracyIncomplete, accuracyReadFailed, separationAdjust
        case separationReferenceFailed, separationDemoFailed, separationNoContact
        case separationScoreLine, tolerancePocket, toleranceMargin
        case toleranceBall, toleranceChoose, toleranceAdd
        case toleranceJaws, toleranceUnavailable, accuracyCenterHeight
        case spatialRoute, spatialDetails, spatialNormal
        case spatialSlow, spatialNoShot, spatialHeight
        case spatialBlocked, spatialLandingNone, spatialLandingMarked
        case spatialPotted, spatialOutside, spatialEmptyList
        case spatialBall, spatialReturnCue, spatialRackShort
        case spatialClearPrompt, spatialResetPrompt, spatialReadPath
        case spatialReadPractice, spatialReadLegacy, spatialInvalidLayout
        case spatialSaveLayout, spatialSaveShot, spatialIncomplete
        case spatialPlaybackFailed, spatialNoRoom, spatialAngleLimit
        case spatialRecommendationFailed, spatialMasseGuide, spatialJumpGuide
        case spatialDistance, spatialMeters, spatialPosition
        case spatialPositionValue, spatialPositionHint, spatialBlockage
        case spatialBlockageValue, spatialBlockageHint, spatialPlayerReplay
        case spatialSpeed, spatialElevation, spatialTipX, spatialTipY
        case spatialObstacle, spatialCueOff, spatialObjectOff
        case spatialEightPotted, spatialEightOff, spatialEightFirst
        case spatialEightTouched, spatialMiss, spatialRailFirst
        case spatialJumpFailed, spatialMasseFailed, spatialNoCompletion
        case spatialUnconfirmed, spatialStartFailed, spatialDraftFailed
        case spatialDataFailed, spatialCalculationFailed, spatialResultFailed
        case spatialResave, spatialStrokeFailed, spatialRetryFailed
        case spatialFinishFailed, spatialDemoFailed, spatialDemoCameraFailed
        case spatialProgressFailed, spatialReviewFailed
        case tutorialSidespinShort, tutorialStraightShort
        case theoryT04Headline, theoryT04Intro, theoryT04Caption
        case theoryT04Why, theoryT04Recall, theoryT04Pace
        case theoryT04NineTitle, theoryT04NineBody, theoryT04FiveTitle
        case theoryT04FiveIntro, theoryT04TipSpeed, theoryT04Uses
        case theoryT04TableNote, theoryT04SoftUse, theoryT04MediumSoftUse
        case theoryT04MediumUse, theoryT04MediumHardUse, theoryT04HardUse
        case theoryT04Choose, theoryT04See, theoryT04SeeDetail
        case theoryT04Upper, theoryT04UpperDetail, theoryT04Lower
        case theoryT04LowerDetail, theoryT04Margin, theoryT04MarginDetail
        case theoryT04Rhythm, theoryT04RhythmDetail, theoryT04Balance
        case theoryT04RailTitle, theoryT04RailChoice, theoryT04RailMargin
        case theoryT04ImpactTitle, theoryT04Impact, theoryT04Scope
        case theoryT04ScopeDetail, theoryT04Edges, theoryT04Slow
        case theoryT04Spin, theoryT04Rush, theoryT04RushFix
        case theoryT04Overshoot, theoryT04OvershootFix, theoryT04Excess
        case theoryT04ExcessFix, theoryRelatedPages, theoryT04Try
        case theoryT04TryDetail, theoryT04Rolling, theoryT04Curve
        case theoryT04Height, theoryT04Close, theoryT04Chart
        case theoryT04Reading, theoryT04Summary, theoryCommonMistakes
        case theoryT04LevelSoft, theoryT04LevelMediumSoft, theoryT04LevelMedium
        case theoryT04LevelMediumHard, theoryT04LevelHard, freePracticeTitle
        case freeAnglesShort, freeStatus, freeObjectCount
        case freeRemaining, freeFoulCount, freePlaceHint
        case freeBreakLocked, freeBallQuantity, freeNextShort
        case freeResetShort, freeDemoShort, freeDemoOff
        case freeBreakingShort, freeCueScratch, freeAlreadyPotted
        case freeCueLocked, freeBehindLine, freeBlockedSpot
        case freeRemoved, freeIllegalBall, freeNoPlacement
        case freeNewTarget, freeSwitchWarning, freeSwitchConfirm
        case freeRerackQuestion, freeKeepPlaying, freeChangePlayer
        case freeDailyUsed, freeDailyAvailable
        case dynamicAimCorridor, dynamicPotCorridor, dynamicMultiple
        case dynamicCut, dynamicShift, dynamicOffset
        case dynamicRatioAX, dynamicShiftAX, dynamicOffsetAX
        case dynamicThreeQuarter, dynamicHalf, dynamicQuarter
        case dynamicThin, dynamicDragHint, dynamicRailBlocked
        case dynamicBallBlocked, dynamicGridNearby, dynamicGridFull
        case dynamicGridGenerate, dynamicGridAssign, dynamicGridSnap
        case freeNoOverlap, freeCurrentPlayer, freeSystemRunout
        case dailyRulePlayerAStarts
        case freeFouls, dailyRuleSolid, dailyRuleStripe
        case dailyRuleEight, dailyRuleOpen, dailyRuleOpenHint
        case dailyRuleSolidsEight, dailyRuleStripesEight, dailyRuleVisit
        case dailyRuleVisitFirst, dailyRuleLegacy, dailyRuleWithHand
        case dailyRuleWithHead, dailyRuleHand, dailyRuleHeadHand
        case dailyRuleTakeHand, dailyRuleTakeHere, dailyRuleTakeHead
        case dailyRuleEightOut, dailyRuleRun, dailyRuleAutoRun
        case dailyRuleLater, dailyRuleCombo, dailyRuleNineBreak
        case dailyRuleAutoNine, dailyRuleCompleted, dailyRuleEnded
        case dailyRuleDecideBreak, dailyRuleCrossFailed, dailyRuleCrossFirst
        case dailyRuleEightLegal, dailyRuleOpenEight, dailyRuleGroupLeft
        case dailyRuleEarlyEightEnd, dailyRuleContinueHand, dailyRuleAssign
        case dailyRuleContinue, dailyRuleFoulNine, dailyRuleNineLegal
        case dailyRuleNoBall, dailyRuleIllegalFirst, dailyRuleNoRail
        case dailyRuleCueOff, dailyRuleTargetOff, dailyRuleIllegalEight
        case dailyRuleFirstSolid, dailyRuleFirstStripe, dailyRuleFirstInvalid
        case dailyRuleShouldHit, dailyRuleTurnSolid, dailyRuleTurnStripe
        case dailyRuleTurnOpen, dailyRuleVisitOver, dailyRuleFoul
        case dailyRuleFoulRespot, dailyRuleClearSolid, dailyRuleClearStripe
        case dailyRuleClearOwn, dailyRuleEightOff, dailyRuleEightOffEnd
        case dailyRuleEightEarlyEnd, dailyRuleEightFoulEnd, dailyRuleGroupContinue
        case dailyRuleMissOpen, dailyRuleCrossGroup, dailyRuleGroupEmpty
        case dailyRuleMissTurn, dailyRuleMissOwn, dailyRuleBreakRepeat
        case dailyRuleBreakRepeatEnd, dailyRuleBreakRail, dailyRuleBreakChoice
        case dailyRuleBallOff, dailyRuleBreakStart, dailyRuleBreakFoulChoice
        case dailyRuleBreakDry, dailyRuleRespotContinue, dailyRuleOpenContinue
        case dailyRuleMissVisit, dailyRuleDryVisit, dailyRuleAutoContinue
        case dailyRuleBreakContinue, dailyRuleAlreadyIn, dailyRulePlayEight
        case dailyRuleFinishGroup, dailyRuleChooseGroup, dailyRuleChooseOpen
        case dailyRuleNoTarget, dailyRuleFirstCombo, dailyRuleChooseFirst
        case dailyRulePlayerA, dailyRulePlayerB, dailyRulePlayerGroup
        case dailyRuleVs, dailyRuleWinner, dailyRuleOpenFirst
        case dailyRuleOwnCleared, dailyRuleWrongGroup, dailyRuleOwnLeft
        case dailyRuleBareFoul, dailyRuleEightWinner, dailyRuleRunWinner
        case dailyRulePlayerHand, dailyRulePlayerHandMove, dailyRulePlayerContinue
        case dailyRulePlayerNext, dailyRulePointLabel, dailyRulePointsWin
        case dailyRulePointsDraw, dailyRulePointsBoard, dailyRuleLowest
        case dailyRulePointsAdded, dailyRulePrepare, dailyRuleRespot
        case dailyRuleWithRespot, dailyRuleHandleBreak, dailyRuleVisitOne
        case dailyRuleVisitMany, dailyRuleShotOne, dailyRuleShotMany
        case dailyRuleDoneToday, dailyRuleBreakFoul, dailyRuleBreakMoving
        case dailyRuleBreakIncomplete, dailyRuleBreakTerminal, dailyRuleBreakCue
        case dailyRuleBreakReady, dailyRuleRacked, dailyRuleNoScore
        case dailyRuleMeanOne, dailyRuleMeanMany, dailyRuleNoRest
        case dailyRuleNoPocket, dailyRuleFirstMissed, dailyRuleTurnChanged
        case dailyRulePositionReason, dailyRuleBreakAim, dailyRuleBreakAim2D
        case dailyRuleBreakPaused, dailyRuleBreakCalculating, dailyRuleBreakFailed
        case dailyRuleStroking, dailyRuleBreaking, dailyRuleSettled
        case dailyRuleVoid, dailyRuleBreakScratch, dailyRuleAfterBreak
        case dailyRuleBreakHelp, dailyRulePalette
        case boardReadFailed, boardSaveFailed, boardBackupFailed
        case boardResetPrompt, boardBackupAndReset, boardExitPrompt
        case theoryOriginalArticle, theoryLinkSpinChange, theoryLinkShotPath
        case theoryLinkStunAngle, theoryLinkTangentFollow, theoryLinkTipHeight
        case theoryLinkAim, theoryLinkTangentPosition, theoryLinkTangentCenter
        case theoryLinkRollingAngle, theoryLinkSpinAtContact, theoryLinkEightHeights
        case theoryLinkRollingRange, theoryLinkIdealStun, theoryLinkIdentifySpin
        case theoryLinkSpinEffects, theoryLinkAimEffects, theoryLinkSideRebound
        case theoryLinkTangentGuide, theoryLinkRiskQuestions, theoryLinkRiskDetail
        case theoryLinkKeepKey, theoryLinkPlanCluster, theoryLinkPositionZone
        case theoryLinkPlanBack, theoryLinkPlanBackDetail, theoryLinkKeepOptions
        case theoryLinkFinishRisk, theoryLinkHanger, theoryLinkBreakoutChoice
        case theoryLinkBreakoutRisk, theoryLinkBreakoutOrder, theoryLinkKeepFinish
        case theoryLinkClusterSafety, theoryLinkReliableSpeed, theoryLinkSafetyFactors
        case theoryLinkWorthRisk, theoryLinkSafetyOutcome, theoryLinkUseCluster
        case theoryLinkInitialPath, theoryLinkMatchSpeed, theoryLinkOnePage
        case theoryLinkReviewTime, theoryLinkAssess, theoryLinkOrder
        case theoryLinkProtect, theoryLinkTiming, theoryLinkSafetyOption
        case theoryLinkSpinGeometry, theoryLinkEliminate, theoryLinkCompensate
        case theoryLinkRoutine, theoryLinkRoutineDetail, theoryQuickFlow
        case theoryQuickT01, theoryQuickT02, theoryQuickT03
        case theoryQuickT04, theoryQuickT09, theoryQuickT05
        case theoryQuickT06, theoryQuickT07, theoryQuickT08
        case theoryQuickT10, theoryT01PracticeNote, theoryT02PracticeNote
        case theoryT09PracticeNote, theoryT05PracticeNote, theoryT06PracticeNote
        case theoryT07PracticeNote, theoryT08PracticeNote, theoryT10PracticeNote
        case theoryFlowPracticeNote, theoryQuickRefPracticeNote, theoryIndexTitle
        case theoryIndexGuide, theoryIndexIntro, theoryIndexSoonHelp
        case theoryIndexSoon, theoryIndexUpcoming, theoryGroupCollision
        case theoryGroupCollisionHint, theoryGroupSpin, theoryGroupSpinHint
        case theoryGroupTactics, theoryGroupTacticsHint, theoryGroupFlow
        case theoryGroupFlowHint, theoryIndexT01, theoryIndexT02
        case theoryIndexT03, theoryIndexT04, theoryIndexT09
        case theoryIndexT05, theoryIndexT06, theoryIndexT07
        case theoryIndexT08, theoryIndexT10, theoryIndexFlow
        case theoryIndexQuickRef, composerDiscardOne, composerDiscardMany
        case composerTryoutInfo, composerFirstUse, composerMode
        case composerSequence, composerFree
        case sequenceAim, sequenceTarget, sequenceFinished
        case sequencePreview, sequencePreviewDone, sequenceCannotContinue
        case sequenceUnavailable, sequenceSkipped, sequenceCueScratch
        case sequenceCueMissing, sequenceMissingTarget, sequenceImported
        case sequenceReplaying, sequenceRackReady, sequenceFreeReady
        case sequenceComboReady, sequencePositionReady, sequenceMiss
        case sequenceBlocked, sequencePotted, sequenceLimit
        case tryoutGoal, tryoutFocus, tryoutSetup
        case tryoutPot, tryoutFollow, tryoutPractice
        case tryoutContinuous, tryoutRepeat, tryoutShotCount
        case sequenceShooting, quizStatsReset, quizResetWarning
        case quizAttempts, quizPercent, quizAverage
        case quizLeft, quizShuffle, quizHideGuide
        case quizShowGuide, quizEstimate, quizRange
        case quizRound, quizRecentOne, quizRecentMany
        case quizFirstStep, quizReviewHint, quizCompare
        case quizDifference, quizReview, quizExact
        case quizTiny, quizHigh, quizLow
        case quizAccurate, quizClose, quizOff
        case quizResult, quizError
        case sequenceModeFree, sequenceModePocket, sequenceSelectFirst
        case sequenceNoLine, sequenceNoPocket, sequenceAimChanged
        case sequenceNoRoute
        case planningHelp, planningIssue, planningStep
        case planningBackShort, planningArea, planningEnd
        case planningVia, planningAreaShort, planningEndShort
        case planningViaShort, planningClear, planningSpin
        case planningBasic, planningSolution, planningIndex
        case planningIndexShort, planningModified, planningEditedTitle
        case planningCycle, planningNoSolution, planningBank
        case planningOutside, planningAdvanced, planningNeedsSpin
        case planningRolePocket, planningPocketMissing, planningLockedValue
        case planningLocked, planningFirst, planningNext
        case planningUsedFirst, planningUsedNext, planningUsedLater
        case planningCue, planningCannotShoot, planningNoPlan
        case planningClearedLater, planningCleared, planningSolving
        case planningNoFirstRoute, planningNoRoute, planningNoBank
        case planningPrediction, planningReverted, planningReplay
        case planningReplayDone, planningReplayAfter, planningShooting
        case planningFollow, planningChanged, planningScratch
        case planningPlaceCue, planningReady, planningDefaultArea
        case planningLastBall, planningNoArea, planningFinishSetup
        case planningTarget, planningPocket, planningAuto
        case planningRect, planningCircle, planningEndHint
        case planningViaHint, planningIntro, planningSelectBall
        case planningSelectPocket, planningDraw, planningMarkEnd
        case planningMarkVia, planningPlan, planningPlanHelp
        case planningSetup, planningSetupHelp, planningUndo
        case planningUndoHelp, planningSolutions, planningSolutionsHelp
        case planningSet, planningSetHelp, planningTools
        case planningAreaHelp, planningEndHelp, planningViaHelp
        case planningMoveHelp, planningAdjust, planningAdjustHelp
        case planningNoCloseup
        case sceneQuizGeneration, sceneQuizAdjust, sceneQuizLimit
        case sceneQuizPrepare, sceneQuizCoverage, sceneQuizResampled
        case sceneQuizTarget, sceneQuizReference, sceneQuizPalette
        case sceneQuizStage, sceneQuizAid, sceneQuizOn
        case sceneQuizOff, sceneQuizNext, sceneQuizSummary
        case sceneQuizRate, sceneQuizAnswer, sceneQuizIndependent
        case sceneQuizAssisted, sceneQuizResult, sceneQuizPocket
        case sceneQuizPocketInput, sceneQuizNumber, sceneAimRepeat
        case sceneAimGrade, sceneAimRating, sceneAimHint
        case sceneAimError, sceneAimLeft, sceneAimRight
        case sceneAimThin, sceneAimThick, sceneAimBack
        case sceneAimWrongSide, sceneAimOff, theoryT01Heading
        case theoryT01Lead, theoryT01Caption, theoryT01InRange
        case theoryT01OutOfRange, theoryT01Why, theoryT01Friction
        case theoryT01Legend, theoryT01Curve, theoryT01Range
        case theoryT01Overlap, theoryT01TurnColumn, theoryT01Quarter
        case theoryT01CutQuarter, theoryT01NearLimit, theoryT01NearHalf
        case theoryT01CutPeak, theoryT01Peak, theoryT01Half
        case theoryT01TurnHalf, theoryT01ThreeQuarters, theoryT01CutThreeQuarters
        case theoryT01Model, theoryT01VectorTitle, theoryT01Vector
        case theoryOnTable, theoryT01CheckRoll, theoryT01CheckRollDetail
        case theoryT01GaugeHit, theoryT01GaugeHitDetail, theoryT01Gesture
        case theoryT01GestureDetail, theoryT01Speed, theoryT01SpeedDetail
        case theoryT01Hanger, theoryT01HangerDetail, theoryT01HangerColumn
        case theoryT01HangerRail, theoryT01HangerRailResult, theoryT01HangerAcross
        case theoryT01HangerAcrossResult, theoryT01HangerLimit, theoryRuleScope
        case theoryT01Limits, theoryT01Exceptions, theoryT01Extreme
        case theoryT01Spin, theoryT01Sidespin, theoryT01FullHit
        case theoryT01MistakeStop, theoryT01ExplainStop, theoryT01MistakeInstant
        case theoryT01ExplainInstant, theoryT01TurnTag, theoryT01RollTag
        case theoryObjectTag, theoryT02Heading, theoryT02Lead
        case theoryT02Caption, theoryT02Default, theoryT02Adjusted
        case theoryT02Why, theoryT02Mechanics, theoryT02Legend
        case theoryT02Stun, theoryT02Roll, theoryT02How
        case theoryT02Timing, theoryT02Adjustments, theoryT02Close
        case theoryT02CloseDetail, theoryT02Far, theoryT02FarDetail
        case theoryT02Change, theoryT02ChangeDetail, theoryT02Practice
        case theoryT02FindLine, theoryT02FindLineDetail, theoryT02Match
        case theoryT02MatchDetail, theoryT02Margin, theoryT02MarginDetail
        case theoryT02Limits, theoryT02Exceptions, theoryT02FullHit
        case theoryT02Draw, theoryT02Follow, theoryT02Side
        case theoryT02MistakeStop, theoryT02ExplainStop, theoryT02MistakeDistance
        case theoryT02ExplainDistance, theoryT02MistakeStart, theoryT02ExplainStart
        case theoryTangentTag, theoryT01TurnValue, theoryT01RollPath
        case theoryT02RightAngle, theoryT02Tangent
        case formationProgressRead, formationProgressMismatch, formationUnsupportedVersion
        case formationInvalidArchive, formationMissingSync, formationInvalidSync
        case formationInvalidPending, formationChangedElsewhere, formationDeletedElsewhere
        case formationBothVersions, formationRetryDelete, formationNameLimit
        case formationLegacyLimit, formationGuideLimit, formationDataLimit
        case kickAimCushionFirst
        case formationCopyName, profileUnnamedAccount
        case historyMadeValue, historyScored, historyFirstShotMean
        case historyNotScored, historyFirstAnswerMean
        case historySkipped, historyValid
        case historyLegacyDifficulty, historySafetyMean, historySuccessful
        case historyPlayedCount, historyRateValue
        case toleranceTopLeft, toleranceTopRight, toleranceBottomLeft
        case toleranceBottomRight, toleranceTop, toleranceBottom
        case toleranceLeft, toleranceRight, separationQuestionAverageLabel
        case planDetailOpening
        case formationLimit, formationRange, formationUnique
        case formationNeedName, formationNeedBalls, formationOutside
        case formationInvalidLines, formationCheckNumbers, formationRead
        case formationReloadFirst, formationWrite, formationCopyFirst
        case formationOpen, formationLocal, formationSyncFailed
        case formationPending, formationSynced, extractShort
        case extractPick, extractAlign, extractMark
        case extractReview, extractStep, extractProgress
        case extractSaveAs, extractName, extractChoose
        case extractIntro, extractLoading, extractCorners
        case extractChange, extractNext, extractNear
        case extractLong, extractShortRail, extractTL
        case extractTR, extractBR, extractBL
        case extractMarkHelp, extractPending, extractMarked
        case extractEdit, extractSelected, extractSelectedCue
        case extractTotal, extractRemove, extractUse
        case extractRedo, extractNeedCue, extractNeedObject
        case extractFailed, extractSaved, extractUnreadable
        case extractLoadError, extractOnTable, extractCueOnTable
        case solverRestore, solverShowSolve, solverShowFree
        case solverAuto, solverAll, solverRailCount
        case solverScratch, solverBankMiss, solverKickMiss
        case solverBankNearCount, solverBankNear, solverBankNoCount
        case solverBankNoPocket, solverKickNoCount, solverKickNoRoute
        case solverMissWheel, solverMissDrag, solverContact
        case solverContactNamed, solverBankInfo, solverKickInfo
        case solverAbout, solverBankAbout, solverBankPath
        case solverBankPathHelp, solverAim, solverAimHelp
        case solverUse, solverBankUse, solverObstacles
        case solverBankObstacles, solverPhysics, solverBankPhysics
        case solverBankFree, solverRanking, solverBankRanking
        case solverKickAbout, solverMirror, solverMirrorHelp
        case solverKickUse, solverKickObstacles, solverKickFree
        case solverPhysicsSpeed, solverKickPhysics, solverKickRanking
        case formationBuiltIn, formationFour, formationL
        case formationOne, formationMany, formationActions
        case formationCopyMine, formationTemplates, formationReload
        case formationEmpty, formationEditFirst, formationDuplicate
        case formationRename, formationManage, formationCreate
        case formationRenameTitle, formationDelete, formationDeleteBody
        case formationIncomplete, formationLeaveUnsaved, formationNotSaved
        case formationSaveBack, formationDiscard, formationKeepEditing
        case formationClearAll, formationResetQuestion, formationSaveBoard
        case formationTemplate, formationBackToSetup, formationAdopt
        case formationSaveCopy, formationFinish, formationTools
        case formationLineTool, formationClearGuide, formationConfirm
        case formationShortLine, formationShortDistance, formationShortAngle
        case formationDistanceCM, formationAngleDeg, formationBallCount
        case formationGapCM, formationLengthCM, formationClear
        case formationSortTitle, formationOriginal, formationSortHint
        case formationDeleteBall, formationDeleteLine, formationSavedCopy
        case formationCheckLayout, formationSwap, formationPlaceInside
        case formationLineOverlap, formationLineStart, formationLineEnd
        case formationPointOne, formationPointTwo, formationVertex
        case formationPointThree, formationConnected, formationFull
        case formationShortSegment, formationOverlapLine, formationOverlap
        case formationTooClose, formationRemoveOverlap, formationGuideStart
        case formationGuideDrag, formationGuideEnd, formationGuideSnap
        case formationUntitled, formationLeftRight, formationRightLeft
        case ghostRadius, ghostQuestions, ghostMean
        case ghostRightCut, ghostLeftCut, ghostRightGuide
        case ghostLeftGuide, ghostCurrentOffset, ghostSubmit
        case ghostError, ghostCompare, ghostTooThin
        case ghostTooFull
        case feelPractice, feelWhat, feelAsk
        case feelRecall, feelBuild, feelAdjust
        case feelEffects, feelSpeed, feelHow
        case feelConditions, feelRecognize, feelAnchor
        case feelStart, feelCompare, feelThin
        case feelRoutine, feelRepeat, feelRepeatBody
        case feelCheck, feelCheckBody, feelTrust
        case feelTrustBody, feelVary, feelVaryBody
        case feelMix, feelMixBody, feelApp
        case feelClose, feelViews, feelAbove
        case feelStance, feelPerspective, adjustIntro
        case adjustSources, adjustReference, adjustControlsGuide
        case adjustCompare, adjustCompareBody, adjustPocket
        case adjustThrow, adjustFrictionBody, adjustKinds
        case adjustConditions, adjustBasics, adjustTipTitle
        case adjustTipInput, adjustTipReadout, adjustTipState
        case adjustChart, adjustSpinTitle, adjustSquirtBody
        case adjustSwerveBody, adjustCombined, adjustSpinLink
        case adjustSolverTitle, adjustShotA, adjustShotB
        case adjustSolverBody, adjustChecklist, adjustAimLink
        case adjustMethodsLink, adjustSpinDetail, adjustPractice
        case adjustSolverCTA, adjustDrill, adjustDrillDetail
        case aimContactTag, adjustIdeal, adjustActual
        case adjustFriction, adjustBase, adjustNearCenter
        case adjustRealPath, adjustLive, adjustHeight
        case adjustSide, adjustNone, adjustInfeasible
        case adjustThrowAngle, adjustSpeed, adjustThin
        case adjustFull, adjustBias, adjustSquirt
        case adjustNegative, adjustPositive, adjustNoSquirt
        case adjustDrift, adjustStraight, adjustBendLeft
        case adjustBendRight, adjustLight, adjustLightEffect
        case adjustLightNote, adjustCutEffect, adjustCutNote
        case adjustHighEffect, adjustHighNote, adjustLowEffect
        case adjustLowNote, adjustLeftEffect, adjustLeftNote
        case adjustInitial, adjustInitialEffect, adjustInitialNote
        case adjustCurve, adjustCurveEffect, adjustCurveNote
        case adjustEnlarge, adjustThinner, adjustFuller
        case adjustTag, adjustPracticeGuide, atlasCutShort
        case atlasHeightLegend, atlasSideLegend, atlasKeepOne
        case atlasHidePath, atlasShowPath, atlasComputing
        case atlasPlaceBalls, atlasIncomplete, atlasHighSpeed
        case atlasMinSpeed
        case theoryT03Heading, theoryT03Lead, theoryT03Caption
        case theoryT03Default, theoryT03Adjusted, theoryT03Why
        case theoryT03Geometry, theoryT03Legend, theoryT03Mechanics
        case theoryT03Baselines, theoryT03References, theoryT03Compare
        case theoryT03SpinColumn, theoryT03PathColumn, theoryT03Stun
        case theoryT03StunSpin, theoryT03StunPath, theoryT03Roll
        case theoryT03RollSpin, theoryT03RollPath, theoryT03Backspin
        case theoryT03DrawSpin, theoryT03DrawPath, theoryT03Schematic
        case theoryT03Sliding, theoryT03Early, theoryT03Curve
        case theoryT03Check, theoryT03Find, theoryT03Ghost
        case theoryT03Cue, theoryT03CueDetail, theoryT03Fingers
        case theoryT03FingersDetail, theoryT03GestureDetail, theoryT03Position
        case theoryT03NextLine, theoryT03Zone, theoryT03FullHit
        case theoryT03Distinctions, theoryT03Finish, theoryT03Cut
        case theoryT03MistakeFinish, theoryT03ExplainFinish, theoryT03MistakeHigh
        case theoryT03ExplainHigh, theoryT03MistakeLine, theoryT03ExplainLine
        case theoryT03Centers, theoryT09Heading, theoryT09Lead
        case theoryT09Caption, theoryT09Effects, theoryT09Phases
        case theoryT09Combine, theoryT09Distance, theoryT09Technique
        case theoryT09Stroke, theoryT09Experiment, theoryT09Equipment
        case theoryT09Shaft, theoryT09Order, theoryT09Amount
        case theoryT09When, theoryT09None, theoryT09NoneDetail
        case theoryT09Little, theoryT09LittleDetail, theoryT09More
        case theoryT09MoreDetail, theoryT09Far, theoryT09FarDetail
        case theoryT09OrderScope, theoryT09Choose, theoryT09CheckRoute
        case theoryT09CheckRouteDetail, theoryT09Vertical, theoryT09VerticalDetail
        case theoryT09Purpose, theoryT09PurposeDetail, theoryT09Long
        case theoryT09LongDetail, theoryT09Questions, theoryT09What
        case theoryT09Less, theoryT09Tried, theoryT09Combined
        case theoryT09Useful, theoryT09Reliable, theoryT09Elevation
        case theoryT09MistakeHabit, theoryT09ExplainHabit, theoryT09MistakeWrist
        case theoryT09ExplainWrist, theoryT09MistakePro, theoryT09ExplainPro
        case theoryT09Squirt, theoryT09SquirtDetail, theoryT09Swerve
        case theoryT09SwerveDetail, theoryT09Throw, theoryT09ThrowDetail
        case theoryT09Stages, theoryT09Result, theoryT09EffectsAX
        case theoryT09RankZero, theoryT09First, theoryT09RankOne
        case theoryT09Test, theoryT09RankTwo, theoryT09Adjust
        case theoryT09RankThree, theoryT09Train, theoryT09OrderAX
        case learnSpinControl, learnSpinHeading, learnSpinLead
        case learnSpinIntroNote, learnSpinTangent, learnSpinTangentLead
        case learnSpinState, learnSpinReference, learnSpinStun
        case learnSpinFollow, learnSpinDraw, learnSpinGuideNote
        case learnSpinTerms, learnSpinStunTerm, learnSpinRollTerm
        case learnTopspin, learnSpinTopTerm, learnSpinBackTerm
        case learnSpinTransition, learnSpinAimNote, learnSpinTip
        case learnSpinTipLead, learnSpinTipVertical, learnSpinTipSide
        case learnSpinTipNote, learnSpinLimit, learnSpinMinimum
        case learnSpinOffset, learnSpinLimitNote, learnSpinRail
        case learnSpinRailLead, learnSpinRunning, learnSpinReverse
        case learnSpinSideSense, learnSpinRailNote, learnSpinAtlasOpen
        case learnSpinAtlasDetail, learnSpinAdjust, learnSpinAdjustDetail
        case learnSpinCorrectionDetail, learnSpinSquirt, learnSpinSquirtDetail
        case learnSpinChartDetail, learnSpinAimDetail, learnSpinHigh
        case learnSpinLow, learnSpinLeft, learnSpinRight
        case learnSpinCircle, learnSpinRadius, learnSpinInside
        case learnSpinOutside, learnSpinIncoming, learnSpinPlain
        case learnSpinOpens, learnSpinCloses, learnSpinStunTag
        case learnSpinFollowTag, learnSpinDrawTag, theoryT03CentersAX
        case theoryT03RightAngle, learnSpinStunPath, learnSpinFollowPath
        case learnSpinDrawPath, learnSpinWider, learnSpinNarrower
        case learnSpinRailEntry, learnSpinRailNoSide
        case chartControls, chartCompare, chartGuide
        case chartRatio, chartPocket, chartAim
        case chartOffset, chartDiameter, chartSize
        case chartEstimate, chartEstimateGuide, chartError
        case chartErrorGuide, chartDistance, chartEstimateNote
        case chartAimLine, chartCenters, chartTable
        case chartPercentage, chartName, chartCurve
        case chartCurveNote, aimCheck, aimTerms
        case aimIntro, aimContactGuide, aimWhy
        case aimTop, aimPerspective, aimRelationship
        case aimDefinition, aimDefinitionBody, aimDerive
        case aimDeriveBody, aimTriangle, aimTriangleOne
        case aimTriangleTwo, aimTriangleThree, aimTriangleSide
        case aimFormula, aimFormulaBody, aimQuick
        case aimHalfExample, aimDerived, aimContactFormula
        case aimContactHalf, aimGhostMethod, aimPocketStep
        case aimPocketStepBody, aimGhostStep, aimGhostStepBody
        case aimStrokeStep, aimStrokeStepBody, aimFullness
        case aimOverlap, aimCenterG, aimCenterT
        case aimCenterF, aimCueDefinition, aimTargetDefinition
        case aimGhostDefinition, aimLineDefinition, aimPocketDefinition
        case aimPointDefinition, aimTouchDefinition, aimVariableD
        case aimVariableR, aimVariableCut, aimVariableRatio
        case aimStep, aimTouchTitle
        case methodGuide, methodIntro, methodIntroDetail
        case methodScope, methodLegend, methodOverlapTitle
        case methodOverlapDetail, methodOverlapNote, methodCurrent
        case methodChartDetail, methodCorrectionDetail, methodPrincipleDetail
        case methodTubeTitle, methodTubeOne, methodTubeTwo
        case methodTubeThree, methodTubeNote, methodLocal
        case methodLocalDetail, methodTrial, methodTrialNote
        case methodContactQ, methodPocketTag, methodTrialTag
        case methodContactTitle, methodReplay, methodContactOne
        case methodContactTwo, methodContactThree, methodContactNote
        case methodContactCaution, methodMeet, methodWrong
        case methodParallelTitle, methodParallelOne, methodParallelTwo
        case methodParallelThree, methodParallelNote, methodVariant
        case methodVariantNote, methodSymmetry, methodPoints
        case methodAimParallel, methodGhostG, methodCenterParallel
        case methodPaths, methodPointsTitle, methodLines
        case methodPathsBody, methodPointsBody, methodLinesBody
        case methodTheta, methodPhi, methodQ
        case methodPt, methodPc, methodG
        case methodC, methodTube, methodR
        case methodCurrentCut, methodThickOverlap, methodTooFull
        case methodTangent, methodThin, methodSeparation
        case methodWrongAngle, methodNamedOverlap, methodOtherOverlap
        case theoryT08Lead, theoryT08Detail, theoryT08Caption
        case theoryT08Why, theoryT08Pocket, theoryT08ZoneNote
        case theoryT08Checklist, theoryT08Goal, theoryT08Questions
        case theoryT08PotQ, theoryT08PotA, theoryT08ShapeQ
        case theoryT08ShapeA, theoryT08CostQ, theoryT08CostA
        case theoryT08Hooked, theoryT08HookedNote, theoryT08Compare
        case theoryT08Evidence, theoryT08Watch, theoryT08Measure
        case theoryT08Use, theoryT08Pot, theoryT08Similar
        case theoryT08Record, theoryT08All, theoryT08Position
        case theoryT08Leave, theoryT08Area, theoryT08Both
        case theoryT08Cost, theoryT08Opponent, theoryT08Replay
        case theoryT08Ability, theoryT08Other, theoryT08Alternatives
        case theoryT08Outcomes, theoryT08Value, theoryT08Threshold
        case theoryT08End, theoryT08EndNote, theoryT08CostTitle
        case theoryT08CostBody, theoryT08Eight, theoryT08EightNote
        case theoryT08Resources, theoryT08Factors, theoryT08FactorsBody
        case theoryT08Games, theoryT08Numbers, theoryT08WrongFinal
        case theoryT08RightFinal, theoryT08WrongPerfect, theoryT08RightPerfect
        case theoryT08WrongSafe, theoryT08RightSafe, theoryT08Q1
        case theoryT08Q2, theoryT08Q3, theoryT08Next
        case theoryT08Review, theoryT08Attack, theoryT08CompareNode
        case theoryT08Blocked, theoryT08FlowAX, theoryT08Good
        case theoryT08More, theoryT08High, theoryT08Low
        case theoryT08Axis, theoryT08ZoneAX
        case theoryT10Lead, theoryT10Detail, theoryT10Caption
        case theoryT10Why, theoryT10Purpose, theoryT10FactorsAX
        case theoryT10Links, theoryT10How, theoryT10Separate
        case theoryT10DistanceBody, theoryT10Rail, theoryT10RailBody
        case theoryT10Block, theoryT10BlockBody, theoryT10Shadow
        case theoryT10ShadowBody, theoryT10Simplify, theoryT10StepsAX
        case theoryT10Resources, theoryT10ResourcesBody, theoryT10Combine
        case theoryT10CombineBody, theoryT10Pair, theoryT10PairBody
        case theoryT10Single, theoryT10SingleBody, theoryT10Priority
        case theoryT10PriorityBody, theoryT10Gain, theoryT10Check
        case theoryT10One, theoryT10OneGain, theoryT10OneCheck
        case theoryT10Two, theoryT10TwoGain, theoryT10TwoCheck
        case theoryT10Three, theoryT10ThreeGain, theoryT10ThreeCheck
        case theoryT10Before, theoryT10FarQ, theoryT10FarA
        case theoryT10RailQ, theoryT10RailA, theoryT10BlockQ
        case theoryT10BlockA, theoryT10AimQ, theoryT10AimA
        case theoryT10MissQ, theoryT10MissA, theoryT10AreaQ
        case theoryT10AreaA, theoryT10Execute, theoryT10When
        case theoryT10WhenBody, theoryT10Early, theoryT10Rules
        case theoryT10Opponent, theoryT10WrongHide, theoryT10RightHide
        case theoryT10WrongBoth, theoryT10RightBoth, theoryT10WrongRail
        case theoryT10RightRail, theoryT10WrongFirst, theoryT10RightFirst
        case theoryT10Distance, theoryT10DistanceTag, theoryT10Rails
        case theoryT10RailsTag, theoryT10Blockers, theoryT10BlockTag
        case theoryT10FigureTitle, theoryT10FigureNote, theoryT10All
        case theoryT10AllTag, theoryT10TwoRung, theoryT10PairTag
        case theoryT10OneRung, theoryT10OneTag, theoryT10LadderTitle
        case theoryT05Heading, theoryT05Lead, theoryT05Caption
        case theoryT05Why, theoryT05WhyDetail, theoryT05ChainAX
        case theoryT05DirectionNote, theoryT05SaveOptions, theoryT05ThreeShots
        case theoryT05Steps, theoryT05LastStep, theoryT05LastDetail
        case theoryT05ZoneStep, theoryT05ZoneDetail, theoryT05KeyStep
        case theoryT05KeyDetail, theoryT05BeforeStep, theoryT05BeforeDetail
        case theoryT05NowStep, theoryT05NowDetail, theoryT05Review
        case theoryT05ReviewDetail, theoryT05Commit, theoryT05Scope
        case theoryT05Few, theoryT05Start, theoryT05Middle
        case theoryT05Priority, theoryT05Opening, theoryT05Safety
        case theoryT05LastTwo, theoryT05EasyWrong, theoryT05EasyRight
        case theoryT05OrderWrong, theoryT05OrderRight, theoryT05ForceWrong
        case theoryT05ForceRight, theoryT05FinalBall, theoryT05PickZone
        case theoryT05KeyBall, theoryT05SendCue, theoryT05Previous
        case theoryT05StepBack, theoryT05Current, theoryT05Connect
        case theoryT05Direction, theoryT05Recheck, theoryT06Heading
        case theoryT06Lead, theoryT06Caption, theoryT06Why
        case theoryT06WhyDetail, theoryT06LayerAX, theoryT06DirectionNote
        case theoryT06Review, theoryT06Questions, theoryT06Compare
        case theoryT06Reach, theoryT06ReachDetail, theoryT06Angle
        case theoryT06AngleDetail, theoryT06Margin, theoryT06MarginDetail
        case theoryT06Risk, theoryT06RiskDetail, theoryT06Before
        case theoryT06Repeat, theoryT06Stop, theoryT06Hanger
        case theoryT06HangerDetail, theoryT06Keep, theoryT06Caution
        case theoryT06Approach, theoryT06ApproachGood, theoryT06ApproachRisk
        case theoryT06Route, theoryT06RouteGood, theoryT06RouteRisk
        case theoryT06Next, theoryT06NextGood, theoryT06NextRisk
        case theoryT06Half, theoryT06When, theoryT06ScopeOrder
        case theoryT06Reassess, theoryT06NoKey, theoryT06Special
        case theoryT06SpecialDetail, theoryT06EasyWrong, theoryT06EasyRight
        case theoryT06PairWrong, theoryT06PairRight, theoryT06StickWrong
        case theoryT06StickRight, theoryT06LastDetail, theoryT06KeyDetail
        case theoryT06PreviousDetail, theoryT06Layers, theoryT07Heading
        case theoryT07Lead, theoryT07Caption, theoryT07Why
        case theoryT07WhyDetail, theoryT07PhaseAX, theoryT07Insurance
        case theoryT07Outcomes, theoryT07Steps, theoryT07Identify
        case theoryT07IdentifyDetail, theoryT07Pair, theoryT07PairDetail
        case theoryT07Timing, theoryT07TimingDetail, theoryT07Priority
        case theoryT07PriorityDetail, theoryT07Checks, theoryT07Leave
        case theoryT07LeaveDetail, theoryT07Late, theoryT07LateDetail
        case theoryT07Both, theoryT07BothDetail, theoryT07Spread
        case theoryT07SpreadDetail, theoryT07Scope, theoryT07Change
        case theoryT07NoBackup, theoryT07Defend, theoryT07Intent
        case theoryT07IgnoreWrong, theoryT07IgnoreRight, theoryT07LastWrong
        case theoryT07LastRight, theoryT07HardWrong, theoryT07HardRight
        case theoryT07PhaseOne, theoryT07PhaseOneDetail, theoryT07PhaseTwo
        case theoryT07PhaseTwoDetail, theoryT07PhaseThree, theoryT07PhaseThreeDetail
        case theoryT07Warning
        case flowSurvey, flowAssess, flowPlay
        case flowReview, flowSeconds, flowSafe
        case flowCommit, refNineScale, flowLead
        case flowIntro, flowScope, flowBefore
        case flowBeforeBody, flowDiagramAX, flowBranch
        case flowLoop, flowSurveyTitle, flowSurveyBody
        case flowView, flowViewDetail, flowCount
        case flowCountDetail, flowMarkClusters, flowMarkDetail
        case flowDifficult, flowDifficultDetail, flowHangers
        case flowHangerDetail, flowTakeaway, flowSurveyResult
        case flowPlanTitle, flowPlanBody, flowHorizon
        case flowHorizonDetail, flowOrder, flowOrderDetail
        case flowTarget, flowTargetDetail, flowPlanResult
        case flowIncomplete, flowInsurance, flowAssessTitle
        case flowAssessBody, flowCost, flowBlocked
        case flowBlockedNote, flowPriority, flowCompare
        case flowAvoid, flowMiddle, flowNext
        case flowProblem, flowEasy, flowFinish
        case flowProtect, flowMissLeave, flowOdds
        case flowGap, flowAvailable, flowSafetyOptions
        case flowRatio, flowPressure, flowKnown
        case flowControl, flowConfidence, flowThreshold
        case flowAssessResult, flowPlayTitle, flowPlayBody
        case flowCheckLine, flowCheckLineBody, flowSetSpeed
        case flowSetSpeedBody, flowChooseSpin, flowChooseSpinBody
        case flowOrderNote, flowGoals, flowRoutine
        case flowRoutineDetail, flowPlayResult, flowReviewTitle
        case flowReviewBody, flowAction, flowUsable
        case flowContinue, flowAngleChanged, flowAdjust
        case flowRouteChanged, flowRestart, flowChange
        case flowDiagnose, flowReviewResult, flowTime
        case flowTimeAX, flowExampleA, flowExampleB
        case flowExampleC, flowTotal, flowTimeNote
        case flowWhen, flowBallInHand, flowReturn
        case flowSkipped, flowEffect, flowSkipScan
        case flowSkipScanNote, flowSkipPlan, flowSkipPlanNote
        case flowSkipRisk, flowSkipRiskNote, flowSkipShot
        case flowSkipShotNote, flowSkipReview, flowSkipReviewNote
        case flowSkippedNote, flowRush, flowRushFix
        case flowLate, flowLateFix, flowAttack
        case flowAttackFix, flowStick, flowStickFix
        case flowFigScan, flowFigLook, flowFigPlan
        case flowFigThink, flowFigRisk, flowFigChoose
        case flowFigPlay, flowFigStroke, flowFigReview
        case flowFigLearn, flowFigFooter, flowFigTime
        case flowFigPace, refLead, refIntro
        case refScope, refFlow, refScan
        case refPlan, refAssess, refPlay
        case refReview, refDiagramAX, refPair
        case refZone, refHanger, refSpin
        case refLevel, refControl, refOne
        case refOneGoal, refOneTip, refSoft
        case refSoftGoal, refSoftTip, refMedium
        case refMediumGoal, refMediumTip, refFirm
        case refFirmGoal, refFirmTip, refNine
        case refNineGoal, refNineTip, refSpeedRules
        case refStop, refRail, refSide
        case refSafety, refHow, refDistance
        case refDistanceNote, refUseRail, refUseRailNote
        case refBlock, refBlockNote, refTradeoff
        case refSituations, refFocus, refCluster
        case refClusterNote, refChoices, refChoicesNote
        case refFinish, refFinishNote, refObstacle
        case refObstacleNote, refUncertain, refUncertainNote
        case refDecided, refDecidedNote, refInHand
        case refInHandNote, refNear, refNearNote
        case refCurve, refNumbers, refMeaning
        case refThirty, refThirtyNote, refMaxNote
        case refStunNote, refWeights, refWeightsNote
        case refThree, refThreeNote, refNineScaleNote
        case refQuestions, refQuestionsNote, refFactors
        case refFactorsNote, refSpinSteps, refSpinStepsNote
        case refFive, refFiveNote, refReminders
        case refSpinFirst, refConnect, refKey
        case refBreakout, refCompare, refAdjust
        case refOpponent, refUpdate, refForce
        case refForceFix, refHabit, refHabitFix
        case refLastOpen, refLastOpenFix, refEasyKey
        case refEasyKeyFix, refFigScan, refFigPlan
        case refFigKey, refFigRisk, refFigQuestions
        case refFigExecution, refFigReview, refFigBack
        case refFigTitle, refFigFoot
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
        case historyScoreFailed, historyScoresChanged, historyDeleteFailed, historyShotsMade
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
        case trainingAccessTitle, trainingOwnerRestart, trainingOwnerSave, trainingNotLoaded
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
        case videoShotAndPosition, videoNoRoute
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
                    report("\(path)/\(name): blank or invalid display text")
                    continue
                }
                guard markers(value) == markers(Self.simplified.text(key)) else {
                    report("\(path)/\(name): invalid placeholders")
                    continue
                }
                if key == .quizResult {
                    // quizResultText replaces the number and its degree sign as one bold run.
                    // Translation tools can insert a nonbreaking space before the unit.
                    let card = value.replacing(#/(\{(?:guess|actual)\})\p{Zs}+°/#) {
                        String($0.1) + "°"
                    }
                    guard card.contains("{guess}°"), card.contains("{actual}°") else {
                        report("\(path)/\(name): invalid angle units")
                        continue
                    }
                    valid[name] = card
                } else {
                    valid[name] = value
                }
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
        case .shareTitle: return "分享训练"
        case .shareBackground: return "背景"
        case .shareFont: return "字体"
        case .shareOptions: return "选项"
        case .shareHideRate: return "隐藏成功率"
        case .shareFriend: return "微信好友"
        case .shareTimeline: return "朋友圈"
        case .sharePhotos: return "保存相册"
        case .shareProcessing: return "处理中"
        case .shareNotice: return "分享提示"
        case .sharePhotoDenied: return "未获得相册权限，请在系统设置中允许 {app} 写入照片"
        case .sharePhotoRestricted: return "相册访问受限，无法保存分享卡。"
        case .sharePhotoFailed: return "保存到相册失败，请稍后重试"
        case .shareCharcoal: return "炭灰"
        case .shareMonochrome: return "黑白"
        case .shareNightBlue: return "暗夜蓝"
        case .shareDeepPurple: return "深紫"
        case .shareRounded: return "圆角字体"
        case .shareOverview: return "成绩概览"
        case .shareBestSet: return "最佳一组"
        case .shareSpread: return "组间波动"
        case .shareHiddenOne: return "还有 {count} 项未展示"
        case .shareHiddenMany: return "还有 {count} 项未展示"
        case .shareFoldedOne: return "+{count} 组"
        case .shareFoldedMany: return "+{count} 组"
        case .shareTagline: return "台球训练记录 App"
        case .shareScan: return "扫码了解 CuePhys"
        case .shareWeChatMissing: return "未安装微信，可先保存图片到相册"
        case .shareWeChatUnavailable: return "暂时无法打开微信，请稍后重试或保存图片"
        case .shareWeChatBusy: return "微信操作正在进行，请返回后重试"
        case .shareInvalidImage: return "无法生成分享图，请稍后重试"
        case .shareLargeImage: return "分享图片过大，请先保存到相册"
        case .shareWeChatUnconfirmed: return "未能确认微信操作结果，请在微信中查看，也可以重新尝试"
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
        case .loginBenefits: return "账号资料存储在中国大陆。登录后可选择同步训练数据，也可购买或恢复会员。"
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
        case .ageNotice: return "未满 14 周岁仅可使用游客模式，暂不支持登录、云同步及购买。"
        case .ageBandConfirm: return "确认年龄范围"
        case .ageBandEdit: return "返回修改"
        case .ageAccept: return "确认"
        case .guestExit: return "退出游客模式"
        case .guestContinue: return "继续使用"
        case .ageCorrection: return "年龄信息有误"
        case .ageCorrectionHelp: return "如年龄填写有误，请联系支持。无需发送身份证件或训练记录。"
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
        case .loginFailed: return "登录失败，请重新尝试。"
        case .accountLinkFailed: return "绑定失败，请重新尝试。"
        case .accountLinkConflict: return "此登录方式已有绑定。请使用原登录方式，两个账号的训练记录都会保留。"
        case .accountSignInAgain: return "请重新登录后再试。"
        case .accountOffline: return "当前未联网，请连接网络后重试。"
        case .accountTimeout: return "请求超时，请重试。"
        case .accountConnectionFailed: return "网络连接失败，请检查网络后重试"
        case .accountServiceUnavailable: return "账号服务暂不可用，请稍后重试。"
        case .accountWeChatUnavailable: return "微信登录暂不可用"
        case .accountWeChatInstall: return "请先安装微信，再回来授权"
        case .accountWeChatBusy: return "微信授权正在进行"
        case .accountWeChatTimeout: return "微信授权已超时，请重新尝试"
        case .accountWeChatDenied: return "微信未授权，请重新尝试"
        case .accountNoWeChat: return "未安装微信"
        case .accountAppleTip: return "建议绑定 Apple。这样即使无法使用微信，你也能登录原账号，查看训练记录、使用会员权益。"
        case .accountDelete: return "注销账号"
        case .accountDeleting: return "正在注销…"
        case .accountDeleteConfirm: return "确认注销"
        case .accountDeleteWarning: return "账号和云端数据将永久删除，无法撤销。我们会尝试保留本机训练记录。原账号的永久会员不能在新账号上自动恢复。"
        case .accountDeleteFailed: return "注销失败"
        case .accountDeleteRetry: return "注销失败，请检查网络后重试。"
        case .accountRetry: return "重试"
        case .accountCancel: return "取消"
        case .profileEditInfo: return "修改信息"
        case .profileOpenInfo: return "个人信息，{name}"
        case .introHeader: return "{app}：台球训练"
        case .introSkip: return "跳过"
        case .introStep: return "第 {index} 页，共 {count} 页"
        case .profileCurrentSport: return "当前显示为{sport}"
        case .profileOffline: return "当前离线，可使用本机记录与有效的 Apple 购买权益"
        case .profileReconnect: return "重新连接账号"
        case .profilePro: return "Pro 已解锁"
        case .profileFree: return "普通用户"
        case .profileGuestWarning: return "游客记录保存在本机。登录后可自行选择是否开启云同步。"
        case .profileUnlock: return "解锁 {app} Pro"
        case .profilePromo: return "让你的训练更高效"
        case .profileMore: return "了解更多"
        case .profileFavorites: return "收藏"
        case .profileGoals: return "训练目标"
        case .profileWeeklyOne: return "每周 {count} 天"
        case .profileWeeklyMany: return "每周 {count} 天"
        case .profileBenefits: return "Pro 权益"
        case .profileManage: return "订阅管理"
        case .profileLifetime: return "永久会员"
        case .profileUpgrade: return "升级 Pro"
        case .profileAbout: return "关于与反馈"
        case .profileSignOut: return "退出登录"
        case .profileGuestLocal: return "当前已是游客模式，训练记录仅保存在本机"
        case .profileGuestSpoken: return "游客模式，训练记录仅保存在本机"
        case .profileLocalGuest: return "游客模式"
        case .profileLocalDetails: return "查看功能限制"
        case .proPurchaseLimits: return "为什么无法购买 Pro？"
        case .proRestoreLimits: return "为什么无法恢复购买？"
        case .profileVersion: return "版本 {version}（{build}）"
        case .profileMonth: return "本月概览"
        case .profileIncludes: return "含球台训练、认知练习、模拟练习与工具使用"
        case .profileDays: return "练习天数"
        case .profileDuration: return "练习总时长"
        case .profileStreak: return "连续练习"
        case .profileLongest: return "本月最长连续{days}"
        case .profileDayUnit: return "天"
        case .profileDaysUnit: return "天"
        case .profileHourUnit: return "小时"
        case .profileMinuteUnit: return "分"
        case .profileHourOne: return "{count}小时"
        case .profileHourMany: return "{count}小时"
        case .profileMinuteOne: return "{count}分钟"
        case .profileMinuteMany: return "{count}分钟"
        case .profileActiveForever: return "永久有效"
        case .profileRenewalPending: return "订阅有效，续订状态待确认"
        case .profileValidUntil: return "有效至 {date}"
        case .profileRefreshSubscription: return "订阅有效，状态待刷新"
        case .profileRefreshPro: return "Pro 已解锁，状态待刷新"
        case .profileNoSubscription: return "未订阅"
        case .recordsRetry: return "训练记录暂时无法更新，轻点重试"
        case .recordsLoading: return "正在加载记录"
        case .profileDefaultPhoto: return "默认头像"
        case .profileUserPhoto: return "用户头像"
        case .profilePhotoWithGender: return "{photo}，性别{gender}"
        case .profileEightBallImage: return "黑八"
        case .profileNineBallImage: return "九球"
        case .profilePhotoLoading: return "正在加载头像"
        case .profilePhotoUploading: return "正在上传头像"
        case .profilePhotoDeleting: return "正在移除头像"
        case .profileTitle: return "个人信息"
        case .profileSummary: return "{sport} · 球龄 {years}"
        case .profileSaveFailed: return "个人资料未保存"
        case .profileRetry: return "请稍后重试"
        case .profileCheckFields: return "请检查填写的资料后重试。"
        case .profileChanged: return "当前资料已变化，请进入个人信息查看"
        case .profileNameTooLong: return "昵称最多 20 个字符"
        case .profileNameLength: return "昵称需为 1–20 个字符"
        case .profileInvalidBirthday: return "请选择有效生日"
        case .profileAccountChanged: return "账号已切换，本次修改未应用"
        case .profileNamePrompt: return "输入昵称"
        case .profileEditName: return "修改昵称"
        case .profileBasics: return "基本资料"
        case .profileGender: return "性别"
        case .profileUnset: return "未设置"
        case .profileMale: return "男"
        case .profileFemale: return "女"
        case .profilePrivate: return "不透露"
        case .profileAge: return "年龄"
        case .profileAgeValue: return "{count} 岁"
        case .profileBirthday: return "生日"
        case .profileDateOfBirth: return "出生日期"
        case .profileAgeHint: return "根据生日自动计算年龄。"
        case .profileClearBirthday: return "不填写生日"
        case .profileMainSport: return "主打球种"
        case .profileZhuifen: return "追分"
        case .profileBoth: return "两者"
        case .profileOther: return "其他"
        case .profileYears: return "球龄"
        case .profileFirstYear: return "不到 1 年"
        case .profileOneToThree: return "1–3 年"
        case .profileThreeToFive: return "3–5 年"
        case .profileFivePlus: return "5 年以上"
        case .profileLinkedAccounts: return "账号绑定"
        case .profileWeChat: return "微信"
        case .profileNotLinked: return "未绑定"
        case .profileIntroProgress: return "认识一下你 · {index} / {count}"
        case .profileIntroSport: return "你主要打哪种球？"
        case .profileIntroYears: return "你打台球多久了？"
        case .profileIntroGender: return "你的性别是？"
        case .profileIntroPrivate: return "不愿透露"
        case .profileIntroAge: return "你的年龄段是？"
        case .profileUnderFourteen: return "不满 14 岁"
        case .profileAgeRange: return "{range} 岁"
        case .profileOverFiftyFive: return "55 岁及以上"
        case .profileStart: return "开始训练"
        case .avatarLoadFailed: return "头像加载失败"
        case .avatarSaveFailed: return "头像保存失败"
        case .avatarDeleteFailed: return "头像移除失败"
        case .avatarCacheFailed: return "本机头像缓存清理失败"
        case .avatarReadFailed: return "相册读取失败"
        case .avatarReadOther: return "无法读取这张图片，请换一张重试"
        case .avatarPhotoAccess: return "请检查照片访问权限后重试。"
        case .avatarPhotoRetry: return "请重试或选择其他照片。"
        case .avatarInvalidImage: return "无法处理这张图片，请换一张重试"
        case .avatarTooLarge: return "图片太大，请选择较小的照片。"
        case .avatarWrongAccount: return "头像服务返回了不匹配的账号，本次修改未应用"
        case .avatarChoose: return "选择头像"
        case .avatarRemove: return "移除头像"
        case .avatarPreview: return "头像裁切预览"
        case .avatarZoom: return "缩放"
        case .avatarCrop: return "裁切头像"
        case .avatarUse: return "使用"
        case .syncConsentTitle: return "开启训练数据云同步？"
        case .syncConsentEnable: return "开启云同步"
        case .syncConsentDecline: return "仅保存在本机"
        case .syncConsentBody: return "开启后，本机上此账号的训练记录、成绩和自定义球形会上传到中国大陆的服务器，云端数据也会下载到本机。可随时在「我的 → 数据管理」关闭，不影响登录和 Pro 权益。"
        case .syncMergeTitle: return "合并本机游客记录？"
        case .syncMergeAccept: return "合并并同步"
        case .syncMergeDecline: return "不合并"
        case .syncMergeBody: return "合并后，游客数据会归入当前账号，训练记录、角度与瞄准成绩和自定义球形会上传到中国大陆的服务器。收藏、计划和训练安排仅保存在本机。不合并则保留在游客模式下，账号云同步仍保持开启。"
        case .syncFailureTitle: return "同步失败"
        case .syncNoticeOK: return "确定"
        case .syncInspectionFailed: return "无法检查本机训练数据，请稍后重试"
        case .syncMigrationFailed: return "本机数据迁移失败，尚未上传，请稍后重试"
        case .syncIncomplete: return "同步未完成，请重试。本机记录已保留。"
        case .deletionComplete: return "账号已注销"
        case .deletionApplePending: return "云端训练数据已删除。服务器会自动重试撤销 Apple 登录授权。"
        case .deletionAppleManual: return "CuePhys 账号已删除。请在 iPhone 设置中点你的姓名，打开「通过 Apple 登录」，若仍列有此 App，点进去停止使用。"
        case .deletionGuestRecovery: return "下次启动时，App 会自动尝试将本机训练数据恢复为游客数据。"
        case .deletionAvatarCache: return "部分本机头像缓存清理失败，请重新打开 App 后清除缓存。"
        case .syncDataManagement: return "数据管理"
        case .syncGuestHelp: return "游客记录只保存在本机。要同步训练记录，请先在「我的」登录，开启云同步，并在提示时选择合并游客记录。"
        case .syncGuestLocalOnly: return "这台设备上的游客记录仅保存在本机，以后登录也不会合并到账号。"
        case .syncCloudToggle: return "训练数据云同步"
        case .syncOffDetails: return "关闭后不再上传或下载训练数据，已保存在本机和云端的记录会保留。"
        case .syncScope: return "训练记录、角度与瞄准成绩和自定义球形会与中国大陆的服务器同步。收藏、计划和训练安排仅保存在本机。"
        case .syncNow: return "立即同步"
        case .syncBusy: return "正在同步…"
        case .syncAwaitingMerge: return "请选择是否合并游客记录，再继续同步"
        case .syncInProgress: return "正在同步训练数据和自定义球形…"
        case .syncStopped: return "同步已停止，本机记录已保留。"
        case .syncTestAccount: return "测试账号未连接云端"
        case .syncContinuing: return "本机有新记录待上传，正在继续同步…"
        case .syncUpToDate: return "同步完成，本次没有新增训练记录或成绩，自定义球形已同步。"
        case .syncAdded: return "同步完成，本次新增 {sessions}、{scores}，自定义球形已同步。"
        case .syncSessionOne: return "{count} 条训练记录"
        case .syncSessionMany: return "{count} 条训练记录"
        case .syncScoreOne: return "{count} 条成绩"
        case .syncScoreMany: return "{count} 条成绩"
        case .syncClearCache: return "清除缓存"
        case .syncClearConfirm: return "确认清除"
        case .syncClearWarning: return "将清除所有缓存数据（{size}），不会影响训练记录。"
        case .syncCacheCalculating: return "计算中…"
        case .syncDataExport: return "数据导出"
        case .syncExportSoon: return "即将推出"
        case .introSlogan: return "让每一杆，都更有把握。"
        case .introLoading: return "加载进度"
        case .introSkipTour: return "跳过介绍"
        case .introContinue: return "继续"
        case .introGetStarted: return "开始使用"
        case .introAboutYou: return "继续，认识一下你"
        case .introAim: return "瞄准"
        case .introSeparation: return "分离角"
        case .introSpin: return "加塞"
        case .introPosition: return "走位"
        case .introRunout: return "清台"
        case .introPlans: return "训练计划与记录"
        case .introAimMessage: return "看清角度，瞄准更有把握。"
        case .introSeparationMessage: return "不同杆法，母球不同走向。"
        case .introSpinMessage: return "改变打点，看懂加塞走线。"
        case .introPositionMessage: return "打进这一颗，留好下一杆。"
        case .introRunoutMessage: return "选好球序，一杆接着一杆。"
        case .introPlansMessage: return "练得有计划，进步有记录。"
        case .introAimImage: return "30度瞄准线、进球线与假想球"
        case .introSeparationImage: return "不同高低杆的分离路线"
        case .introSpinImage: return "右塞、中杆略高的击球点"
        case .introPositionImage: return "母球连续走位路线"
        case .introRunoutImage: return "同一球形的2D与3D视角，完整球库与袋口"
        case .introPlansImage: return "训练计划、详细安排和训练记录示例"
        case .introAimCaption: return "白色瞄准线从母球中心指向假想球中心。虚线标出 8 号球通往左上角袋的进球线。这一杆的切角是 30°。"
        case .introSeparationCaption: return "白线是瞄准线，黑色虚线是指向右侧中袋的进球线。上方打点从左到右由高到低，同色虚线表示母球碰球后的路线。"
        case .introPlansCaption: return "示例中，两个计划各有 3 个阶段、9 课。第 1 天练走位，约 75 分钟。热身 15 球进了 12 球，成功率 80%。"
        case .proRestore: return "恢复购买"
        case .proPurchaseState: return "购买状态"
        case .proHero: return "从看懂球路，到有方向地练习。\n进阶内容与工具，陪你把思路练成手感。"
        case .proLoading: return "正在加载会员商品…"
        case .proReload: return "重新加载"
        case .proOnce: return "一次性购买"
        case .proLoginHint: return "请先登录 CuePhys，再购买或恢复永久会员。"
        case .proCheckAccount: return "请核对购买账号"
        case .proWaiting: return "等待 Apple 确认，可恢复购买刷新"
        case .proOwned: return "已拥有 Pro 权益"
        case .proProcessing: return "正在处理…"
        case .proReloadProduct: return "重新加载会员商品"
        case .proPrice: return "解锁 Pro · {price} / 一次性"
        case .proUnavailable: return "暂时无法加载会员商品"
        case .proSimulatorSetup: return "模拟器没有返回会员商品。请检查 StoreKit 配置后重新加载。"
        case .proPayment: return "永久会员为一次性购买，确认后通过 Apple 账户付款。"
        case .proWaitHint: return "等待 Apple 确认期间无需重复购买，可通过恢复购买刷新权益。"
        case .proReselect: return "购买已取消或被拒绝，重新选择"
        case .proAccounts: return "恢复 Pro 权益需要对应的 Apple 购买记录和购买时使用的 {app} 账号。各账号分别保存训练数据。"
        case .proTerms: return "用户协议"
        case .proPrivacy: return "隐私政策"
        case .proLegalPending: return "法律文件链接待发布"
        case .proSimFree: return "当前为强制免费评审，无法在此解锁 Pro。"
        case .proSimPro: return "当前为强制 Pro 评审，无法在此切换会员状态。"
        case .proSimLogin: return "模拟器解锁 Pro 需先登录。"
        case .proLogin: return "登录"
        case .proSimOwned: return "当前已是 Pro 会员，无需模拟器解锁。"
        case .proSimLock: return "关闭模拟器 Pro"
        case .proSimUnlock: return "模拟器解锁 Pro"
        case .proPending: return "购买待批准。批准后会自动刷新权益，无需重复购买。"
        case .proConfirming: return "购买已完成，权益正在确认。请稍后刷新或恢复购买，无需重复付款。"
        case .proSwitched: return "{app} 账号已切换，请在当前账号刷新权益或恢复购买。"
        case .proFailed: return "暂时无法确认购买结果。如已确认付款，请先恢复购买，勿重复购买。"
        case .proPurchaseRestricted: return "App Store 不允许本次购买，请检查设备和账户的购买限制。"
        case .proPurchaseUnavailable: return "当前 App Store 暂不可购买此商品。"
        case .proPurchaseNetwork: return "网络异常，暂时无法确认购买结果。联网后请先恢复购买，勿重复购买。"
        case .proRestored: return "已恢复购买，Pro 功能已解锁"
        case .proMissing: return "当前 Apple 账户下未找到可恢复的购买记录。如已购买，请核对购买时使用的账户，勿重复购买。"
        case .proNetwork: return "暂时无法获取购买方案，请检查网络后重试"
        case .proTimeout: return "加载超时，请检查网络后重试"
        case .proLoadFailed: return "暂时无法加载购买方案，请稍后重试"
        case .proNoOwner: return "这笔购买没有账号归属信息，请发邮件至 contact@youbilliards.com 核对。"
        case .proOtherOwner: return "请登录购买时使用的 CuePhys 账号，再恢复永久会员。若原账号已注销，请通过「关于与反馈」联系我们，勿重复购买。"
        case .proLoginPurchase: return "请先登录后再购买 Pro"
        case .proCannotBuy: return "当前无法购买此商品，请检查已有权益"
        case .proVerification: return "购买验证失败，请稍后重试"
        case .proLoginRestore: return "请先登录后再恢复购买"
        case .proRestoreFailed: return "App Store 未能同步购买记录。请检查购买时使用的 Apple 账户，稍后重试。"
        case .proRestoreUnresolved: return "已同步购买记录，仍无法确认终身会员。请核对购买时使用的 Apple 账户，无需重复购买。"
        case .proUnlocked: return "已解锁 Pro"
        case .proLocked: return "Pro 未解锁"
        case .proStatusDetail: return "有方向地练习，有依据地回看。"
        case .proManage: return "管理订阅"
        case .proUpgrade: return "升级终身 Pro"
        case .proLifetime: return "终身买断"
        case .proAnnual: return "年度订阅"
        case .proMonthly: return "月度订阅"
        case .proMember: return "Pro 会员"
        case .proUnlockAction: return "解锁 Pro"
        case .loginAgeRequired: return "未能确认你已满 14 周岁。你可以继续本机训练。"
        case .proBenefitHeading: return "Pro 专属权益"
        case .introFilmAimTitle: return "看准这一杆"
        case .introFilmAimBody: return "顺着球杆看向 1 号球，找到通往中袋的进球线。"
        case .introFilmSeparationTitle: return "进球后，母球往哪走？"
        case .introFilmSeparationBody: return "看清碰撞的一瞬。比较母球和 3 号球各自滚动的方向。"
        case .introFilmSpinTitle: return "让母球带上侧旋"
        case .introFilmSpinBody: return "看红点怎么转，再看母球碰库后，向哪一侧弹开。"
        case .introFilmPositionTitle: return "给下一杆留好角度"
        case .introFilmPositionBody: return "打进 5 号球，让母球走两库，停到能打 9 号球的位置。"
        case .introFilmRunoutTitle: return "把两杆连起来"
        case .introFilmRunoutBody: return "打进 13 号球，再看母球停在哪里，下一杆怎么接上 14 号球。"
        case .introFilmPlansTitle: return "看见每一次进步"
        case .introFilmPlansBody: return "从基本功开始，跟着计划练。回看每组进球率，找到下一次练习的重点。"
        case .introClipPause: return "暂停"
        case .introClipPlay: return "播放"
        case .introClipReplay: return "重播"
        case .introClipFollow: return "跟拍"
        case .introClipOverhead: return "俯视"
        case .introDailyChallenge: return "每日清台"
        case .offerUnlocks: return "开通后额外解锁"
        case .offerLifetime: return "{price}  永久开通 Pro"
        case .offerNoRenewal: return "一次购买，无需续费"
        case .offerViewAll: return "查看全部权益"
        case .offerPlans: return "进阶训练计划"
        case .offerGuides: return "进阶动作精讲"
        case .offerTools: return "专属练习与工具"
        case .offerPlanUnit: return "套"
        case .offerItemUnit: return "项"
        case .offerPlanTopics: return "从远台切角到多库走位"
        case .offerLessons: return "共 {count} 节课，从远台切角到多库走位"
        case .offerGuideExamples: return "逐杆拆解强力低杆、两库走位等动作"
        case .offerToolExamples: return "拍下实战球形，算出走位路线"
        case .offerMyBenefits: return "我的训练权益"
        case .offerBenefits: return "训练权益"
        case .offerFree: return "免费版"
        case .offerRunout: return "每日清台"
        case .offerOneRack: return "每天 1 局"
        case .offerRacks: return "每天 {count} 局"
        case .offerUnlimitedRacks: return "不限局数"
        case .offerCategories: return "准度、走位、进阶"
        case .offerQuestions: return "每项每天 {count} 题"
        case .offerUnlimitedQuestions: return "不限题数"
        case .offerPosition: return "多球走位"
        case .offerHistory: return "历史记录与心得"
        case .offerDays: return "近 {count} 天"
        case .offerAllHistory: return "全部记录"
        case .offerSeparation: return "分离角图谱"
        case .offerSeparationDetail: return "切换高、中、低杆，比较母球碰球后的路线。"
        case .offerSpin: return "加塞吃库图谱"
        case .offerSpinDetail: return "对照左右塞，观察母球碰库后的反弹方向。"
        case .offerSolver: return "走位求解"
        case .offerSolverDetail: return "指定母球落点，求出兼顾进球和走位的击球方案。"
        case .offerThree: return "打一走二想三"
        case .offerThreeDetail: return "规划当前进球、下一颗的角度和第三颗的衔接。"
        case .offerSnake: return "蛇彩练习"
        case .offerSnakeDetail: return "按指定顺序连续进球，练习每一杆的衔接。"
        case .offerPhoto: return "拍照建球形"
        case .offerPhotoDetail: return "把球桌照片转成可编辑的球形，重摆刚才没打好的那一杆。"
        case .offerBank: return "翻袋"
        case .offerBankDetail: return "看目标球碰库入袋的路线，找准瞄准点。"
        case .offerDiamond: return "颗星解球"
        case .offerDiamondDetail: return "结合库边刻度与公式，推演母球吃库路线。"
        case .proBenefitOffer: return "解锁进阶内容与工具，让练习与回顾更完整"
        case .proBenefitActive: return "以下进阶内容与工具已解锁"
        case .proBenefitUnlocked: return "PRO · 已解锁"
        case .proBenefitGroupAccuracy: return "练习 · 准度"
        case .proBenefitGroupControl: return "练习 · 控球"
        case .proBenefitGroupPosition: return "练习 · 走位"
        case .proBenefitGroupAdvanced: return "练习 · 进阶"
        case .proBenefitQuestionOne: return "{count} 题"
        case .proBenefitQuestionMany: return "{count} 题"
        case .proBenefitRackOne: return "{count} 局"
        case .proBenefitRackMany: return "{count} 局"
        case .proBenefitPracticeTerms: return "准度、走位与进阶专项练习，免费版每项每天 {questions}，多球走位每天 {racks}。Pro 不限题数或局数，也可选择持续练习。支持 2D 和 3D 的项目，两种视角均可免费体验。"
        case .proBenefitDaily: return "每日清台不限局数"
        case .proBenefitDailyDetail: return "从每天免费 1 局变为不限局数，随时再开一局。"
        case .proBenefitPlans: return "官方进阶计划"
        case .proBenefitPlansDetail: return "围绕准度、杆法与走位，按计划安排专项练习。"
        case .proBenefitDrills: return "进阶动作与配套精讲"
        case .proBenefitDrillsDetail: return "解锁 Pro 动作与配套精讲，理解练习要点与走位思路。"
        case .proBenefitAiming: return "准度专项不限题数"
        case .proBenefitAimingDetail: return "角度练习、瞄准点练习、准度练习，从判断切角到实际击球检验进袋。"
        case .proBenefitAtlases: return "分离角图谱与加塞吃库图谱"
        case .proBenefitAtlasesDetail: return "调整母球打点，对比分离角与加塞吃库后的出射方向，观察母球路线的变化。"
        case .proBenefitPosition: return "走位规划工具"
        case .proBenefitSolver: return "走位求解"
        case .proBenefitPlanThree: return "打一走二想三"
        case .proBenefitPositionDetail: return "用「{solver}」指定落位要求并求解击球方案，用「{plan}」规划当前进球与后续走位。"
        case .proBenefitPositionPractice: return "走位专项不限题数与局数"
        case .proBenefitPositionPracticeDetail: return "分离角练习、两球走位、三球走位、多球走位，从单杆控制到连续衔接。"
        case .proBenefitSnake: return "蛇彩练习"
        case .proBenefitSnakeDetail: return "解锁蛇彩练习，按指定顺序连续进球，练习衔接下一杆。"
        case .proBenefitPhoto: return "拍照建球形"
        case .proBenefitPhotoDetail: return "将球桌照片转成可继续编辑和推演的球形。"
        case .proBenefitBank: return "翻袋与颗星解球"
        case .proBenefitBankTool: return "翻袋"
        case .proBenefitDiamondTool: return "颗星解球"
        case .proBenefitBankDetail: return "用「{bank}」查看目标球碰库入袋的路线与瞄准点，用「{diamond}」结合刻度与公式理解吃库线路。"
        case .proBenefitAdvancedPractice: return "进阶专项不限题数"
        case .proBenefitAdvancedPracticeDetail: return "翻袋、解球、扎杆、跳球、K球与防守练习，逐项练习复杂球形的处理。"
        case .proBenefitHistory: return "完整历史记录与心得"
        case .proBenefitHistoryDetail: return "从免费版最近 {days}扩展到全部历史，回看更早的训练详情与心得。"
        case .proBenefitStatistics: return "训练统计与趋势"
        case .proBenefitStatisticsDetail: return "查看训练统计与趋势，回顾长期练习的积累。"
        case .aboutTagline: return "专为台球爱好者设计的训练工具"
        case .aboutContact: return "联系与反馈"
        case .aboutFeedback: return "意见反馈"
        case .aboutRate: return "给个好评"
        case .aboutLegal: return "法律信息"
        case .aboutTerms: return "用户协议"
        case .aboutPending: return "用户协议与隐私政策尚未发布。发布前不会用空操作或测试网址冒充正式入口。"
        case .aboutSubject: return "{app} {version} 意见反馈"
        case .aboutDevice: return "设备: {model}"
        case .aboutSystem: return "系统: {system}"
        case .settingsApplySection: return "统一应用到相关页面"
        case .settingsApply: return "统一应用设置"
        case .settingsSound: return "声音"
        case .settingsMusic: return "背景音乐"
        case .settingsMusicHint: return "在练习页播放"
        case .settingsShotSound: return "击球音效"
        case .settingsGame: return "默认玩法"
        case .settingsGameHint: return "只影响下一个新局；正在进行的清台会保留原玩法。"
        case .settingsOn: return "开启"
        case .settingsOff: return "关闭"
        case .settingsDisplay: return "练习显示"
        case .settingsView: return "默认视图"
        case .settingsGrid: return "台面网格 4×8"
        case .settingsCloseup: return "瞄准特写"
        case .settingsOpacity: return "打点盘透明度"
        case .settingsPaths: return "轨迹档位"
        case .settingsAllPaths: return "全部轨迹"
        case .settingsBothPaths: return "两球轨迹"
        case .settingsAimLine: return "瞄准线"
        case .settings3DPaths: return "3D 显示轨迹"
        case .settingsAids: return "击球辅助"
        case .settingsSeparation: return "分离角辅助线"
        case .settingsShowSeparation: return "显示 90° 分离角辅助线"
        case .settingsSeparationHint: return "在支持的练习页显示分离角参考线，不改变教学图谱本身的轨迹。"
        case .settingsRehearsal: return "运杆演示"
        case .settingsRehearsalHint: return "击球前试运一次，展示完整准备节奏。"
        case .settingsDeveloper: return "开发者（模拟器）"
        case .settingsUnlock: return "解锁 Pro"
        case .settingsSimHint: return "make run / 点图标不会注入商店。打开后本机保持 Pro，UI 测试启动会重置。"
        case .styleEquipment: return "球房与装备"
        case .styleRoom: return "球房风格"
        case .styleTable: return "球桌风格"
        case .styleCloth: return "台呢颜色"
        case .styleBall: return "球贴纸"
        case .styleCue: return "打杆外观"
        case .styleBreakCue: return "冲杆外观"
        case .styleBreakCueHint: return "开球时自动使用所选冲杆，开球后换回打杆。"
        case .styleBreakEmber: return "赤焰"
        case .styleBreakEmberDetail: return "炭黑编织纹 · 红银剑纹"
        case .styleBreakObsidian: return "黑曜"
        case .styleBreakObsidianDetail: return "哑黑杆身 · 枪灰菱纹"
        case .styleBreakAurora: return "极光"
        case .styleBreakAuroraDetail: return "冰蓝渐变 · 银色流线"
        case .styleBreakThunder: return "雷霆"
        case .styleBreakThunderDetail: return "黑黄撞色 · 闪电斜纹"
        case .styleBreakPolar: return "白夜"
        case .styleBreakPolarDetail: return "银白前节 · 黑银镶嵌"
        case .styleShowSights: return "显示颗星参考点"
        case .stylePreviewHint: return "选择后自动保存，预览同步显示当前搭配。"
        case .styleBallHint: return "选择喜欢的号码与花纹，应用于球桌上的编号球。"
        case .styleCueHint: return "从前节到后把，选择喜欢的整杆外观。"
        case .styleCueFootnote: return "外观选择保存在本机，不改变击球参数。"
        case .styleRoomPreview: return "{name}球房预览"
        case .styleTablePreview: return "{name}球桌预览"
        case .styleClothPreview: return "{name}台呢预览"
        case .styleCombination: return "当前搭配：{room} · {table} · {cloth}"
        case .stylePreviewValue: return "球房：{room}，球桌：{table}，台呢：{cloth}，{sights}"
        case .styleDefaultRoom: return "默认"
        case .styleSightsVisible: return "颗星参考点显示"
        case .styleSightsHidden: return "颗星参考点隐藏"
        case .styleCueLabel: return "{name}，{kind}"
        case .styleBallLabel: return "{name}，{subtitle}"
        case .styleRoomTournament: return "极简赛事"
        case .styleRoomTournamentDetail: return "灰色吸音墙 · 炭灰地毯"
        case .styleRoomWalnut: return "温润木质"
        case .styleRoomWalnutDetail: return "温润木饰面 · 暖灰地毯"
        case .styleRoomEastern: return "当代东方"
        case .roomMainLight: return "球房主灯"
        case .roomMainLightOn: return "开灯"
        case .roomMainLightOff: return "关灯"
        case .roomMainLightHint: return "关灯后保留壁灯和台灯，球桌照明不变。"
        case .styleRoomEasternDetail: return "深木饰面 · 素灰墙面"
        case .styleTableCharcoal: return "标准"
        case .styleTableCharcoalDetail: return "炭灰木纹 · 简洁现代"
        case .styleTableStandard: return "经典原木"
        case .styleTableStandardDetail: return "保留原有球桌外观"
        case .styleTableWalnut: return "深胡桃木"
        case .styleTableWalnutDetail: return "深棕细纹 · 经典沉稳"
        case .styleTableIvory: return "象牙白蜡木"
        case .styleTableIvoryDetail: return "浅暖木纹 · 明亮自然"
        case .styleTableBlossom: return "樱花粉木纹"
        case .styleTableBlossomDetail: return "柔粉木纹 · 轻盈温柔"
        case .styleClothGreen: return "经典绿"
        case .styleClothTournamentBlue: return "赛事蓝"
        case .styleClothMistGray: return "雾灰"
        case .styleClothBurgundy: return "酒红"
        case .styleClothBlueGray: return "蓝灰"
        case .styleClothCamel: return "暖驼"
        case .styleBallModern: return "现代赛事"
        case .styleBallModernDetail: return "几何数字 · 精细单圈"
        case .styleBallMinimal: return "极简现代"
        case .styleBallMinimalDetail: return "大号数字 · 简洁清晰"
        case .styleBallAmerican: return "经典美式"
        case .styleBallAmericanDetail: return "修长数字 · 双侧箭饰"
        case .styleBallBadge: return "粗描边徽章"
        case .styleBallBadgeDetail: return "粗黑描边 · 醒目徽章"
        case .styleBallBroadcast: return "电视竞技"
        case .styleBallBroadcastDetail: return "倾斜数字 · 运动风格"
        case .styleBallVintage: return "复古怀旧"
        case .styleBallVintageDetail: return "衬线数字 · 象牙白底"
        case .styleKindSmall: return "小头杆"
        case .styleKindSmallDetail: return "剑纹前节 · 黄铜色先角"
        case .styleKindLarge: return "大头杆"
        case .styleKindLargeDetail: return "插花前臂 · 分区握把"
        case .styleCueOriginal: return "原款球杆"
        case .styleCueOriginalDetail: return "保留原款木纹与配色"
        case .styleCueInkDragon: return "墨龙"
        case .styleCueInkDragonDetail: return "水墨龙纹后把 · 深色剑纹前节"
        case .styleCuePorcelain: return "青花"
        case .styleCuePorcelainDetail: return "青花瓷纹镶饰 · 深色剑纹前节"
        case .styleCueLandscape: return "山水"
        case .styleCueLandscapeDetail: return "水墨山水镶饰 · 蜜色剑纹前节"
        case .styleCueBlackGold: return "黑金几何"
        case .styleCueBlackGoldDetail: return "黑金几何后把 · 深色剑纹前节"
        case .styleCueHeritage: return "复古台球"
        case .styleCueHeritageDetail: return "绿金八号球纹 · 暖木剑纹前节"
        case .styleCueWave: return "浪潮"
        case .styleCueWaveDetail: return "月色浪纹前臂 · 枫木前节 · 线绕握把"
        case .styleCueOrbit: return "星轨"
        case .styleCueOrbitDetail: return "星轨行星前臂 · 枫木前节 · 皮握把"
        case .styleCueRacing: return "赛车条纹"
        case .styleCueRacingDetail: return "红黑赛车条纹 · 枫木前节 · 皮握把"
        case .styleCueKoi: return "锦鲤"
        case .styleCueKoiDetail: return "锦鲤水纹前臂 · 枫木前节 · 线绕握把"
        case .styleCueCircuit: return "赛博电路"
        case .styleCueCircuitDetail: return "青绿电路前臂 · 碳纤维色前节"
        case .librarySearch: return "搜索动作"
        case .libraryClear: return "清除搜索"
        case .libraryFavoriteError: return "收藏保存失败，请稍后重试"
        case .libraryFavorite: return "收藏"
        case .libraryUnfavorite: return "取消收藏"
        case .librarySaved: return "已收藏"
        case .libraryUnsaved: return "未收藏"
        case .libraryGame: return "球种"
        case .libraryType: return "动作类型"
        case .libraryReset: return "清除筛选"
        case .libraryActive: return "筛选，已选 {count} 项"
        case .libraryFilter: return "筛选球种与动作类型"
        case .libraryEight: return "中式台球"
        case .libraryNine: return "9球"
        case .libraryAny: return "通用"
        case .libraryAllTypes: return "全部角标"
        case .librarySingle: return "单杆技术"
        case .libraryMulti: return "应用"
        case .libraryRules: return "规则流程"
        case .librarySingleBadge: return "单杆"
        case .libraryMultiBadge: return "多杆"
        case .libraryRuleBadge: return "规则"
        case .libraryEmpty: return "没有找到相关动作"
        case .libraryEmptyHint: return "试试其他关键词或浏览分类"
        case .libraryBrowse: return "浏览全部动作"
        case .libraryNoMatch: return "没有符合筛选的动作"
        case .libraryFilterHint: return "试试调整等级、角标、球种或分类"
        case .libraryEmptyCategory: return "该分类暂无训练项目"
        case .libraryCategoryHint: return "试试选择其他分类或球种"
        case .libraryAccuracy: return "准度"
        case .libraryStroke: return "杆法"
        case .libraryAngles: return "分离角"
        case .libraryPosition: return "走位"
        case .librarySpeed: return "控力"
        case .librarySpecial: return "特殊球路"
        case .libraryMixed: return "综合球形"
        case .libraryBasicsCaption: return "练稳出杆，打好直线球"
        case .libraryAccuracyCaption: return "练习不同角度与距离的进球"
        case .libraryStrokeCaption: return "练习高低杆与加塞控制"
        case .libraryAnglesCaption: return "控制母球碰撞后的走向"
        case .libraryPositionCaption: return "把母球送到下一杆的位置"
        case .librarySpeedCaption: return "控制母球行进距离"
        case .librarySpecialCaption: return "练习常规进球之外的打法"
        case .libraryMixedCaption: return "综合运用进球、杆法与走位"
        case .librarySecondary: return "副分类 {title}"
        case .libraryUnavailable: return "动作暂不可用"
        case .libraryUnavailableHint: return "内容可能已更新，请返回后选择其他动作。"
        case .libraryTitle: return "动作详情"
        case .libraryFallback: return "此动作暂以简体中文显示。"
        case .libraryPoints: return "训练要点"
        case .libraryGuide: return "查看精讲"
        case .libraryRequirements: return "训练要求"
        case .libraryGoal: return "达标目标"
        case .libraryDose: return "建议训练量"
        case .libraryTotalOne: return "合计：{count} 杆"
        case .libraryTotalMany: return "合计：{count} 杆"
        case .libraryRadar: return "难度画像"
        case .libraryAim: return "进球"
        case .librarySpin: return "加塞"
        case .libraryLimit: return "约束"
        case .libraryPower: return "力度"
        case .libraryNoData: return "暂无数据"
        case .libraryAdd: return "加入训练"
        case .libraryTry: return "上手试打"
        case .libraryNewName: return "请填写模版名称"
        case .libraryCreationFailed: return "创建失败，请稍后重试"
        case .libraryAddedToday: return "已加入今日训练「{title}」"
        case .libraryAdded: return "已加入模版「{title}」"
        case .libraryInToday: return "已在今日训练「{title}」中"
        case .libraryInPlan: return "已在模版「{title}」中"
        case .libraryIncludes: return "已包含 · {title}"
        case .libraryItemOne: return "{count} 项"
        case .libraryItemMany: return "{count} 项"
        case .libraryCreate: return "创建并加入「{title}」"
        case .librarySuggestion: return "从动作库 · {title}"
        case .libraryIndependent: return "作为独立训练项，不影响当前官方计划"
        case .libraryTemplateName: return "模版名称"
        case .libraryTemplateHint: return "点按后全选名称，可直接输入替换"
        case .libraryLayout: return "选择球形"
        case .libraryBallOne: return "{count} 球"
        case .libraryBallMany: return "{count} 球"
        case .libraryShotOne: return "{count} 杆"
        case .libraryShotMany: return "{count} 杆"
        case .libraryNoFavorites: return "还没有收藏"
        case .libraryNoFavoritesHint: return "去动作库看看吧"
        case .libraryShow: return "浏览动作库"
        case .libraryRoundOne: return "推荐 {count} 轮"
        case .libraryRoundMany: return "推荐 {count} 轮"
        case .libraryShortEight: return "中式"
        case .libraryCurrentLayout: return "当前球形：{title}"
        case .librarySwitchLayout: return "切换到{title}"
        case .replayRate: return "渲染帧率，{title}"
        case .replayStoppedCue: return "第 {count} 杆已停止：母球已离台。可重新回放或切换球形。"
        case .replayStoppedObject: return "第 {count} 杆已停止：目标球已离台。可重新回放或切换球形。"
        case .replayStoppedBoard: return "第 {count} 杆已停止：当前球位无法接续。可重新回放或切换球形。"
        case .gateRestore: return "已购买？恢复购买"
        case .gateChecking: return "正在确认 Pro 权益…"
        case .gateRefresh: return "刷新权益"
        case .gateExclusive: return "此功能为 Pro 专属"
        case .gateLogin: return "登录后可购买或恢复已有的 Apple 购买权益"
        case .gatePurchase: return "购买 Pro 或恢复已有的 Apple 购买权益"
        case .helpScheduleAnswer: return "在训练首页选择官方计划，或将动作加入今日安排，再选择课程开始训练。训练中可以收起页面，稍后通过训练胶囊继续。"
        case .helpBrowsePlans: return "浏览训练计划"
        case .helpSchedule: return "怎样安排今天的训练？"
        case .helpManualAnswer: return "补记训练日期、用时和内容。补记计入训练天数与时长，不生成组成绩，也不推进计划。"
        case .helpManual: return "练完后忘记记录怎么办？"
        case .helpReviewSection: return "复盘与坚持"
        case .helpNotesAnswer: return "训练心得按训练日期倒排，包含整次训练和动作心得，可搜索和编辑。免费版展示最近 60 天，Pro 可查看全部历史。"
        case .helpViewNotes: return "查看训练心得"
        case .helpNotes: return "在哪里回看训练心得？"
        case .helpReminderAnswer: return "请检查提醒时间和重复日期，并在系统设置中允许 {app} 发送通知。专注模式或通知摘要可能影响提醒展示。"
        case .helpSetReminders: return "设置训练提醒"
        case .helpReminder: return "为什么没有收到训练提醒？"
        case .helpDataSection: return "数据与反馈"
        case .helpRestoreAnswer: return "换手机前，先在旧手机上登录并开启云同步。要保留游客训练记录，请在提示时选择合并，等同步完成。再用同一账号登录新手机，开启云同步。如需重试，在「我的 → 数据管理」点「立即同步」。收藏、计划和训练安排只保存在本机。"
        case .helpOpenSettings: return "打开数据管理"
        case .helpRestore: return "换手机后如何恢复记录？"
        case .planListTitle: return "训练计划"
        case .planListNew: return "新建"
        case .planListOfficial: return "官方"
        case .planListCustom: return "自建清单"
        case .planListEmpty: return "暂无训练计划"
        case .planListPreparing: return "计划内容正在准备中"
        case .planListAlreadyToday: return "已是今日训练"
        case .planListAddFailed: return "无法加入今日安排，请稍后重试"
        case .templateEdit: return "编辑模版"
        case .templatePlaceholder: return "我的模版"
        case .templateEmptyHint: return "点击下方按钮从动作库选择"
        case .templateAddDrill: return "添加训练项目"
        case .templateSaveOnly: return "仅保存"
        case .templateSaveToday: return "保存并加入今日安排"
        case .templateSettings: return "训练设置"
        case .templateSettingsFor: return "{title}的训练设置"
        case .templatePasses: return "遍数"
        case .templateShotsPerSet: return "每轮球数"
        case .templateAttemptsPerSet: return "每轮次数"
        case .templateRacksPerSet: return "每轮局数"
        case .templateByLayout: return "{unit}（逐球形）"
        case .templateTotalShots: return "总球数"
        case .templateTotalAttempts: return "总次数"
        case .templateTotalRacks: return "总局数"
        case .templatePassHint: return "每遍包含这个动作的全部训练组。这里只调遍数，每组的训练量不变。"
        case .templateRemove: return "移除此训练"
        case .templateOwnerChanged: return "账号已切换，请重新打开模版"
        case .templateIncomplete: return "请填写模版名称并至少添加一个训练项目"
        case .templateStorage: return "保存失败，请确认设备存储空间充足后重试"
        case .templateAddFailed: return "无法添加训练项目"
        case .templateScheduledFailed: return "模版已保存，未加入今日安排"
        case .templateRetryToday: return "请从我的模版重新加入今日安排。"
        case .pickerTitle: return "选择训练动作"
        case .pickerSearch: return "搜索训练动作"
        case .pickerAdd: return "添加{name}"
        case .pickerDeselect: return "取消选择{name}"
        case .pickerDoneCount: return "完成({count})"
        case .pickerLoading: return "正在加载训练动作"
        case .trainingSequenceOne: return "连续训练 · {count} 项"
        case .trainingSequenceMany: return "连续训练 · {count} 项"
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
        case .historyQuestionOne: return "{count} 题"
        case .historyQuestionMany: return "{count} 题"
        case .historyAverageError: return "平均 {value}{unit}"
        case .historyAverageUnavailable: return "平均 —"
        case .historyCorrectPercent: return "正确率 {value}%"
        case .historyToolUse: return "工具使用"
        case .historyDrillTryout: return "动作库试打"
        case .historyActiveMinutes: return "时长 {count} 分钟"
        case .historyLoadFailed: return "加载失败"
        case .historyLoadRetry: return "无法读取这条记录，请重试"
        case .historyReturnToRecords: return "请返回后重新查看训练记录"
        case .historyMissingRecordTitle: return "记录已不存在"
        case .statsWeek: return "周"
        case .statsMonth: return "月"
        case .statsYear: return "年"
        case .statsDailyMinutes: return "分钟/日"
        case .statsWeeklyMinutes: return "分钟/周"
        case .statsMonthlyMinutes: return "分钟/月"
        case .statsPreviousWeek: return "环比上周"
        case .statsPreviousMonth: return "环比上月"
        case .statsPreviousYear: return "环比上年"
        case .statsUnavailable: return "加载失败"
        case .statsReadRetry: return "统计数据暂时无法读取，请重试"
        case .statsRefreshRetry: return "统计数据暂时无法更新，请重试"
        case .statsPro: return "统计功能为 Pro 专属"
        case .statsProBenefits: return "升级 Pro 解锁训练统计、趋势图表和分类对比"
        case .statsAnglePractice: return "角度训练"
        case .statsNoData: return "还没有训练数据"
        case .statsNoDataHint: return "完成第一次训练后，统计数据将在这里显示"
        case .statsDateRange: return "统计区间"
        case .statsOverview: return "训练概况"
        case .statsTotalMinutes: return "分钟 · 总时长"
        case .statsIncluded: return "统计球台训练与认知练习；模拟练习和工具使用单独记录。"
        case .statsTable: return "球台训练"
        case .statsCognitive: return "认知练习"
        case .statsTools: return "工具使用 {time}（不计训练量与成绩）"
        case .statsTrainingDays: return "区间训练天数"
        case .statsMeanTraining: return "平均训练"
        case .statsChartTotal: return "总量（小时）"
        case .statsChartLine: return "均值线"
        case .statsMean: return "均值"
        case .statsManualMinutes: return "另有 {count} 分钟补记，未分配动作分类"
        case .statsComparison: return "各分类对比"
        case .statsUnchanged: return "持平"
        case .statsRateTitle: return "分类成功率"
        case .statsRateRule: return "按分类分别统计：成功率 = 该分类累计成功 ÷ 累计目标。不同分类单位不同（球/局/次），不做合并。"
        case .statsNoScores: return "本区间还没有球台训练成绩"
        case .statsMixedUnits: return "单位混合"
        case .statsBalls: return "球"
        case .statsRacks: return "局"
        case .statsAttempts: return "次"
        case .statsNew: return "新"
        case .statsBallOne: return "球"
        case .statsRackOne: return "局"
        case .statsAttemptOne: return "次"
        case .statsSetCount: return "训练组数"
        case .statsAxisTime: return "时间"
        case .statsAxisDuration: return "时长"
        case .markerAngle: return "角度"
        case .markerContact: return "K球练习"
        case .markerKick: return "解球练习"
        case .markerMasse: return "扎杆练习"
        case .markerJump: return "跳球练习"
        case .markerBank: return "翻袋练习"
        case .markerSafety: return "防守练习"
        case .markerTwo: return "两球走位"
        case .markerThree: return "三球走位"
        case .markerSeparation: return "分离角"
        case .markerSimulation: return "模拟"
        case .markerTool: return "工具"
        case .historyTotalQuestions: return "总题数"
        case .historyMeanError: return "平均误差"
        case .historySmallestError: return "最佳成绩"
        case .historyCorrectRate: return "正确率"
        case .historyQuestionsShort: return "题数"
        case .historyMeanShort: return "均差"
        case .historyAnswersTitle: return "题目明细"
        case .historyLegacyMM: return "旧版毫米误差"
        case .historyActualAngle: return "实际"
        case .historyYourAngle: return "你答"
        case .historyIndependent: return "独立"
        case .historyAssisted: return "辅助"
        case .historyPracticeAgain: return "复练"
        case .historyAidUnknown: return "辅助状态未知"
        case .historyMissedThreshold: return "未达标"
        case .historyCornerPocket: return "角袋"
        case .historySidePocket: return "中袋"
        case .historyGeometry: return "几何"
        case .historyAimBackwards: return "方向反了"
        case .historyAimWrongSide: return "瞄错侧"
        case .historyAimMiss: return "未对准目标球"
        case .historyAimAligned: return "一致"
        case .historyAimLeft: return "偏左"
        case .historyAimRight: return "偏右"
        case .historyAimThin: return "偏薄"
        case .historyAimThick: return "偏厚"
        case .statsAngleHint: return "完成训练后，分角度的均差将在这里显示"
        case .statsAngleGroup: return "成绩口径"
        case .statsAngleLatest: return "最近口径"
        case .statsAngleFiltered: return "该类型暂无数据"
        case .statsAngleFilterHint: return "尝试切换类型筛选或时间范围"
        case .statsAngleBreakdown: return "角度区间分析"
        case .statsAngleMeans: return "各角度范围均差"
        case .statsAngleLegacy: return "旧版"
        case .statsAngleCurrent: return "新版"
        case .statsAngleAllTime: return "全部"
        case .historyCognitivePrediction: return "角度预测"
        case .historyTableAngle: return "球台角度练习"
        case .historyGhostBall: return "假想球练习"
        case .historyThinBand: return "极薄球 · 71–90°"
        case .sceneAngle: return "角度练习"
        case .sceneAimPoint: return "瞄准点练习"
        case .sceneStraightBand: return "近直球 · 0–10°"
        case .sceneSmallBand: return "小角度 · 11–30°"
        case .sceneMediumBand: return "中角度 · 31–50°"
        case .sceneLargeBand: return "大角度 · 51–70°"
        case .statsAngleWeek: return "近一周"
        case .statsAngleMonth: return "近一个月"
        case .layoutRetryRead: return "重试读取"
        case .layoutBack: return "返回"
        case .layoutSaveChanges: return "保存模板修改 · {mode}"
        case .layoutSaveNew: return "保存为新模板 · {mode}"
        case .layoutName: return "模板名称"
        case .layoutCancel: return "取消"
        case .layoutSave: return "保存"
        case .layoutSaveOnlyHint: return "仅保存到个人库，不改变当前页面。名称会自动加上 · {mode}"
        case .layoutNameHint: return "名称会自动加上 · {mode}"
        case .layoutFailed: return "布局操作未完成"
        case .layoutKeepDraft: return "保留草稿"
        case .layoutSaveCopy: return "仅另存模板"
        case .layoutReload: return "重载当前布局"
        case .layoutScaleTitle: return "按键大小（百分比）"
        case .layoutScaleSample: return "例如 137.5"
        case .layoutConfirm: return "确定"
        case .layoutDeleteQuestion: return "删除这个模板？"
        case .layoutDelete: return "删除"
        case .layoutDeleteHint: return "删除后，当前正在使用的按键布局会保留。"
        case .layoutTools: return "布局工具"
        case .layoutExpand: return "展开布局工具"
        case .layoutCancelEdit: return "取消布局编辑"
        case .layoutApply: return "使用"
        case .layoutResetTitle: return "重置布局"
        case .layoutRecover: return "恢复旧版模板"
        case .layoutTemplates: return "布局模板 · {mode}"
        case .layoutRestoreOne: return "恢复此键"
        case .layoutRestoreAll: return "全部默认"
        case .layoutRedo: return "重做"
        case .layoutBackToPage: return "返回本页模板"
        case .layoutRecoverHint: return "选择旧模板，在本页预览并另存。原模板会保留。"
        case .layoutPageDefault: return "本页默认 · {mode}"
        case .layoutDefaultSettings: return "本页默认布局，设置"
        case .layoutTemplateSettings: return "{name}，设置"
        case .layoutEdit: return "修改"
        case .layoutPin: return "置顶"
        case .layoutUnpin: return "取消置顶"
        case .layoutDragToolbar: return "拖动布局工具条"
        case .layoutMoveTop: return "移至顶部"
        case .layoutMoveBottom: return "移至底部"
        case .layoutCurrent: return "当前布局 · {mode}"
        case .layoutUndo: return "撤销"
        case .layoutReset: return "重置"
        case .layoutSaveTemplate: return "保存模板"
        case .layoutNoSelection: return "未选中"
        case .layoutShrink: return "缩小按键"
        case .layoutSize: return "按键大小"
        case .layoutEnlarge: return "放大按键"
        case .layoutSelectHint: return "点选按键后，拖动或调整大小"
        case .layoutCollapse: return "收起布局工具"
        case .layoutInvalidScale: return "请输入大于零的有效百分比。"
        case .layoutBackToList: return "返回模板列表"
        case .layoutCloseMenu: return "关闭布局菜单"
        case .layoutReadLegacy: return "暂时无法读取旧布局，请重试。"
        case .layoutReadFailed: return "暂时无法读取布局，请重试。"
        case .layoutInvalidConfiguration: return "布局配置无效，请检查名称和调整范围。"
        case .layoutUnsupportedVersion: return "布局来自更新版本，原始配置已保留。请升级应用或备份后恢复默认。"
        case .layoutMissingTemplate: return "引用的模板不存在，请重新载入。"
        case .layoutUnsupportedPage: return "此页面尚未支持操作布局。"
        case .layoutConflict: return "布局已在另一处更新。请重新载入，或将草稿另存为新模板。"
        case .layoutRecoveryRequired: return "布局归档暂时无法读取。原始文件已保留，请重试读取或备份后恢复默认。"
        case .layoutDuplicateTemplate: return "此模板已保存，请重新载入。"
        case .layoutModeMismatch: return "请在模板对应的 2D 或 3D 模式下使用。"
        case .layoutNoCommonControls: return "当前页面没有可应用的按键。"
        case .layoutWaitingForWindow: return "尚未取得有效窗口尺寸"
        case .layoutWaitingForRotation: return "等待窗口方向与页面测量一致"
        case .layoutWaitingForGroups: return "待对应阶段测量：{groups}"
        case .layoutRequiresOtherWindow: return "旧配置在此窗口触发默认回退，保留原值等待可转换窗口"
        case .layoutWaitingForControls: return "旧控件组尚无完整的单键测量"
        case .layoutMeasurementFailed: return "控件测量无效，原数据已保留"
        case .layoutNotReady: return "等待此页单键接入"
        case .layoutDirectionGroup: return "方向"
        case .layoutInstrumentGroup: return "打点与力度"
        case .layoutPrimaryGroup: return "主动作"
        case .layoutReplayGroup: return "重打与回放"
        case .layoutPlanningGroup: return "规划"
        case .layoutCameraGroup: return "相机"
        case .layoutInfoGroup: return "信息"
        case .layoutKeyboardGroup: return "答题键盘"
        case .layoutOpen: return "操作布局"
        case .layoutBusy: return "请先完成当前操作"
        case .layoutMore: return "更多"
        case .layoutGroup: return "操作控件"
        case .layoutReadOrSaveFailed: return "无法读取或保存按键布局，请重试。"
        case .layoutTipPosition: return "击球点"
        case .layoutPower: return "力度"
        case .layoutCueSpeed: return "杆速"
        case .layoutAim: return "方向"
        case .layoutOverhead: return "临时俯视"
        case .layoutPocketPreview: return "按住查看进球线"
        case .layoutThirdPerson: return "第三人称"
        case .layoutObserve: return "第三人称观察"
        case .layoutFirstPerson: return "第一人称瞄准"
        case .layoutRails: return "库数"
        case .layoutRetryShot: return "重打"
        case .layoutReplay: return "回放"
        case .layoutHint: return "辅助"
        case .layoutSubmit: return "提交"
        case .layoutNextQuestion: return "下一题"
        case .layoutAnswer: return "答题"
        case .layoutMeasure: return "测量"
        case .layoutRestart: return "重新开始"
        case .layoutFinish: return "完成"
        case .layoutRearrange: return "重摆"
        case .layoutBreak: return "开球"
        case .layoutRerack: return "重开"
        case .layoutPreviousShot: return "上一杆"
        case .layoutPreviousStep: return "上一步"
        case .layoutNextShot: return "下一杆"
        case .layoutReplaySequence: return "重播"
        case .layoutNewRack: return "再来一局"
        case .layoutDemoUnavailable: return "无法演示"
        case .layoutPausing: return "暂停中"
        case .layoutStart: return "开始"
        case .layoutPlayDemo: return "击打"
        case .layoutPause: return "暂停"
        case .layoutResume: return "继续"
        case .layoutBreaking: return "开球中"
        case .layoutCalculating: return "计算中"
        case .layoutShoot: return "击球"
        case .layoutElevate: return "抬杆角度"
        case .layoutDemo: return "示范"
        case .layoutSidespinLevel: return "左右塞第{index}档"
        case .layoutHeightLevel: return "高低杆第{index}档"
        case .layoutCancelInput: return "取消输入"
        case .layoutBackspace: return "退格"
        case .layoutSubmitAnswer: return "提交答案"
        case .layoutDigit: return "数字 {digit}"
        case .layoutSolverMode: return "求解或自由"
        case .layoutNextSolution: return "下一解"
        case .layoutRetry: return "重试"
        case .layoutDrawLine: return "直线"
        case .layoutMeasureDistance: return "量距离"
        case .layoutMeasureAngle: return "量角度"
        case .layoutClearMeasurement: return "清除"
        case .layoutSort: return "排序"
        case .layoutSortRightLeft: return "右→左"
        case .layoutSortLeftRight: return "左→右"
        case .layoutDeleteBall: return "删球"
        case .layoutDeleteLine: return "删线"
        case .layoutClearConstraints: return "清除约束"
        case .layoutConstraintTool: return "约束工具"
        case .layoutShooting: return "击球中"
        case .layoutRetrySave: return "重试保存"
        case .layoutRetryCalculation: return "重试计算"
        case .layoutSkip: return "跳过"
        case .layoutViewSummary: return "查看总结"
        case .layoutNewRoute: return "新轨迹"
        case .layoutStop: return "停止"
        case .layoutReturnCueBall: return "放回母球"
        case .pillDrag: return "可拖动调整位置，松手后贴靠右侧"
        case .pillUp: return "上移浮窗"
        case .pillDown: return "下移浮窗"
        case .practiceDefaults: return "恢复默认"
        case .practiceDefaultsHint: return "恢复本页设置，开始练习后生效"
        case .practiceCannotContinue: return "本次练习无法继续，可开始新练习。"
        case .practiceReadFailed: return "未能读取练习，请重试。"
        case .practiceRetryOrReset: return "暂时无法继续上次练习，请重试或重新设置。"
        case .practiceSetUpAgain: return "重新设置"
        case .freeLimitReached: return "今日免费次数已用完"
        case .freeQuestionOne: return "每日可免费练习 {count} 题，升级 Pro 后不限次数。"
        case .freeQuestionMany: return "每日可免费练习 {count} 题，升级 Pro 后不限次数。"
        case .practiceContinuous: return "持续练习"
        case .practiceDaily: return "每日 {amount}"
        case .practiceRemaining: return "今日剩余 {amount}"
        case .practiceRemainingMulti: return "今日剩余 {amount}，2D与3D及所有多球玩法共用"
        case .practiceVolume: return "训练量"
        case .tableMiss: return "打空"
        case .tableCloseupMiss: return "瞄准特写，打空"
        case .tableCloseupLines: return "瞄准特写，白线为实际方向，橙线为目标方向，两线从母球中心出发"
        case .tableFineAim: return "瞄准微调"
        case .tableFineAimHint: return "上划向右微调，下划向左微调"
        case .tableFineScale: return "精细刻度"
        case .tableNormalScale: return "常规刻度"
        case .tablePaletteHint: return "点击球库中的球，或将球拖到桌上。"
        case .tableCueBall: return "母球"
        case .tableNumberedBall: return "{number}号球"
        case .tableOn: return "在桌上"
        case .tableOff: return "未在桌上"
        case .tableDragToPick: return "拖动选点"
        case .tableOneRail: return "{count}库"
        case .tableManyRails: return "{count}库"
        case .tableOffState: return "关闭"
        case .tablePickFirstRail: return "请拖动假想球选择第一库吃库点"
        case .tableMoveFirstRail: return "拖动第一库假想球调整参考线路"
        case .tableMoreActions: return "更多操作"
        case .tableTipPoint: return "打点"
        case .tableTipPower: return "打点与{power}"
        case .tableUnavailableView: return "当前没有可用的沿杆机位"
        case .tableLimitReached: return "今日免费次数已用完"
        case .tableFreeDaily: return "每日可免费练习 {count} 题，升级 Pro 后不限次数。"
        case .tableFreeDailyOne: return "每日可免费练习 {count} 题，升级 Pro 后不限次数。"
        case .tablePlayFirst: return "打一"
        case .tablePocketMode: return "进袋"
        case .tableFreeMode: return "自由"
        case .tableSwitchAim: return "瞄准模式：{mode}，点击切换"
        case .tableSolve: return "求解"
        case .tablePrinciple: return "原理说明"
        case .tableSolveRange: return "求解范围"
        case .tableClear: return "清空桌面"
        case .tableRestore: return "恢复默认"
        case .tableDisplay: return "显示"
        case .tableViewAll: return "查看全桌"
        case .tableViewCue: return "查看母球"
        case .tableViewObject: return "查看目标球"
        case .tableViewPocket: return "查看目标袋"
        case .tableReturnAim: return "回到瞄准"
        case .tableViewpoint: return "视角"
        case .tableViewpointHint: return "只改变观察位置，不改变目标或瞄准方向"
        case .tableElevationValue: return "{angle}度"
        case .tableElevationHint: return "右划增大抬杆角度，左划减小抬杆角度"
        case .tableElevation: return "抬杆 {angle}°"
        case .tableScoreAction: return "查看本杆评分明细"
        case .tableScoreTitle: return "评分详情"
        case .tableScore: return "得分"
        case .tableBallCurrent: return "当前击打球"
        case .tableBallNext: return "下一颗目标球"
        case .tableDone: return "已完成"
        case .tableBallLater: return "后续目标球"
        case .tableWindow: return "扩大窗口后继续摆球"
        case .tableRequirements: return "本题要求"
        case .tableTrajectoryCount: return "轨迹库数"
        case .tableNoRails: return "无碰库，显示完整轨迹"
        case .tableCollapseRails: return "收起库数菜单"
        case .tableCloseMenu: return "关闭菜单"
        case .tableGhost: return "假想球"
        case .tablePaths: return "轨迹显示"
        case .tableBreakGame: return "开球玩法"
        case .tableHideLines: return "关闭轨迹线"
        case .tableView: return "视图"
        case .tableGridPrecision: return "网格精度"
        case .tableGridSnap: return "网格吸附"
        case .tableShowGrid: return "显示网格"
        case .tablePathMode: return "轨迹显示 · {mode}"
        case .tableOpacity: return "打点盘透明度"
        case .tableResetBalls: return "恢复默认球形"
        case .tableClearRole: return "清除此项"
        case .tableLockedBall: return "题目指定，不可更改"
        case .tablePutBack: return "点按撤回球库"
        case .tableChooseRole: return "点按选择或切换角色，长按清除角色"
        case .tableLocate: return "点按定位桌上球，拖回球库可移除"
        case .tablePlace: return "点按摆到桌面"
        case .tablePathLabels: return "轨迹标注档位"
        case .tableRailBlue: return "蓝"
        case .tableRailGold: return "金"
        case .tableRailPurple: return "紫"
        case .tableRailCoral: return "珊瑚"
        case .tableRailCyan: return "青"
        case .tableRailOrange: return "橙"
        case .tableRailNumber: return "第{index}库，{color}色"
        case .tableOptionalRail: return "第{index}库，{color}色，可选"
        case .tableNoSolution: return "尚无解"
        case .tableTryShot: return "试打"
        case .tableClosePanel: return "关闭{heading}"
        case .tableCameraSelected: return "已选中"
        case .tableCameraNotSelected: return "未选中"
        case .tableTipShort: return "击球点"
        case .tableDragShort: return "选点"
        case .tableTipPad: return "打点盘"
        case .tableTipReadOnly: return "只读打点"
        case .tableTipHint: return "轻点选位，拖动时先移开手指再调整；灰色区域不可选"
        case .tableTipHigher: return "高杆增加 1%"
        case .tableTipLower: return "低杆增加 1%"
        case .tableTipLeft: return "左塞增加 1%"
        case .tableTipRight: return "右塞增加 1%"
        case .tableTipLimited: return "当前打点受限"
        case .tableTipCenter: return "回中"
        case .tableTipClose: return "关闭打点"
        case .tableGhostNone: return "无假想球"
        case .tableGhostRing: return "2D 虚线圈"
        case .tableGhostSphere: return "3D 半透明球"
        case .tableGhostOff: return "无"
        case .tableObjectBall: return "目标球"
        case .tableNextShort: return "下一解"
        case .tableCueSpeedShort: return "杆速"
        case .tableShotActiveShort: return "击球中"
        case .tableRetryShort: return "重打"
        case .tablePreviousShort: return "上一杆"
        case .scenePocketBottomLeft: return "左下角袋"
        case .scenePocketBottomRight: return "右下角袋"
        case .scenePocketTopLeft: return "左上角袋"
        case .scenePocketTopRight: return "右上角袋"
        case .scenePocketLeft: return "左中袋"
        case .scenePocketRight: return "右中袋"
        case .scenePocketTop: return "上中袋"
        case .scenePocketBottom: return "下中袋"
        case .sceneFull: return "全球"
        case .sceneThreeQuarter: return "3/4 球"
        case .sceneHalf: return "半球"
        case .sceneQuarter: return "1/4 球"
        case .sceneThin: return "极薄球"
        case .sceneTopView: return "临时俯视球桌叠层"
        case .sceneStaticTopView: return "静态正投影；生成{count}次"
        case .sceneIdleFPS: return "FPS · 静止"
        case .sceneIdle: return "静止"
        case .sceneTable: return "球桌"
        case .sceneAppearance: return "{selection}，台呢颜色：{cloth}，球桌风格：{table}，颗星参考点：{sights}"
        case .sceneShown: return "显示"
        case .sceneHidden: return "隐藏"
        case .sceneRate: return "渲染帧率，{rate}"
        case .sceneSelectPocket: return "选择{pocket}"
        case .sceneObjectLine: return "进球线"
        case .scenePocketRole: return "{pocket}：{role}"
        case .sceneTarget: return "目标"
        case .sceneFirst: return "第1杆目标"
        case .sceneSecond: return "第2杆目标"
        case .sceneBoth: return "第1、2杆共同目标"
        case .sceneNoTarget: return "未选择目标袋"
        case .sceneBlocked: return "当前打点受库边或球遮挡，请调整打点或方向"
        case .sceneFewLayouts: return "不足{count}个不同球形"
        case .sceneFewLayoutsOne: return "不足{count}个不同球形"
        case .sceneRackOne: return "{count}局"
        case .sceneRackMany: return "{count}局"
        case .sceneQuestionOne: return "{count}题"
        case .sceneQuestionMany: return "{count}题"
        case .sceneMasse: return "扎杆练习"
        case .sceneJump: return "跳球练习"
        case .sceneAccuracy: return "准度练习"
        case .sceneSeparation: return "分离角练习"
        case .sceneKick: return "解球练习"
        case .sceneDefense: return "防守练习"
        case .sceneBank: return "翻袋练习"
        case .sceneTargetContact: return "K球练习"
        case .sceneTwoBall: return "两球走位"
        case .sceneThreeBall: return "三球走位"
        case .sceneMultiBall: return "多球走位"
        case .sceneTipCenter: return "中杆"
        case .sceneTipHigh: return "高杆"
        case .sceneTipLow: return "低杆"
        case .sceneTipLeft: return "左塞"
        case .sceneTipRight: return "右塞"
        case .sceneTipHighLeft: return "高杆左塞"
        case .sceneTipHighRight: return "高杆右塞"
        case .sceneTipLowLeft: return "低杆左塞"
        case .sceneTipLowRight: return "低杆右塞"
        case .sceneBankUnavailable: return "题库暂不可用，请稍后重试。"
        case .sceneNoTip: return "当前组合未找到可用打点，请调整练习条件后重试。"
        case .sceneCoverage: return "当前条件下题库不足（{detail}）。请调整条件后再试。"
        case .sceneCoverageNoDetail: return "符合当前条件的题目不足，请调整练习条件后再试。"
        case .sceneDifferentLayouts: return "未凑齐20个不同球形及指定杆法"
        case .sceneQuotaUnavailable: return "练习额度暂时无法读取，请保留当前练习并重试。"
        case .sceneThinBand: return "极薄球 · 71–85°"
        case .sceneMixedBand: return "随机 · 0–85°"
        case .sceneNextQuestions: return "下一组题目"
        case .roomPractice: return "每一杆\n都算数"
        case .roomPracticeDetail: return "把练习\n变成积累"
        case .roomCalm: return "稳住\n再出杆"
        case .roomCalmDetail: return "看清目标\n做好这一杆"
        case .roomAgain: return "手感，来自重复"
        case .roomAgainDetail: return "再来一次，让动作更熟悉。"
        case .roomControl: return "力量，恰到好处"
        case .roomControlDetail: return "控制白球，也控制节奏。"
        case .roomEnjoy: return "热爱，自有回响"
        case .roomEnjoyDetail: return "认真打好眼前的每一杆。"
        case .roomAngle: return "换个角度，看见可能"
        case .roomAngleDetail: return "多一种思路，多一条路线。"
        case .roomRoute: return "心中有数，出杆有度"
        case .roomRouteDetail: return "看清路线，再决定力度。"
        case .roomNext: return "这一杆，也有下一杆"
        case .roomNextDetail: return "进球之前，先想好白球停在哪里。"
        case .scenePerspectiveSummary: return "{appearance}，渲染帧率 {rate}"
        case .practiceGame: return "玩法"
        case .practiceMode: return "训练模式"
        case .practiceInstructions: return "练习说明"
        case .practiceStart: return "开始练习"
        case .practiceDefaultsRestored: return "已恢复默认设置"
        case .multiEightEndgame: return "中八残局"
        case .multiPlanned: return "规划走位"
        case .multiIndependent: return "自主走位"
        case .multiTargetCount: return "目标球数"
        case .multiOwnCount: return "己方球数（含黑八）"
        case .multiBallCount: return "{count} 颗"
        case .multiOpponents: return "对手球"
        case .multiRandomOpponents: return "随机 1–7 颗"
        case .multiPlanningMarkers: return "规划球标记"
        case .multiRotationNote: return "母球自由球上手，按号码从小到大逐颗打进，练习连续走位。"
        case .multiEightNote: return "母球自由球上手，先打完分配给自己的全色球或花色球，最后打黑八。对手球留在桌上作为障碍。"
        case .multiRotationPlan: return "追分会自动安排球序。提前规划接下来的三颗球，为第二颗球指定袋口。有下一颗球时，打完这一杆就能查看走位得分。"
        case .multiEightPlan: return "提前规划接下来的三颗球，为第二颗球指定袋口。有下一颗球时，打完这一杆就能查看走位得分。"
        case .multiIndependentNote: return "不用提前指定下一颗球，按当前玩法自行选择和完成每一杆。"
        case .hudAimMode: return "瞄准模式"
        case .hudAimSelection: return "瞄准模式 · {mode}"
        case .hudFollowDemo: return "跟随示范"
        case .hudTableGroup: return "桌面显示"
        case .hudShotGroup: return "击球显示"
        case .hudDiagramGroup: return "教学图解"
        case .hudTryoutGroup: return "试打模式"
        case .hudAimGroup: return "瞄准辅助"
        case .hudSolutionsGroup: return "求解结果"
        case .hudPracticeGroup: return "本次练习"
        case .hudHelpGroup: return "使用说明"
        case .hudFormationGroup: return "球形操作"
        case .hudGameplayGroup: return "玩法"
        case .hudAutoSelect: return "自动推荐"
        case .hudYes: return "是"
        case .hudNo: return "否"
        case .hudContact: return "目标球接触点"
        case .hudMenuBack: return "返回更多菜单"
        case .hudBatteryUnavailable: return "电量暂不可用"
        case .hudBattery: return "电量{percent}%"
        case .hudBatteryPlugged: return "电量{percent}%，已连接电源"
        case .hudDeviceStatus: return "时间{time}，{battery}"
        case .hudCollision: return "预测碰撞位置"
        case .hudGeometric: return "几何接触参考"
        case .hudGrid: return "台面网格"
        case .hudAutoSnap: return "自动吸附"
        case .hudFit: return "恢复全桌"
        case .hudClearLines: return "清除全部辅助线"
        case .hudClearObjects: return "清空目标球"
        case .hudScoring: return "评分模式"
        case .hudLastScore: return "上杆走位评分"
        case .hudShotSettings: return "击球设置"
        case .hudRetryPrevious: return "重打上一杆"
        case .hudNextRack: return "换一局"
        case .hudEndGame: return "结束对局"
        case .hudGameEnded: return "对局已结束"
        case .hudCancelBreak: return "取消开球"
        case .hudRepeatBreak: return "重新开球"
        case .hudSameBreaker: return "原方重新开球"
        case .hudSwitchBreaker: return "换方重新开球"
        case .hudWarning: return "记警告"
        case .hudSwitch: return "换方"
        case .hudResolveBack: return "返回处理方式"
        case .hudFrameRate: return "渲染帧率"
        case .practiceMatchPath: return "轨迹走位"
        case .practicePlayPosition: return "自由走位"
        case .practicePathScoring: return "均分先汇总每题各轨迹的首答，再按题平均；跳过不计分，重打不覆盖首答。"
        case .practicePositionScoring: return "按实际停点的球距、出杆空间和角度评0–100分，越高越好；均分统计首答，本题均分包含重打。"
        case .practiceSeparationScoring: return "均分统计各题首答；本题均分统计本题历次出杆。重打不覆盖首答。"
        case .practiceManualHeight: return "自行调整高低杆"
        case .practiceManualSide: return "自行调整左右塞"
        case .practiceShots: return "击球设置"
        case .practiceManualHint: return "注：开启后会自动关闭对应的出题设置。"
        case .practiceFirstAngle: return "第一杆角度范围"
        case .practiceAngles: return "角度范围"
        case .practiceAnyAngle: return "综合 · 0–85°"
        case .practiceAny: return "综合"
        case .practiceCueDistance: return "母球到目标球"
        case .practicePocketDistance: return "目标球到袋口"
        case .practicePockets: return "目标袋类型"
        case .practiceRailDistance: return "目标球离库"
        case .practiceDistanceNote: return "母球距离按两球中心计算；距袋按目标球到有效进袋瞄点计算。半贴库指目标球表面离库不超过10厘米，贴库单独选择。"
        case .practiceFirstLayout: return "第一杆球形条件"
        case .practiceLayout: return "球形条件"
        case .practiceShort: return "短"
        case .practiceMiddle: return "中"
        case .practiceLong: return "长"
        case .practiceCueShort: return "短 · 0.30–0.60m"
        case .practicePocketShort: return "短 · 0.25–0.60m"
        case .practiceMiddleRange: return "中 · >0.60–1.20m"
        case .practiceLongRange: return "长 · >1.20–1.80m"
        case .practiceNearRail: return "半贴库"
        case .practiceFrozenRail: return "贴库"
        case .practiceRegenerate: return "重新生成"
        case .practiceChecking: return "正在检查球形条件…"
        case .practicePrepareFailed: return "暂时无法准备题目，请重试或调整条件。"
        case .practiceGrading: return "评级标准"
        case .practicePerfect: return "完美"
        case .practiceVeryGood: return "很好"
        case .practiceGood: return "好"
        case .practiceFair: return "一般"
        case .practicePoor: return "差"
        case .practiceVeryGoodRange: return "> 0.5 且 ≤ 1 mm"
        case .practiceGoodRange: return "> 1 且 ≤ 2 mm"
        case .practiceFairRange: return "> 2 且 ≤ 5 mm"
        case .practiceGradeDirection: return "厚、薄均按误差大小评级；直球显示左或右。"
        case .practiceScoreRules: return "统计规则"
        case .practiceGradeMethod: return "误差 ≤ 2 mm 计为答对。\n正确率和平均误差仅统计每题首次作答。"
        case .practiceGradeInvalid: return "方向反了、瞄错侧或未对准目标球时评为差，计为答错，不计入平均误差。"
        case .practiceAimErrors: return "瞄准误差说明"
        case .practiceAngleNote: return "观察母球、目标球和目标袋口，判断这一杆的切角并作答。提交后对照实际角度，找出自己的判断偏差。"
        case .practiceAimNote: return "转动方向尺，让母球瞄向你认为能进球的位置，再提交答案。对照目标瞄准点和实际瞄准线查看误差；不确定时可以先打开辅助，提交后也可以重打。"
        case .practiceAccuracyNote: return "按题目给出的球形和打点调整瞄准方向，将目标球打进指定袋口。击球后查看进球结果，再继续下一题。"
        case .practiceSeparationNote: return "观察目标路线，调整打点和杆速，让母球击中目标球后走出相近的轨迹。第一杆前可以对照中杆轨迹；击球后比较结果，也可以重打寻找更合适的杆法。"
        case .practiceTwoPathNote: return "对照目标路线调整打点和杆速，在打进第一颗球的同时让母球走出相近的轨迹。比较击球结果后可以重打，或切换目标路线继续练习。"
        case .practiceTwoPositionNote: return "观察第二颗球和它的指定袋口，再调整第一杆的打点和杆速。打进第一颗球的同时，把母球停在方便打第二颗球的位置，击球后查看走位得分。"
        case .practiceThreeNote: return "用前两杆完成两次连续走位。前两颗球同属全色或花色，第三颗为黑八；第一杆前为第二颗球选袋，第二杆前为黑八选袋，再调整打点和杆速，把母球停到适合下一杆的位置。两次走位得分取平均，重打不覆盖首答。"
        case .practiceGenericNote: return "按照当前球形和目标完成击球，查看结果后继续练习。"
        case .practicePresetHeight: return "系统指定高低杆"
        case .practicePresetSide: return "系统指定左右塞"
        case .practiceIncludeHeight: return "包含高低杆"
        case .practiceIncludeSide: return "包含左右塞"
        case .practiceQuestionOptions: return "出题设置"
        case .practiceTargetSpin: return "目标路线杆法"
        case .practicePresetHint: return "开启后会自动关闭对应的自行调整选项。"
        case .practiceTargetHint: return "仅筛选目标路线的杆法。练习时仍可自由调整打点和力度。"
        case .practicePlayStroke: return "击球过程"
        case .practiceDemo: return "演示"
        case .practiceDemoHint: return "首次提交前始终显示中杆参考。关闭播放会直接显示击球结果；已进行瞄准补偿。"
        case .practiceAnswered: return "已练题数"
        case .practiceFirstAnswerAverage: return "首答均分"
        case .practicePathsTried: return "路线练/总"
        case .practiceSkipped: return "跳过线/题"
        case .practiceScoredCount: return "评分题数"
        case .practiceValidRate: return "首杆有效率"
        case .practiceDifficulty: return "首杆均难度"
        case .practiceValidSamples: return "有效样本"
        case .practiceFirstShotAverage: return "首杆均分"
        case .practiceScoredQuestions: return "已评分题数"
        case .practiceSafetyAverage: return "防守均分"
        case .practicePocketed: return "进球数量"
        case .practicePocketRate: return "进球率"
        case .multiContinueRack: return "继续当前局"
        case .multiDailyLimit: return "多球走位每天可免费练习{amount}，所有玩法共用额度。"
        case .multiSessionEnd: return "本轮练习已结束"
        case .multiSessionPlayed: return "已练习{amount}。"
        case .multiProgress: return "第 {count} 局"
        case .multiRoundProgress: return "第 {index}/{count} 局"
        case .multiPlaceCue: return "母球自由球上手"
        case .multiRotationGoal: return "按号码顺序清台"
        case .multiSolids: return "己方全色 · 最后打黑八"
        case .multiStripes: return "己方花色 · 最后打黑八"
        case .multiRestartPrompt: return "重新开始这一局？"
        case .multiRetryShot: return "重打本杆"
        case .multiResumePractice: return "继续练习"
        case .multiCheckpointPrompt: return "练习进度尚未确认保存，仍要返回？"
        case .multiHandleIssue: return "继续处理"
        case .multiSaveFailed: return "练习进度未能保存，请重试。"
        case .multiQuotaFailed: return "暂时无法更新练习次数，请重试。"
        case .multiBankUnavailable: return "球形库暂时无法读取，请返回后重试"
        case .multiIncomplete: return "本杆未完成"
        case .multiScratch: return "母球落袋"
        case .multiLowest: return "未先碰最小号球"
        case .multiMiss: return "目标球未进"
        case .multiOneAtATime: return "请按号码顺序逐颗打进"
        case .multiEarlyEight: return "黑八提前落袋"
        case .multiWrongGroup: return "未先碰己方目标球"
        case .multiNoOwnBall: return "己方目标球未进"
        case .multiNextGone: return "下一球已不在桌上"
        case .multiNoScore: return "本杆位置不可评分"
        case .multiBlocked: return "下一球线路被遮挡"
        case .multiNoDirect: return "下一球无正向直击线路"
        case .multiCleared: return "已清台"
        case .multiAverage: return "已清台 · 平均走位 {score} 分"
        case .multiPositionScore: return "本杆走位 {score} 分"
        case .multiAngle: return "角度分"
        case .multiDistance: return "球距分"
        case .multiSpace: return "出杆空间分"
        case .multiDirection: return "分离方向系数"
        case .multiZeroScore: return "{reason}，本杆直接记0分。"
        case .multiNoComponents: return "未保存评分分项。"
        case .multiChooseFirst: return "请选择第一颗球"
        case .multiChooseFirstPocket: return "请选择第一颗球的袋口"
        case .multiChooseSecond: return "请选择第二颗球"
        case .multiChooseSecondPocket: return "请选择第二颗球的袋口"
        case .multiChooseThird: return "请选择第三颗球"
        case .multiFirstRequired: return "请先选择第一颗球"
        case .multiSecondRequired: return "请先选择第二颗球"
        case .multiEligible: return "请选择当前顺序中可用的己方球"
        case .multiOwnFirst: return "请选择己方目标球，黑八最后击打"
        case .multiOpponent: return "对方球，不可选择"
        case .multiEightLast: return "黑八，己方球清完后击打"
        case .multiOwn: return "己方球"
        case .multiEligibleNow: return "本轮可击打"
        case .multiPotted: return "已进袋"
        case .multiTarget: return "点选一颗目标球"
        case .multiPocket: return "点击袋口选择目标袋"
        case .multiFreeAim: return "点击桌面 / 球 / 袋口设定瞄准方向"
        case .multiSimulationFailed: return "本次模拟未完成，请调整击球参数后重试"
        case .multiNoPrediction: return "当前直进预测不可用，可调整方向或切换自由模式"
        case .multiImpossible: return "当前角度无法进袋"
        case .multiCut: return "当前角度无法进袋（切角过大）"
        case .multiCueInWay: return "母球挡住进球路线，无法进袋"
        case .multiStatus: return "多球走位状态"
        case .multiTargetStatus: return "目标球 {ball}，目标袋 {pocket}"
        case .multiPlanStatus: return "下一球 {ball}，袋口 {pocket}"
        case .multiThirdStatus: return "第三球 {ball}"
        case .multiScoredStatus: return "评分杆数 {count}"
        case .multiOnTable: return "在桌 {balls}"
        case .multiShootHint: return "按下击球，杆速条仅调整杆头速度"
        case .multiCalculatingShort: return "计算中"
        case .positionLoading: return "正在读取练习…"
        case .positionReviewLast: return "返回最后一题"
        case .positionPracticeAlert: return "练习提示"
        case .positionFinish: return "结束练习"
        case .positionQuestion: return "题目"
        case .positionQuestionNumber: return "第{count}题"
        case .positionAverage: return "均分"
        case .positionReference: return "参考"
        case .positionReferenceHint: return "中杆中力，无高低杆、无左右塞，杆速2.0"
        case .positionActual: return "实际"
        case .positionQuestionAverage: return "本题均分"
        case .positionLastScore: return "上杆得分"
        case .positionThisScore: return "本杆得分"
        case .positionRetryShort: return "重试"
        case .positionCannotPot: return "0分，无法进指定袋，请重打"
        case .positionCut: return "切角 {angle}°"
        case .positionCutMissing: return "切角 —"
        case .positionNoDirectRoute: return "无法进指定袋"
        case .positionObjectMiss: return "目标球未进指定袋"
        case .positionFirstMiss: return "第一球未进指定袋"
        case .positionWrongFirst: return "未先碰第一球"
        case .positionSecondMoved: return "碰动第二球"
        case .positionNextMiss: return "下一球无法直进指定袋"
        case .positionStartFailed: return "未能开始练习，请重试。"
        case .positionReferenceFailed: return "参考轨迹暂时无法生成，可重试或继续练习。"
        case .positionShotFailed: return "本杆未能完成，请重试。"
        case .positionRecordingLarge: return "本题的轨迹记录过大，请调整打点或力度后重试；尚未扣除题数。"
        case .positionSaveShotFailed: return "未能保存本杆，请重试保存；尚未扣除题数。"
        case .positionDemoFailed: return "示范暂时无法播放，请重试。"
        case .positionRestoreFailed: return "未能恢复本杆，请重试。"
        case .positionActionUnsaved: return "操作尚未保存，请重试。"
        case .positionNextFailed: return "暂时无法进入下一题，请重试。"
        case .positionUnsaved: return "练习尚未保存，请重试。"
        case .positionViewUnsaved: return "视图选择尚未保存，请重试。"
        case .positionOwnerChanged: return "账号已切换，请重新开始练习。"
        case .positionRefBlocked: return "中杆参考不可用，可调整打点后击球"
        case .positionRefUnavailable: return "中杆参考线路不可用"
        case .positionTipBlocked: return "当前打点受库边或球遮挡，请调整打点后击球。"
        case .positionRouteBlocked: return "当前线路无法进指定袋，请重打"
        case .positionPairPrompt: return "①进{first} · ②走{second}"
        case .positionPrevious: return "上杆"
        case .positionCurrent: return "本杆"
        case .positionShotScore: return "{shot}得分 {score} 分"
        case .positionShotFailure: return "{shot}得分 0.0 分 · {reason}"
        case .positionLegacyDifficulty: return "旧版难度 {value}"
        case .positionNoPath: return "{shot}无正向直击线路"
        case .positionPathIndex: return "轨迹: {index}/{total}"
        case .positionPathAverage: return "轨迹均分"
        case .contactInstructions: return "调整打点与力度，让第一球进指定袋，再让母球碰到第二球。两次碰球有先后，第一球落袋与K球的时刻不限。"
        case .contactMode: return "练习方式"
        case .contactRail: return "观察库次"
        case .contactRailOne: return "1库"
        case .contactRailTwo: return "2库"
        case .contactRailThree: return "3库"
        case .contactTiming: return "K球时机"
        case .contactBefore: return "入库前K"
        case .contactAfter: return "出库后K"
        case .contactPocket: return "第一球袋型"
        case .contactTolerance: return "模拟容错"
        case .contactForgiving: return "宽容"
        case .contactNormal: return "常规"
        case .contactSensitive: return "敏感"
        case .contactFilters: return "题目条件"
        case .contactFiltersNote: return "库次指观察的那一库，入库前与出库后均归该库。模拟容错用于比较参数敏感程度，不代表真人成功率。"
        case .contactHints: return "碰库提示"
        case .contactColors: return "库边颜色提示"
        case .contactPlayback: return "播放击球过程"
        case .contactPreparing: return "正在选题…"
        case .contactPrepareFailed: return "暂时无法准备练习，请重试。"
        case .contactRequiredOne: return "要求：一库"
        case .contactRequiredTwo: return "要求：两库"
        case .contactRequiredThree: return "要求：三库"
        case .contactPrompt: return "{rail} · ①进{pocket} · 母球K到②"
        case .contactPreviousResult: return "上杆结果"
        case .contactCurrentResult: return "本杆结果"
        case .contactWon: return "成功"
        case .contactLost: return "未成功"
        case .contactSuccess: return "进A并按要求K到B · 成功"
        case .contactIncomplete: return "击球计算未完成"
        case .contactMissed: return "未K到第二球"
        case .contactWrongRail: return "K球库次不符"
        case .contactWrongRailCount: return "K球库次不符（本杆：{count}库）"
        case .contactOtherRail: return "K球库次不符（本杆：0库）"
        case .contactWrongOrder: return "碰库顺序不符"
        case .contactUnknownRail: return "无法确认K球库次"
        case .contactFailure: return "{reason} · 失败"
        case .contactOutcome: return "{shot}：{result}"
        case .threeChooseNextPocket: return "请先选择下一球（{number}号）的目标袋口"
        case .threeFullTable: return "扩大窗口以显示完整球桌"
        case .threeStage: return "第{index}/2杆"
        case .threeFirstShot: return "首杆"
        case .threeShotScore: return "第{index}杆走位 {score} 分"
        case .threeEarlyBall: return "后续目标球提前落袋"
        case .threeWrongBall: return "未先碰当前目标球"
        case .tableWindowPlay: return "扩大窗口后继续击球"
        case .tableWindowSpace: return "当前空间无法完整放下球桌和操作控件。"
        case .tableEnlargeWindow: return "请扩大窗口"
        case .tableClearPrompt: return "清空桌面上所有球？"
        case .tableBreakView: return "开球视角"
        case .tableCloseTransparency: return "关闭透明度设置"
        case .tableFinishTransparency: return "完成透明度设置"
        case .tableOpaque: return "不透明"
        case .tableTransparent: return "全透明"
        case .positionQuestionAvgShort: return "本题均分"
        case .bankInstructions: return "调整方向、打点和杆速，让母球直接击中目标球，再让目标球按指定顺序碰库，翻进标记袋口。所有指定库都要经过，母球落袋或再次撞击目标球均失败。只统计每题首次作答，重打不改变成绩。"
        case .kickInstructions: return "调整方向、打点与力度，让母球按指定顺序先碰库，再碰到目标球。碰球后，母球或目标球至少有一球再次碰库；直接碰球、碰球后无球碰库或母球落袋均判犯规。"
        case .railPracticeHint: return "按指定库序完成即可，方向、打点和力度不限。只统计每题首次作答，重打不改成绩。"
        case .railPracticeCount: return "碰库次数"
        case .railPracticePocket: return "目标袋型"
        case .bankCorner: return "底袋"
        case .bankPocketHint: return "底袋指四个角袋。"
        case .bankWindow: return "扩大窗口后继续翻袋练习"
        case .bankSideTask: return "{count}库翻中袋 · 目标球按指定库序进入标记袋"
        case .bankCornerTask: return "{count}库翻底袋 · 目标球按指定库序进入标记袋"
        case .kickSingleTask: return "先碰指定库，再碰目标球"
        case .kickPairTask: return "按顺序碰前1库后碰目标球，末库可选"
        case .kickManyTask: return "按顺序碰前{count}库后碰目标球，末库可选"
        case .bankSuccess: return "按指定库序进袋 · 成功"
        case .kickSuccess: return "按指定库序解到目标球 · 成功"
        case .bankNotDirect: return "未直接击中目标球"
        case .bankDouble: return "再次撞击目标球"
        case .bankJaw: return "中途碰到袋角"
        case .bankCountMismatch: return "碰库次数不符"
        case .bankMissed: return "未进指定袋"
        case .kickNoContact: return "未解到目标球"
        case .kickDirect: return "犯规：未先碰库就碰球"
        case .kickUnknown: return "碰到了袋角或未识别的库边"
        case .kickNoRail: return "犯规：碰球后无球碰库"
        case .railRateShort: return "成功率"
        case .practiceHomeSearch: return "搜索练习"
        case .practiceHomeTopic: return "主题"
        case .practiceHomeSelectTopic: return "筛选主题"
        case .practiceHomeSelectedTopic: return "筛选主题，已选 {topic}"
        case .practiceHomeCushion: return "吃库"
        case .practiceHomeSafety: return "防守"
        case .practiceHomeControl: return "控球"
        case .practiceHomeAdvanced: return "进阶"
        case .practiceHomeStrategy: return "策略"
        case .practiceHomeBasicsHint: return "理解瞄准、旋转与进球空间"
        case .practiceHomeAccuracyHint: return "从判断角度到瞄准进球"
        case .practiceHomeControlHint: return "掌握母球碰撞、旋转与速度"
        case .practiceHomePositionHint: return "规划落点，练习连续衔接"
        case .practiceHomeAdvancedHint: return "练习翻袋、解球、K球与防守"
        case .practiceHomeStrategyHint: return "安排球序，权衡攻防与风险"
        case .practiceHomeRead: return "阅读"
        case .practiceHomeQuiz: return "答题"
        case .practiceHomeExplore: return "交互"
        case .practiceHomeTool: return "工具"
        case .practiceHomeLookup: return "速查"
        case .practiceHomeIntro: return "学习难度三星，入门"
        case .practiceHomeApplied: return "学习难度四星，应用"
        case .practiceHomeIntegrated: return "学习难度五星，综合"
        case .practiceHomeToolAX: return "工具，不评级"
        case .practiceHomeLookupAX: return "速查，不评级"
        case .practiceHomeUnlocked: return "{kind}，Pro 内容已解锁"
        case .practiceHomeLocked: return "{kind}，Pro 内容未解锁"
        case .practiceHomeCardLabel: return "{title}，{difficulty}，{subtitle}"
        case .practiceHomeNoMatch: return "没有找到相关练习"
        case .practiceHomeTopicHint: return "试试其他主题或浏览分类"
        case .practiceHomeSearchHint: return "试试其他关键词或浏览分类"
        case .practiceHomeBrowse: return "浏览全部练习"
        case .practiceHomeAiming: return "瞄准原理"
        case .practiceHomeAimingPrincipleCard: return "理解切角、厚薄与瞄准点的关系"
        case .practiceHomeMethods: return "瞄准方法"
        case .practiceHomeAimingMethodsCard: return "对比同一球形的三种瞄准方法"
        case .practiceHomeSpin: return "旋转与加塞"
        case .practiceHomeSpinAndEnglishCard: return "认识打点、旋转与母球走向"
        case .practiceHomeCorrection: return "瞄准修正"
        case .practiceHomeAimingCorrectionCard: return "观察力度与旋转造成的瞄准偏差"
        case .practiceHomeAimChart: return "瞄准点对照表"
        case .practiceHomeContactPointTableCard: return "按切角查瞄准点与接触点"
        case .practiceHomeFeel: return "浅谈凭感觉瞄准"
        case .practiceHomeBallFeelCard: return "用参照和练习建立瞄准感觉"
        case .practiceHomeTolerance: return "进球容错角"
        case .practiceHomePocketToleranceCard: return "摆球查看可进袋的方向范围"
        case .practiceHomeAngles: return "角度与瞄准"
        case .practiceHomeAngleDynamicCard: return "拖动球形观察切角与瞄准方向"
        case .practiceHomeGeometricQuizCard: return "看简图估切角，对照答案与误差"
        case .practiceHomeSceneAimingCard: return "在球桌场景中练习切角判断"
        case .practiceHomeAimPointTrainingCard: return "根据切角摆准假想球位置"
        case .practiceHomeAimPointSceneCard: return "在球桌上选准瞄准方向"
        case .practiceHomeAccuracyCard: return "调整瞄准与杆速，击球检验进袋"
        case .practiceHomeSeparationChart: return "分离角图谱"
        case .practiceHomeSeparationAngleAtlasCard: return "对比不同高低杆的母球路线"
        case .practiceHomeRailChart: return "加塞吃库图谱"
        case .practiceHomeCushionEnglishAtlasCard: return "对比不同左右塞的母球吃库路线"
        case .practiceHomeComposer: return "分离角与走位"
        case .practiceHomePositionPlayComposerCard: return "自由摆球试打，观察母球走位"
        case .practiceHomePositionPlaySolverCard: return "指定落位要求，求解击球方案"
        case .practiceHomePlanThreeCard: return "根据后两颗球倒推当前走位"
        case .practiceHomeSeparationPracticeCard: return "调整打点与力度，复现母球路线"
        case .practiceHomeTwoBallPracticeCard: return "打进第一球，为第二球留下位置"
        case .practiceHomeThreeBallPracticeCard: return "提前选袋，完成两杆走位衔接"
        case .practiceHomeMultiBallPracticeCard: return "规划球序，练习残局连续走位"
        case .practiceHomeSnakePracticeCard: return "按指定顺序连续进球与走位"
        case .practiceHomeCustom: return "自定义球形"
        case .practiceHomeCustomFormationPracticeCard: return "编辑保存球形，随时重复练习"
        case .practiceHomeBallExtractionCard: return "从照片还原球形，校准后推演"
        case .practiceHomeBatch: return "批量出片台"
        case .practiceHomeBatchDrillStudioCard: return "drill 截图 → 序列 → 素材"
        case .practiceHomeBankShotCard: return "摆球求解目标球翻库入袋"
        case .practiceHomeDiamondSystemCard: return "摆球求解母球绕库碰球"
        case .practiceHomeMasseJump: return "扎杆与跳球"
        case .practiceHomeMasseJumpCard: return "自由摆球，探索弧线、腾空与落台"
        case .practiceHomeBankPracticeCard: return "按指定库序将目标球翻进袋"
        case .practiceHomeKickPracticeCard: return "按指定库序让母球解到目标球"
        case .practiceHomeMassePracticeCard: return "绕过黑八，碰到目标后进球或吃库"
        case .practiceHomeJumpPracticeCard: return "越过黑八，碰到目标后进球或吃库"
        case .practiceHomeKBallPracticeCard: return "进球同时让母球碰到第二球"
        case .practiceHomeDefensePracticeCard: return "控制双方球位，限制对手进攻"
        case .theoryNaturalAngle: return "30° 法则"
        case .theoryNaturalAngleCard: return "理解自然滚动的碰后方向与条件"
        case .theoryStun: return "90° 法则"
        case .theoryStunCard: return "理解斯登击球的直角分离条件"
        case .theoryTangent: return "切线法则"
        case .theoryTangentCard: return "用切线建立母球碰后路线参照"
        case .theorySpeeds: return "母球速度分级"
        case .theorySpeedsCard: return "建立力度参照，按球形校准"
        case .theoryBackward: return "反向规划"
        case .theoryBackwardCard: return "从收尾球倒推球序与落位"
        case .theoryKeyBall: return "关键球原理"
        case .theoryKeyBallCard: return "识别关键球，安排收尾衔接"
        case .theoryClusters: return "球团管理"
        case .theoryClustersCard: return "判断球团处理时机与后续衔接"
        case .theoryRisk: return "风险报酬决策矩阵"
        case .theoryRiskCard: return "权衡成功收益与失败代价"
        case .theorySidespin: return "最少加塞原则"
        case .theorySidespinCard: return "按路线需要选择合适塞量"
        case .theorySafety: return "安全球三维度模型"
        case .theorySafetyCard: return "从距离、库位与障碍分析防守"
        case .theoryFlow: return "清台 5 步决策流程"
        case .theoryFlowCard: return "串起观察、规划、执行与复盘"
        case .theoryReference: return "清台速查手册"
        case .theoryReferenceCard: return "快速查阅控球与清台判断要点"
        case .snakeOrder: return "击球顺序"
        case .snakeLeftToRight: return "从左到右"
        case .snakeRightToLeft: return "从右到左"
        case .snakeByNumber: return "按号"
        case .snakeLeftInstructions: return "沿蛇彩球形连续进球，按所选的从左到右顺序完成全部目标球。每一杆都要为下一颗球留出合适的位置，练完后可以在最近练习中查看结果。"
        case .snakeRightInstructions: return "沿蛇彩球形连续进球，按所选的从右到左顺序完成全部目标球。每一杆都要为下一颗球留出合适的位置，练完后可以在最近练习中查看结果。"
        case .snakeNumberInstructions: return "沿蛇彩球形连续进球，按所选的按号顺序完成全部目标球。每一杆都要为下一颗球留出合适的位置，练完后可以在最近练习中查看结果。"
        case .snakeQuantity: return "数量"
        case .snakeRecent: return "最近练习 · 10次"
        case .snakeEmpty: return "暂无训练记录"
        case .snakeAttempt: return "{count}颗 · {mode}"
        case .snakeFailed: return "失败"
        case .snakeStartNew: return "开始新练习"
        case .snakeOtherBall: return "碰到非目标球"
        case .snakeNoContact: return "未碰到指定球"
        case .snakeEndedEarly: return "提前结束"
        case .snakeChanged: return "更换设置"
        case .snakeStatus: return "蛇彩练习状态"
        case .snakeNext: return "下一颗目标球为{number}号球"
        case .snakeAimPocket: return "瞄准袋口为{pocket}"
        case .snakePlaceCue: return "请先把母球摆上桌"
        case .snakeSetup: return "从下方球库摆球，点选目标球与袋口"
        case .goalMonthlyRate: return "本月达成率"
        case .goalDaysPerWeek: return "每周训练天数"
        case .goalRemindersOn: return "已开启"
        case .goalRemindersOff: return "未开启"
        case .goalReminderToggle: return "开启训练提醒"
        case .goalReminderTime: return "提醒时间"
        case .goalReminderDevice: return "仅在这台设备上提醒。按选定日期的当地时间提醒一次。"
        case .goalReminderRepeat: return "重复日期"
        case .goalReminderNext: return "下次提醒：{date}"
        case .goalNotificationsDenied: return "系统通知权限未开启"
        case .goalNotificationsAllowed: return "系统通知权限已开启"
        case .goalNotificationsOpen: return "前往系统设置"
        case .goalNotificationsPrompt: return "保存并开启提醒时，将请求系统通知权限。"
        case .goalReminderAlert: return "提醒设置"
        case .goalReminderAllow: return "请在系统设置中允许 {app} 发送通知，然后返回保存。"
        case .defenseMode: return "模式"
        case .defensePathMode: return "轨迹模式"
        case .defenseFreeMode: return "自由模式"
        case .defensePathNote: return "观察目标路线，自行调整方向、打点和力度。亮青虚线表示母球目标路线，玫红虚线表示目标球目标路线；实际母球碰前为白色实线、碰后为白色虚线，目标球实际路线使用球号色。击球后分别查看轨迹得分和防守效果。"
        case .defenseFreeNote: return "不提供参考轨迹，自行决定防守方式。按实际终局评估对方的进攻机会。"
        case .defenseQuestions: return "训练题数"
        case .defenseOne: return "单球 · 双方打8号"
        case .defenseTwoBlack: return "两球 · 我方8号／对方9号"
        case .defenseTwoOwn: return "两球 · 我方1号／对方8号"
        case .defenseThree: return "三球 · 我方1号／对方9号"
        case .defensePathFailed: return "本杆轨迹暂时无法显示，请重试。"
        case .defenseMissingAim: return "本题参考杆缺少击球方向"
        case .defensePrompt: return "先碰{own}号，合法防守 · 对方打{other}号"
        case .defenseEightDown: return "8号球进袋，本次防守结束"
        case .defenseOwnDown: return "我方球进袋，未完成纯防守任务"
        case .defenseWrongFirst: return "未先碰我方目标球"
        case .defenseNoRail: return "碰球后没有球碰库或进袋"
        case .defenseNoScore: return "未评分"
        case .defenseNoRoute: return "未找到可靠的进袋路线；不计均分"
        case .defenseInsufficient: return "评估信息不足；不计均分"
        case .defenseResult: return "{shot}：{result}"
        case .defenseScored: return "防守效果 {score} 分"
        case .defenseUnscored: return "未评分：{reason}"
        case .defenseMore: return "本题其他防守线路"
        case .defenseSharedBall: return "双方目标球"
        case .defenseOwnBall: return "我方目标球"
        case .defenseOpponentBall: return "对方目标球"
        case .defenseWindow: return "扩大窗口后继续防守练习"
        case .defenseAvg: return "防守均分"
        case .defenseSafety: return "防守"
        case .defensePath: return "轨迹"
        case .defenseSafetyAX: return "本杆防守 {score}"
        case .defensePathAX: return "本杆轨迹 {score}"
        case .defenseReferenceHint: return "播放本题目标线路；可在更多菜单查看其他防守线路"
        case .defenseSingleHint: return "播放本题目标线路"
        case .defenseChoose: return "选择防守线路"
        case .defenseRef: return "本题目标"
        case .defenseRoute: return "线路 {count}"
        case .defenseDemo: return "{route} · 母球{cue} · {number}号{object}"
        case .defenseNoRailHit: return "不吃库"
        case .defenseBottomLeft: return "下左长"
        case .defenseBottomRight: return "下右长"
        case .defenseTopLeft: return "上左长"
        case .defenseTopRight: return "上右长"
        case .defenseLeft: return "左短"
        case .defenseRight: return "右短"
        case .defenseRightLow: return "右下长"
        case .defenseRightHigh: return "右上长"
        case .defenseLeftLow: return "左下长"
        case .defenseLeftHigh: return "左上长"
        case .defenseBottom: return "下短"
        case .defenseTop: return "上短"
        case .defenseRefCue: return "目标母"
        case .defenseShotCue: return "实际母"
        case .defenseRefBall: return "目标{number}"
        case .defenseShotBall: return "实际{number}"
        case .defenseRefCueAX: return "目标母球路线"
        case .defenseShotCueAX: return "实际母球路线"
        case .defenseRefBallAX: return "目标{number}号球路线"
        case .defenseShotBallAX: return "实际{number}号球路线"
        case .manualDate: return "训练日期"
        case .manualDuration: return "训练用时"
        case .manualContentExample: return "例如：直线球、定杆和走位练习"
        case .manualContentTitle: return "训练内容"
        case .manualContentHint: return "简要记录练了什么，最多 100 字。"
        case .manualNotesOptional: return "训练心得（选填）"
        case .manualNotesPrompt: return "这次有什么收获？下次想注意什么？"
        case .manualEffect: return "补记计入训练天数和用时，不影响计划进度与成功率。"
        case .manualOldDate: return "这条记录已超出免费历史范围"
        case .manualSaveAnyway: return "仍然保存"
        case .manualOldDateMessage: return "保存后需开通 Pro 才能查看或编辑这条记录及心得。"
        case .manualInvalid: return "请填写训练内容和 1–1440 分钟的训练用时，并选择今天或以前的日期。"
        case .manualOwnerChanged: return "账号已变化，请返回后重新打开。"
        case .manualUnavailable: return "这条训练记录已不存在，请返回后重新查看。"
        case .startupPreparing: return "正在准备…"
        case .angleRecoveryBanner: return "练习记录提示"
        case .angleAnswerUnsaved: return "成绩未能保存。本题答案已保留，请重试。"
        case .angleActionUnsaved: return "本次操作未能保存，请重试。"
        case .retiredPracticeTitle: return "此练习入口已移除"
        case .retiredPracticeBody: return "返回练习页，选择「{practice}」继续练习。"
        case .practicePrompt: return "第{count}题 · {action} · {pocket}"
        case .practiceFinishUnsaved: return "练习未能保存，请重试结束。"
        case .accuracyRateShort: return "进球率"
        case .accuracyTipFree: return "打点可调"
        case .accuracyTipHeight: return "高低杆可调 · {fixed}"
        case .accuracyTipSide: return "左右塞可调 · {fixed}"
        case .accuracyNoSide: return "无侧塞"
        case .accuracyFixed: return "{tip}固定"
        case .accuracyAssigned: return "指定{tip}"
        case .accuracyClearance: return "指定{tip}（避让）"
        case .accuracySuccess: return "完成：{angle}度"
        case .accuracyWrongPocket: return "进错袋口"
        case .accuracyDirect: return "本题需要直接进袋"
        case .accuracyNoResult: return "本杆计算未完成，未计入成绩"
        case .accuracyLimit: return "今日题量已用完，可查看已完成的练习。"
        case .accuracyLimitSummary: return "今日题量已用完，请查看本轮总结。"
        case .accuracyAimBlocked: return "当前方向受库边或球遮挡，请调整瞄准方向。"
        case .accuracyShotUnsaved: return "本次击球未能保存，请重试。"
        case .accuracyIncomplete: return "本杆计算未完成，可重试同一杆。"
        case .accuracyReadFailed: return "练习暂时无法读取，请重试。"
        case .separationAdjust: return "调整打点和力度"
        case .separationReferenceFailed: return "参考轨迹暂时无法生成，请重试。"
        case .separationDemoFailed: return "示范暂时无法完成，请重试。"
        case .separationNoContact: return "未碰到目标球 · 无法评分"
        case .separationScoreLine: return "{shot}得分 {score}分"
        case .tolerancePocket: return "目标袋"
        case .toleranceMargin: return "容错角"
        case .toleranceBall: return "{number}号"
        case .toleranceChoose: return "点击袋口选择目标"
        case .toleranceAdd: return "从球库添加目标球"
        case .toleranceJaws: return "暂无直线管道；袋角附近暂无法评估"
        case .toleranceUnavailable: return "当前球位暂无法评估"
        case .accuracyCenterHeight: return "中杆"
        case .spatialRoute: return "上一杆路线"
        case .spatialDetails: return "上一杆详情"
        case .spatialNormal: return "正常速度"
        case .spatialSlow: return "1/4 慢放"
        case .spatialNoShot: return "暂无上一杆"
        case .spatialHeight: return "最高离台　{value} cm"
        case .spatialBlocked: return "球杆受阻，请调整打点、方向或抬杆角度"
        case .spatialLandingNone: return "首次落台　未发生"
        case .spatialLandingMarked: return "首次落台　已标记在台面"
        case .spatialPotted: return "进袋球　{balls}"
        case .spatialOutside: return "飞出台面　{balls}"
        case .spatialEmptyList: return "无"
        case .spatialBall: return "{number}号"
        case .spatialReturnCue: return "点“放回母球”后继续练习"
        case .spatialRackShort: return "重开"
        case .spatialClearPrompt: return "清空桌面？"
        case .spatialResetPrompt: return "恢复本页默认输入与显示？"
        case .spatialReadPath: return "上一杆轨迹无法读取，已保留原记录；当前球形仍可练习"
        case .spatialReadPractice: return "练习记录无法读取，已保留备份并载入示例"
        case .spatialReadLegacy: return "旧练习记录无法读取，已保留备份并载入示例"
        case .spatialInvalidLayout: return "球形记忆保存失败，请检查输入后重试"
        case .spatialSaveLayout: return "球形记忆保存失败，将在下次操作时重试"
        case .spatialSaveShot: return "上一杆保存失败，将在下次操作时重试"
        case .spatialIncomplete: return "本杆接触计算未完成，请调整参数后重试"
        case .spatialPlaybackFailed: return "无法播放本杆，请重试"
        case .spatialNoRoom: return "没有可用的母球位置，请调整球形后放回母球"
        case .spatialAngleLimit: return "本页抬杆上限为75°，重打已调整角度"
        case .spatialRecommendationFailed: return "本次未能推荐目标球，可点选桌上的球继续"
        case .spatialMasseGuide: return "调整方向、打点、杆速和抬杆角度，让母球沿弧线绕过黑八，先碰到目标球。目标球进入任意袋，或碰球后母球、目标球任一吃库即可成功。母球先吃库或先碰黑八都算失败。先碰目标球后再碰黑八不算犯规，但母球或黑八落袋、任意球飞出台面都算失败。每题只统计首答，重打不改成绩。成功或完成三次击打后可查看示范。"
        case .spatialJumpGuide: return "调整方向、打点、杆速和抬杆角度，让母球跳起越过黑八，先碰到目标球。目标球进入任意袋，或碰球后母球、目标球任一吃库即可成功。母球先吃库或先碰黑八都算失败。先碰目标球后再碰黑八不算犯规，但母球或黑八落袋、任意球飞出台面都算失败。每题只统计首答，重打不改成绩。成功或完成三次击打后可查看示范。"
        case .spatialDistance: return "母球与目标球距离"
        case .spatialMeters: return "{low}–{high} 米"
        case .spatialPosition: return "障碍位置"
        case .spatialPositionValue: return "距母球约 {value}%"
        case .spatialPositionHint: return "按母球至目标球线路的长度确定黑八位置。"
        case .spatialBlockage: return "遮挡档位"
        case .spatialBlockageValue: return "遮挡档位 {value}"
        case .spatialBlockageHint: return "数值越大，黑八越靠近直击线路；不是目标球可见面积的百分比。"
        case .spatialPlayerReplay: return "回放我的击球"
        case .spatialSpeed: return "杆速　{value} m/s"
        case .spatialElevation: return "抬杆　{value}°"
        case .spatialTipX: return "打点 · 横向　{x}"
        case .spatialTipY: return "打点 · 纵向　{y}"
        case .spatialObstacle: return "黑八障碍球"
        case .spatialCueOff: return "母球飞台"
        case .spatialObjectOff: return "目标球飞台"
        case .spatialEightPotted: return "黑八进袋"
        case .spatialEightOff: return "黑八飞台"
        case .spatialEightFirst: return "先碰到黑八"
        case .spatialEightTouched: return "碰到黑八"
        case .spatialMiss: return "未碰到目标球"
        case .spatialRailFirst: return "碰目标球前先吃库"
        case .spatialJumpFailed: return "未跳过障碍球"
        case .spatialMasseFailed: return "未形成扎杆弧线"
        case .spatialNoCompletion: return "碰球后未进袋或吃库"
        case .spatialUnconfirmed: return "本次未能完成计算，请重试"
        case .spatialStartFailed: return "暂时无法开始练习，请重试。"
        case .spatialDraftFailed: return "调整未能保存，请重试。"
        case .spatialDataFailed: return "本次击球数据未能确认，请重试计算"
        case .spatialCalculationFailed: return "本次击球未能完成计算，请重试计算。"
        case .spatialResultFailed: return "本次成绩未能保存，请重试。"
        case .spatialResave: return "本次成绩未能保存，请重试保存。"
        case .spatialStrokeFailed: return "本次击球未能保存，请重试。"
        case .spatialRetryFailed: return "暂时无法重打，请重试。"
        case .spatialFinishFailed: return "练习未能保存，请重试结束。"
        case .spatialDemoFailed: return "示范暂时无法完成，请重试"
        case .spatialDemoCameraFailed: return "示范视角暂时无法准备，请重试"
        case .spatialProgressFailed: return "练习进度未能保存，请重试。"
        case .spatialReviewFailed: return "暂时无法返回最后一题，请重试。"
        case .tutorialSidespinShort: return "小角度带塞"
        case .tutorialStraightShort: return "半台直线球"
        case .theoryT04Headline: return "把常用力度练成能重复的几档"
        case .theoryT04Intro: return "先分清轻、中、重，再逐渐熟悉中间的差别。每一档都要与实际球速和停位联系起来，出手时才有参照，而不是临时猜要用多大力。"
        case .theoryT04Caption: return "本页保留九档记法和 App 五档杆速作对照。档位是练习工具，不是所有球手、球台共用的固定标准。"
        case .theoryT04Why: return "为什么要收成几档"
        case .theoryT04Recall: return "面对一杆走位，先想它接近自己练熟的哪种力度，通常比从零开始估计更容易。反复打相同球形，记住母球经过哪里、停在哪里，再逐渐增加中间档，力度感觉就有了依据。"
        case .theoryT04Pace: return "回杆幅度和出杆节奏可以帮助重复速度，但同样的出杆长度也能打出不同速度。不要只追求杆走多长，更不要临近触球才突然加力。力度较大的球，同样需要稳定的打点和出杆方向。"
        case .theoryT04NineTitle: return "完整 9 档怎么记"
        case .theoryT04NineBody: return "九档记法：轻 1–3，中 4–6，重 7–9。这些数字表示相对轻重；熟悉后可以细调，不必给每一杆都报出一个精确档号。"
        case .theoryT04FiveTitle: return "用 App 五档比较速度变化"
        case .theoryT04FiveIntro: return "{app} 提供五个杆速参照，便于在同一球形中比较路线和远近。它们不与九档记法逐档对应，也不能直接换算成你在球台上的回杆长度。"
        case .theoryT04TipSpeed: return "杆头速度"
        case .theoryT04Uses: return "典型用途"
        case .theoryT04TableNote: return "表中是 App 的杆头速度。母球撞上目标球时，球速可能不同。精讲按未取整的杆速分档，表中的「中轻」在精讲里显示为「中 · 2.4 m/s」，「中重」显示为「中大 · 4.4 m/s」。选力度还要看距离、厚度、旋转和吃库。"
        case .theoryT04SoftUse: return "近距走位 / 防守"
        case .theoryT04MediumSoftUse: return "轻走位"
        case .theoryT04MediumUse: return "走位主力区"
        case .theoryT04MediumHardUse: return "中长台分离"
        case .theoryT04HardUse: return "长台 / 强分离"
        case .theoryT04Choose: return "台上怎么挑档：排除法"
        case .theoryT04See: return "看清速度画面"
        case .theoryT04SeeDetail: return "先确定母球路线和目标停球区域，再想相近球形里自己用过的力度。"
        case .theoryT04Upper: return "定上界"
        case .theoryT04UpperDetail: return "估计多大力度会走过目标区，或碰到不想碰的球与库边。"
        case .theoryT04Lower: return "定下界"
        case .theoryT04LowerDetail: return "估计多轻会停短，或无法完成所需吃库与旋转效果。"
        case .theoryT04Margin: return "选有余量的一档"
        case .theoryT04MarginDetail: return "比较上下限，尽量把停位安排在可接受区域内。若只容许极窄的力度变化，考虑换路线。"
        case .theoryT04Rhythm: return "用熟悉的节奏执行"
        case .theoryT04RhythmDetail: return "试运杆时体会所需速度，配合熟悉的回杆幅度。趴下后仍拿不准，就起身重新判断。"
        case .theoryT04Balance: return "能用较温和的力度完成路线时，通常没必要额外发力；但也不是越轻越好。速度会影响到球旋转、吃库和台呢偏移。选的是适合这条路线、自己又能稳定重复的力度。"
        case .theoryT04RailTitle: return "临近库边，比较两种停位办法"
        case .theoryT04RailChoice: return "想让母球停在库边附近，可以比较直接停住和吃库后停住。若直接停位稍一走长就会撞库，主动安排吃库可能更容易控制；但要确认反弹方向和下一杆角度仍合适。"
        case .theoryT04RailMargin: return "库边会改变速度和方向，也会受旋转影响。能否增加容错取决于具体路线，没有统一的距离门槛或“容错翻倍”。"
        case .theoryT04ImpactTitle: return "力度还会改变到球状态"
        case .theoryT04Impact: return "同一打点换了力度，母球到达目标球时的前后旋也可能不同。练停球或斯登时，要把距离、打点、力度一起核对，不能只记一档速度。"
        case .theoryT04Scope: return "什么时候这样用"
        case .theoryT04ScopeDetail: return "需要控制停位时，都可以用分档建立参照。先把几种常用力度练熟，再按需要细分；不必为了进阶而增加档数。换球台后，也要重新感受台呢和库边。"
        case .theoryT04Edges: return "体系外的两头"
        case .theoryT04Slow: return "极慢推杆防守，有时比最轻档还轻——落在分档下限之外，只能单独练手感。"
        case .theoryT04Spin: return "加塞吃库、强低杆等打法中，速度和旋转共同影响路线。分档仍可作起点，但不能只按档号推断最终停位。"
        case .theoryT04Rush: return "临到触球才突然加力"
        case .theoryT04RushFix: return "提前确定所需速度，用熟悉的幅度和节奏完成出杆。突然发力容易连打点和方向一起改变。"
        case .theoryT04Overshoot: return "怕不够就直接选最重档"
        case .theoryT04OvershootFix: return "先查路线需要多远、是否吃库和需要什么到球状态。只因担心不够就加大力度，可能把母球送过可接受区域。"
        case .theoryT04Excess: return "中段球也开大力"
        case .theoryT04ExcessFix: return "按这一杆的实际任务选力度。保留大力完成长距离或特定杆法的能力，也要练好轻力下的方向和打点。"
        case .theoryRelatedPages: return "相关页面"
        case .theoryT04Try: return "五档力度上手试"
        case .theoryT04TryDetail: return "{page}：同一杆换力度看母球多走多远"
        case .theoryT04Rolling: return "自然滚动时，方向参照与行进距离怎样配合"
        case .theoryT04Curve: return "检查母球碰后的起始方向与弯曲过程"
        case .theoryT04Height: return "换高低杆与力度，看碰后轨迹变化"
        case .theoryT04Close: return "把五档在演示页里打熟，比只看静图更有用。"
        case .theoryT04Chart: return "App 五档 · 杆头速度"
        case .theoryT04Reading: return "{level} {speed} 米每秒"
        case .theoryT04Summary: return "App 五档杆头速度：{readings}"
        case .theoryCommonMistakes: return "常见误区"
        case .theoryT04LevelSoft: return "轻"
        case .theoryT04LevelMediumSoft: return "中轻"
        case .theoryT04LevelMedium: return "中"
        case .theoryT04LevelMediumHard: return "中重"
        case .theoryT04LevelHard: return "大力"
        case .freePracticeTitle: return "自由击球"
        case .freeAnglesShort: return "分离角\n与走位"
        case .freeStatus: return "{title}状态"
        case .freeObjectCount: return "目标球{count}/2"
        case .freeRemaining: return "剩余 {count} 球"
        case .freeFoulCount: return "{count} 次犯规"
        case .freePlaceHint: return "点按或拖到台面摆球"
        case .freeBreakLocked: return "开球准备，不可选"
        case .freeBallQuantity: return "{count}颗"
        case .freeNextShort: return "下一杆"
        case .freeResetShort: return "重摆"
        case .freeDemoShort: return "击打"
        case .freeDemoOff: return "不可用"
        case .freeBreakingShort: return "开球中"
        case .freeCueScratch: return "母球进袋"
        case .freeAlreadyPotted: return "这颗球已进袋"
        case .freeCueLocked: return "当前不是自由球，母球不能移动"
        case .freeBehindLine: return "开球犯规后，请在线后摆放母球"
        case .freeBlockedSpot: return "此处不能放球，请移到台内空位"
        case .freeRemoved: return "已移回球库"
        case .freeIllegalBall: return "按当前规则不能打 {number} 号球"
        case .freeNoPlacement: return "本页从开球开始，不支持手动摆球"
        case .freeNewTarget: return "当前线路不可用，请重新选择目标球或袋口"
        case .freeSwitchWarning: return "切换玩法会放弃当前进度"
        case .freeSwitchConfirm: return "放弃并切换"
        case .freeRerackQuestion: return "重新开始这一局？"
        case .freeKeepPlaying: return "继续击球"
        case .freeChangePlayer: return "换方并获得全台自由球"
        case .freeDailyUsed: return "今日免费1局已用完 · 解锁 Pro 可继续开新局"
        case .freeDailyAvailable: return "每日免费1局 · 首次击球后计次"
        case .dynamicAimCorridor: return "瞄准管道"
        case .dynamicPotCorridor: return "进球管道"
        case .dynamicMultiple: return "多目标球模式"
        case .dynamicCut: return "切角"
        case .dynamicShift: return "横移"
        case .dynamicOffset: return "偏移"
        case .dynamicRatioAX: return "瞄准线横移量与球半径之比"
        case .dynamicShiftAX: return "瞄准线横移量"
        case .dynamicOffsetAX: return "接触点偏移量占球半径的百分比"
        case .dynamicThreeQuarter: return "3/4 球"
        case .dynamicHalf: return "半球"
        case .dynamicQuarter: return "1/4 球"
        case .dynamicThin: return "极薄球"
        case .dynamicDragHint: return "母球和目标球都可以拖动，指标实时联动"
        case .dynamicRailBlocked: return "库边阻挡，无法直接瞄准该袋"
        case .dynamicBallBlocked: return "有球遮挡进球路线"
        case .dynamicGridNearby: return "附近没有可用网格点，请先移开其它球。"
        case .dynamicGridFull: return "可用网格点不足，球形保持不变。"
        case .dynamicGridGenerate: return "暂时无法生成合法网格球形。"
        case .dynamicGridAssign: return "暂时无法分配合法网格点，设置和球形保持不变。"
        case .dynamicGridSnap: return "球形暂时无法吸附，已保留原位并关闭吸附。"
        case .freeNoOverlap: return "厚薄 —"
        case .freeCurrentPlayer: return "轮到 {player}"
        case .freeSystemRunout: return "{game}清台（系统开球）"
        case .freeFouls: return "犯规{count}次"
        case .dailyRulePlayerAStarts: return "对局开始：玩家 A 先击球"
        case .dailyRuleSolid: return "全色"
        case .dailyRuleStripe: return "花色"
        case .dailyRuleEight: return "8 号"
        case .dailyRuleOpen: return "开放局"
        case .dailyRuleOpenHint: return "开放局，进球后定组"
        case .dailyRuleSolidsEight: return "全色 · 黑八"
        case .dailyRuleStripesEight: return "花色 · 黑八"
        case .dailyRuleVisit: return "第{count}次上手"
        case .dailyRuleVisitFirst: return "第{count}次上手 · 先碰{ball}号"
        case .dailyRuleLegacy: return "旧规则 · {turn}"
        case .dailyRuleWithHand: return "{turn} · 自由球"
        case .dailyRuleWithHead: return "{turn} · 线后自由球"
        case .dailyRuleHand: return "自由球"
        case .dailyRuleHeadHand: return "线后自由球"
        case .dailyRuleTakeHand: return "接受球形，全台自由球"
        case .dailyRuleTakeHere: return "接受球形，原位击球"
        case .dailyRuleTakeHead: return "接受球形，线后自由球"
        case .dailyRuleEightOut: return "中八清台"
        case .dailyRuleRun: return "开球清台"
        case .dailyRuleAutoRun: return "一次上手清台（系统开球）"
        case .dailyRuleLater: return "接续清台"
        case .dailyRuleCombo: return "组合进9完成"
        case .dailyRuleNineBreak: return "开球进9完成"
        case .dailyRuleAutoNine: return "系统开球进9"
        case .dailyRuleCompleted: return "本局已完成"
        case .dailyRuleEnded: return "本局已结束"
        case .dailyRuleDecideBreak: return "请先选择开球犯规的处理方式"
        case .dailyRuleCrossFailed: return "线后自由球未合法越线"
        case .dailyRuleCrossFirst: return "线后自由球须先越过开球线再碰目标球"
        case .dailyRuleEightLegal: return "8 号合法落袋，完成今日清台"
        case .dailyRuleOpenEight: return "开放局进 8 号"
        case .dailyRuleGroupLeft: return "本组球未清空"
        case .dailyRuleEarlyEightEnd: return "8 号提前落袋（{reason}），本局结束"
        case .dailyRuleContinueHand: return "犯规：{reason}，自由球继续"
        case .dailyRuleAssign: return "已定组：{group}"
        case .dailyRuleContinue: return "继续击球"
        case .dailyRuleFoulNine: return "犯规进 9 号（{reason}），本局结束"
        case .dailyRuleNineLegal: return "9 号合法落袋，完成今日清台"
        case .dailyRuleNoBall: return "空杆：未触任何球"
        case .dailyRuleIllegalFirst: return "首触球不合法"
        case .dailyRuleNoRail: return "触球后无球碰库"
        case .dailyRuleCueOff: return "白球离台"
        case .dailyRuleTargetOff: return "目标球离台"
        case .dailyRuleIllegalEight: return "尚未允许先碰黑八"
        case .dailyRuleFirstSolid: return "先碰到全色球"
        case .dailyRuleFirstStripe: return "先碰到花色球"
        case .dailyRuleFirstInvalid: return "先碰到非法目标球"
        case .dailyRuleShouldHit: return "应先碰{ball}号球"
        case .dailyRuleTurnSolid: return "轮到全色"
        case .dailyRuleTurnStripe: return "轮到花色"
        case .dailyRuleTurnOpen: return "换手，球局仍开放"
        case .dailyRuleVisitOver: return "本次上手结束"
        case .dailyRuleFoul: return "犯规：{reason}。{turn}，{placement}"
        case .dailyRuleFoulRespot: return "犯规：{reason}，{balls}号已重置。{turn}，{placement}"
        case .dailyRuleClearSolid: return "全色完成清台"
        case .dailyRuleClearStripe: return "花色完成清台"
        case .dailyRuleClearOwn: return "本方完成清台"
        case .dailyRuleEightOff: return "黑八离台"
        case .dailyRuleEightOffEnd: return "黑八离台，本局结束"
        case .dailyRuleEightEarlyEnd: return "黑八提前落袋，本局结束"
        case .dailyRuleEightFoulEnd: return "黑八落袋同时犯规：{reason}，本局结束"
        case .dailyRuleGroupContinue: return "已定组：{group}，继续击球"
        case .dailyRuleMissOpen: return "未进球，换手；球局仍开放"
        case .dailyRuleCrossGroup: return "跨组传进，尚未定组，换手"
        case .dailyRuleGroupEmpty: return "{group}已清空，下一杆击打黑八"
        case .dailyRuleMissTurn: return "未进球，{turn}"
        case .dailyRuleMissOwn: return "未进本组球，{turn}"
        case .dailyRuleBreakRepeat: return "再次未满足开球碰库要求"
        case .dailyRuleBreakRepeatEnd: return "再次未满足开球碰库要求，本局结束"
        case .dailyRuleBreakRail: return "开球未满足碰库要求"
        case .dailyRuleBreakChoice: return "开球未满足碰库要求，请选择处理方式"
        case .dailyRuleBallOff: return "球离台"
        case .dailyRuleBreakStart: return "母球未在线后开球"
        case .dailyRuleBreakFoulChoice: return "开球犯规：{reason}，黑八已重置，请选择继续方式"
        case .dailyRuleBreakDry: return "开球未进球，换手；球局仍开放"
        case .dailyRuleRespotContinue: return "黑八已重置，继续击球；球局仍开放"
        case .dailyRuleOpenContinue: return "继续击球；球局仍开放"
        case .dailyRuleMissVisit: return "未进球，本次上手结束；开始第{count}次上手"
        case .dailyRuleDryVisit: return "开球未进球，开始第{count}次上手"
        case .dailyRuleAutoContinue: return "系统开球完成，继续击球"
        case .dailyRuleBreakContinue: return "开球完成，继续击球"
        case .dailyRuleAlreadyIn: return "这颗球已进袋"
        case .dailyRulePlayEight: return "本组已清空，请击打黑八"
        case .dailyRuleFinishGroup: return "先打完{group}球，再打黑八"
        case .dailyRuleChooseGroup: return "请先击打{group}球"
        case .dailyRuleChooseOpen: return "尚未定组，请选全色或花色球"
        case .dailyRuleNoTarget: return "当前没有可选目标球"
        case .dailyRuleFirstCombo: return "先碰{ball}号球，可组合进9"
        case .dailyRuleChooseFirst: return "请先碰{ball}号球"
        case .dailyRulePlayerA: return "玩家 A"
        case .dailyRulePlayerB: return "玩家 B"
        case .dailyRulePlayerGroup: return "{player}·{group}"
        case .dailyRuleVs: return "{first} vs {second}"
        case .dailyRuleWinner: return "{player} 胜"
        case .dailyRuleOpenFirst: return "开放局首触 8 号"
        case .dailyRuleOwnCleared: return "本方球已清空，须首触 8 号"
        case .dailyRuleWrongGroup: return "首触非本方球（{group}）"
        case .dailyRuleOwnLeft: return "本方球未清空"
        case .dailyRuleBareFoul: return "犯规"
        case .dailyRuleEightWinner: return "8 号落袋（{reason}）：{player} 胜"
        case .dailyRuleRunWinner: return "清台成功：{player} 胜"
        case .dailyRulePlayerHand: return "犯规（{reason}）：{player} 自由球"
        case .dailyRulePlayerHandMove: return "犯规（{reason}）：{player} 自由球；自由球：可任意拖放母球"
        case .dailyRulePlayerContinue: return "{player} 进球，继续击球"
        case .dailyRulePlayerNext: return "未进球，轮到 {player}"
        case .dailyRulePointLabel: return "{player} {points} 分"
        case .dailyRulePointsWin: return "{player} 胜（{a}:{b}）"
        case .dailyRulePointsDraw: return "和局（{a}:{b}）"
        case .dailyRulePointsBoard: return "追分 {a}:{b}"
        case .dailyRuleLowest: return "首触非最小号（应打 {ball} 号）"
        case .dailyRulePointsAdded: return "{player}，+{points} 分，继续击球"
        case .dailyRulePrepare: return "准备每日清台"
        case .dailyRuleRespot: return "线后目标球已重置：{ball}号"
        case .dailyRuleWithRespot: return "{result}；{respot}"
        case .dailyRuleHandleBreak: return "请先处理开球犯规"
        case .dailyRuleVisitOne: return "{count}杆"
        case .dailyRuleVisitMany: return "{count}杆"
        case .dailyRuleShotOne: return "击球{count}次"
        case .dailyRuleShotMany: return "击球{count}次"
        case .dailyRuleDoneToday: return "今日已清台"
        case .dailyRuleBreakFoul: return "开球犯规"
        case .dailyRuleBreakMoving: return "开球未完全停稳，请重新开球"
        case .dailyRuleBreakIncomplete: return "开球事实不完整，请重新开球"
        case .dailyRuleBreakTerminal: return "终局球开球落袋，请手动重新开球"
        case .dailyRuleBreakCue: return "母球已补回开球区，开始清台"
        case .dailyRuleBreakReady: return "开球完成，开始清台"
        case .dailyRuleRacked: return "已重新摆架，请调整后开球"
        case .dailyRuleNoScore: return "本局无可评分杆"
        case .dailyRuleMeanOne: return "平均走位 {score} 分 · 计分 {count} 杆"
        case .dailyRuleMeanMany: return "平均走位 {score} 分 · 计分 {count} 杆"
        case .dailyRuleNoRest: return "本杆未评分 · 缺少停稳球位"
        case .dailyRuleNoPocket: return "本杆未评分 · 缺少落袋记录"
        case .dailyRuleFirstMissed: return "第一球未进"
        case .dailyRuleTurnChanged: return "本杆换手"
        case .dailyRulePositionReason: return "本杆走位 {score} 分 · {reason}"
        case .dailyRuleBreakAim: return "拖屏调方向 · 拖母球定开球点 · 点「开球」散局"
        case .dailyRuleBreakAim2D: return "瞄准轮调方向 · 2D摆开球点 · 点「开球」散局"
        case .dailyRuleBreakPaused: return "开球已暂停 · 保留原球形与参数"
        case .dailyRuleBreakCalculating: return "开球计算中…"
        case .dailyRuleBreakFailed: return "本次开球模拟未完成，请调整击球参数后重试"
        case .dailyRuleStroking: return "运杆…"
        case .dailyRuleBreaking: return "开球中…"
        case .dailyRuleSettled: return "已停稳"
        case .dailyRuleVoid: return "8 号开球落袋（按规则废局）· 可换一局重开"
        case .dailyRuleBreakScratch: return "母球进袋（刮杆）· 已补回开球区"
        case .dailyRuleAfterBreak: return "{settled} · 点「完成」进入击打，或「重开」换局"
        case .dailyRuleBreakHelp: return "摆架后可在开球区拖动母球，点「开球」真实物理散局。"
        case .dailyRulePalette: return "球库区域"
        case .boardReadFailed: return "未能恢复上次球形，请重试或恢复默认球形。"
        case .boardSaveFailed: return "当前球形未能保存，请重试。"
        case .boardBackupFailed: return "未能保留原球形，尚未恢复默认，请重试。"
        case .boardResetPrompt: return "恢复默认球形？"
        case .boardBackupAndReset: return "保留原记录并恢复默认"
        case .boardExitPrompt: return "当前球形尚未保存，仍要返回？"
        case .theoryOriginalArticle: return "正文和图说以简体中文显示。"
        case .theoryLinkSpinChange: return "看分离角怎么随杆法变"
        case .theoryLinkShotPath: return "{page}：换杆法看母球碰后走向"
        case .theoryLinkStunAngle: return "到球时几乎没有前后旋，用近似 90° 判断分离方向"
        case .theoryLinkTangentFollow: return "先找切线参照，再理解前旋如何改变路线"
        case .theoryLinkTipHeight: return "同一杆换高低杆，看碰后轨迹怎么从切线偏开"
        case .theoryLinkAim: return "厚度、假想球与切角怎么对上"
        case .theoryLinkTangentPosition: return "看切线怎么变成走位"
        case .theoryLinkTangentCenter: return "理解垂直方向，并从母球中心判断路线"
        case .theoryLinkRollingAngle: return "自然滚动时，相对碰前方向估计偏折"
        case .theoryLinkSpinAtContact: return "区分到球时的斯登、前旋与后旋"
        case .theoryLinkEightHeights: return "同一杆换 8 档高低杆，看碰后轨迹怎么从切线偏开"
        case .theoryLinkRollingRange: return "自然滚动特例：合适厚度里碰后偏约 30°"
        case .theoryLinkIdealStun: return "理想斯登时，两球出射方向相差 90°"
        case .theoryLinkIdentifySpin: return "先认清到球时的旋转"
        case .theoryLinkSpinEffects: return "{page}：斯登、前旋和后旋怎样影响碰后路线"
        case .theoryLinkAimEffects: return "挤偏、弧线、投掷在击球面上怎么对上"
        case .theoryLinkSideRebound: return "真要用塞吃库时，内侧外侧怎么改反弹"
        case .theoryLinkTangentGuide: return "判断碰后路线的几何参照"
        case .theoryLinkRiskQuestions: return "用三问比较进攻与防守"
        case .theoryLinkRiskDetail: return "{page}：进得了吗、走得到位吗、代价扛得住吗"
        case .theoryLinkKeepKey: return "选择并保留容易衔接收尾的球"
        case .theoryLinkPlanCluster: return "规划中提前考虑问题球和处理时机"
        case .theoryLinkPositionZone: return "标落位区时，切线告诉你母球碰后会先往哪走"
        case .theoryLinkPlanBack: return "倒推流程怎么走"
        case .theoryLinkPlanBackDetail: return "{page}：从最后一颗往回推到当前一杆"
        case .theoryLinkKeepOptions: return "给关键衔接保留通道和保险球"
        case .theoryLinkFinishRisk: return "把收尾收益与失误代价一起比较"
        case .theoryLinkHanger: return "自然滚动时，估计袋口球的碰后方向"
        case .theoryLinkBreakoutChoice: return "比较碰开后的收益与代价"
        case .theoryLinkBreakoutRisk: return "{page}：把进球、走位和失败后果一起考虑"
        case .theoryLinkBreakoutOrder: return "把处理问题球的机会放进顺序里"
        case .theoryLinkKeepFinish: return "处理球团时保留收尾所需的衔接"
        case .theoryLinkClusterSafety: return "没有清台路线时，看看球团的防守价值"
        case .theoryLinkReliableSpeed: return "选足够完成任务、又容易重复的力度"
        case .theoryLinkSafetyFactors: return "从距离、库位和障碍比较防守方案"
        case .theoryLinkWorthRisk: return "哪一颗球值得为它冒风险"
        case .theoryLinkSafetyOutcome: return "比较进攻与防守的后果"
        case .theoryLinkUseCluster: return "进攻时球团是问题，防守时是障碍维资源"
        case .theoryLinkInitialPath: return "优先控母球时，切线告诉你碰后先往哪走"
        case .theoryLinkMatchSpeed: return "把预期落点换成可重复的力度"
        case .theoryLinkOnePage: return "把五步压成一页带上场"
        case .theoryLinkReviewTime: return "{page}：上场前 5 分钟过一遍"
        case .theoryLinkAssess: return "第 3 步的三问怎么答"
        case .theoryLinkOrder: return "第 2 步的队列怎么从最后一颗往回排"
        case .theoryLinkProtect: return "队列里最该保护的是哪两颗"
        case .theoryLinkTiming: return "为问题球安排合适的处理时机"
        case .theoryLinkSafetyOption: return "把防守作为具体方案一起比较"
        case .theoryLinkSpinGeometry: return "用几何参照配合到球时旋转判断路线"
        case .theoryLinkEliminate: return "第 4 步再定速度：用排除法挑档"
        case .theoryLinkCompensate: return "确认加塞用途与所需补偿"
        case .theoryLinkRoutine: return "把顺序练成习惯"
        case .theoryLinkRoutineDetail: return "{page}：每一步做什么、交出什么"
        case .theoryQuickFlow: return "扫桌 → 规划 → 评估 → 执行 → 复盘；先想清打法，打完按实际角度和通道更新计划"
        case .theoryQuickT01: return "到球时自然滚动、约 1/4–3/4 球厚度，母球稳定后的方向相对入射方向偏约 30°；不是从出手起一直走直线"
        case .theoryQuickT02: return "到球时没有前后旋的斯登击球，理想模型中两球出射方向相差 90°；实际偏差不是固定 85°"
        case .theoryQuickT03: return "切线垂直于碰撞时连心线；理想斯登时母球沿平行于切线的方向离开，前后旋会改变后续路线"
        case .theoryQuickT04: return "9 档是建立力度参照的方法；用稳定的运杆幅度与节奏练习，按球形和台况校准，不能直接当成到球速度"
        case .theoryQuickT09: return "先看不加左右塞的路线；加塞要有明确用途，并综合考虑挤偏、弧线和投掷。能用较少的塞量完成，就不必多加"
        case .theoryQuickT05: return "从最后一颗的落位区往回找衔接；可从三杆练起，每杆检查角度和通道，变化影响后续时就调整"
        case .theoryQuickT06: return "关键球为收尾安排母球，关键球二衔接关键球；分别检查可达、角度、备用路线和碰球风险，再连起来验证"
        case .theoryQuickT07: return "尽早识别问题球，选好处理时机；找顺路碰球的机会和保险球，用足够打开所需通道的力度"
        case .theoryQuickT08: return "一起看进球把握、走位把握和失败代价，再与其他进攻及防守比较；没有通用概率及格线"
        case .theoryQuickT10: return "从距离、库位和障碍检查防守；数量不等于质量，还要看执行把握和对手实际的应对路线"
        case .theoryT01PracticeNote: return "这一条还没有绑定专门的跟练题目，先用上面的演示页换着杆法看母球怎么走最直接。"
        case .theoryT02PracticeNote: return "在演示页对比斯登与自然滚动，再到球台上核对：同一条进球线，母球为什么会走向不同的位置。"
        case .theoryT09PracticeNote: return "练习时选同一个球形，对比不加塞和少量加塞的路线，记录进球与落位是否都能重复。"
        case .theoryT05PracticeNote: return "练习时先说出计划的顺序和落位区，打完再比较实际结果。先把短段衔接做稳定，再增加规划长度。"
        case .theoryT06PracticeNote: return "练习收尾时，先选关键球和前一颗，说明各自需要的落位区，再检验两段衔接能否重复完成。"
        case .theoryT07PracticeNote: return "练习时先说明要打开哪条通道、碰开后准备打谁，再观察实际结果，逐步熟悉接触位置与力度的配合。"
        case .theoryT08PracticeNote: return "复盘一杆球时，分别记录当时的判断、实际结果和可选方案。判断合理仍可能失误，偶然打进也不代表原来的选择最好。"
        case .theoryT10PracticeNote: return "练习时先定一个明确的防守目标，打完站到对手的位置检查效果。能稳定做成后，再练加入第二种限制。"
        case .theoryFlowPracticeNote: return "先在练习局里说出每一步的判断，打完核对结果。熟悉后逐渐缩短思考时间，保留重要检查。"
        case .theoryQuickRefPracticeNote: return "这一页是速记，不替代逐条细读：先把三问和五步走顺，再回头补几何与力度的细节。"
        case .theoryIndexTitle: return "球理"
        case .theoryIndexGuide: return "怎么用这一栏"
        case .theoryIndexIntro: return "这里按主题排好了打球时真正会用到的球理：先看碰撞与瞄准，母球碰到目标球以后往哪走；再看杆法与力度如何改写走位；最后是选球与安全球的决策。每篇都给一句话结论、直觉解释、适用边界和常见误区。"
        case .theoryIndexSoonHelp: return "标「即将上线」的条目正在制作中，暂时点不开。"
        case .theoryIndexSoon: return "即将上线"
        case .theoryIndexUpcoming: return "{title}，即将上线"
        case .theoryGroupCollision: return "碰撞与瞄准"
        case .theoryGroupCollisionHint: return "母球碰到目标球以后会往哪走"
        case .theoryGroupSpin: return "旋转与走位"
        case .theoryGroupSpinHint: return "杆法与力度怎么改变走位"
        case .theoryGroupTactics: return "战术与决策"
        case .theoryGroupTacticsHint: return "这一杆该打哪颗、该不该打"
        case .theoryGroupFlow: return "流程与速查"
        case .theoryGroupFlowHint: return "上台以后按什么顺序想，以及一页速查"
        case .theoryIndexT01: return "到球时自然滚动，约 1/4–3/4 球厚度（切角约 14°–49°），母球碰后稳定方向相对入射方向偏约 30°"
        case .theoryIndexT02: return "到球时没有前后旋的斯登击球，理想模型中两球分离角为 90°"
        case .theoryIndexT03: return "切线垂直于碰撞时的两球连心线，是理想斯登出射方向的参照；前后旋转会改变后续路线"
        case .theoryIndexT04: return "用 9 档建立力度参照，配合稳定的运杆幅度与节奏，再按球形和台况校准"
        case .theoryIndexT09: return "加塞先有明确用途，再综合考虑挤偏、弧线和投掷，用足够完成任务的塞量"
        case .theoryIndexT05: return "从最后一颗球需要的落位区倒推，寻找当前路线与收尾的衔接"
        case .theoryIndexT06: return "关键球为最后一颗安排母球位置，前一颗还要为关键球留出合适角度"
        case .theoryIndexT07: return "尽早识别妨碍计划的球团，结合碰球机会、保险球和后续路线选择处理时机"
        case .theoryIndexT08: return "用三问一起看进球把握、走位把握和失败代价，再比较进攻与防守"
        case .theoryIndexT10: return "从距离、库位和障碍球检查防守，再看执行把握与对手的应对，不能只按维度数量评质量"
        case .theoryIndexFlow: return "从上台观察到打完复盘，按顺序检查，并随实际球形调整计划"
        case .theoryIndexQuickRef: return "快速回看碰撞、控制与战术要点，带着适用条件使用"
        case .composerDiscardOne: return "清空桌面将丢弃录制中的 {count} 杆。"
        case .composerDiscardMany: return "清空桌面将丢弃录制中的 {count} 杆。"
        case .composerTryoutInfo: return "试打说明"
        case .composerFirstUse: return "拖球摆位 · 设置中切换模式 · 点主按钮试打"
        case .composerMode: return "击球模式"
        case .composerSequence: return "序列"
        case .composerFree: return "自由"
        case .sequenceAim: return "进袋 · {number}号球 → {pocket}"
        case .sequenceTarget: return "打 {number} 号"
        case .sequenceFinished: return "序列演示完成"
        case .sequencePreview: return "序列预览"
        case .sequencePreviewDone: return "序列预览完成"
        case .sequenceCannotContinue: return "当前球位无法接续，请选择其他杆"
        case .sequenceUnavailable: return "本杆暂无法演示，请选择其他杆"
        case .sequenceSkipped: return "本杆无可行解，已跳过"
        case .sequenceCueScratch: return "原第 {count} 杆母球落袋，无台面落点"
        case .sequenceCueMissing: return "原第 {count} 杆未记录母球落点"
        case .sequenceMissingTarget: return "原第 {count} 杆目标球不在台上，请重新选择目标球"
        case .sequenceImported: return "第 {index}/{count} 杆 · 已带入原参数，可微调后击球"
        case .sequenceReplaying: return "回放上一杆…"
        case .sequenceRackReady: return "开球散局已落座 · 可直接编排击打"
        case .sequenceFreeReady: return "自由球轨迹已就绪"
        case .sequenceComboReady: return "传球路线 · 轨迹已就绪"
        case .sequencePositionReady: return "进袋 · 母球走位已就绪"
        case .sequenceMiss: return "未进袋（试试加大力度或换角度更小的袋口）"
        case .sequenceBlocked: return "未进袋 · {number} 号球挡住线路（已如实模拟）"
        case .sequencePotted: return "自由球 · {balls} 号进袋"
        case .sequenceLimit: return "本页最多摆 {count} 颗目标球"
        case .tryoutGoal: return "局面目标"
        case .tryoutFocus: return "训练重点"
        case .tryoutSetup: return "参考打法"
        case .tryoutPot: return "把目标球打进{pocket}"
        case .tryoutFollow: return "按本球形示范练习"
        case .tryoutPractice: return "按视频示范球形自由练习"
        case .tryoutContinuous: return "共 {count} 杆，按顺序接续完成"
        case .tryoutRepeat: return "共 {count} 杆示范，各杆按示范摆位练习"
        case .tryoutShotCount: return "共 {count} 杆示范"
        case .sequenceShooting: return "击球中…"
        case .quizStatsReset: return "重置统计"
        case .quizResetWarning: return "将清空本页练习次数、正确率与平均误差，此操作不可撤销。"
        case .quizAttempts: return "次数"
        case .quizPercent: return "正确率"
        case .quizAverage: return "平均"
        case .quizLeft: return "剩余"
        case .quizShuffle: return "换题"
        case .quizHideGuide: return "隐藏参考"
        case .quizShowGuide: return "显示参考"
        case .quizEstimate: return "估算角度"
        case .quizRange: return "范围 0° – 90°"
        case .quizRound: return "本轮表现"
        case .quizRecentOne: return "最近 {count} 题"
        case .quizRecentMany: return "最近 {count} 题"
        case .quizFirstStep: return "先判断大致角度，再点击答题"
        case .quizReviewHint: return "答题后，在这里回看你的估角与偏差。"
        case .quizCompare: return "估角 → 实际"
        case .quizDifference: return "偏差"
        case .quizReview: return "第{index}题，估角{guess}度，实际{actual}度，{difference}"
        case .quizExact: return "无偏差"
        case .quizTiny: return "误差 <0.1°"
        case .quizHigh: return "偏大 {value}°"
        case .quizLow: return "偏小 {value}°"
        case .quizAccurate: return "精准"
        case .quizClose: return "接近"
        case .quizOff: return "偏差较大"
        case .quizResult: return "你答了 {guess}°，实际是 {actual}°"
        case .quizError: return "误差 {value}°"
        case .sequenceModeFree: return "自由模式"
        case .sequenceModePocket: return "进袋模式"
        case .sequenceSelectFirst: return "请先选择目标球"
        case .sequenceNoLine: return "当前线路无法直进，已切到自由模式"
        case .sequenceNoPocket: return "该袋口无法直进，已切到自由模式"
        case .sequenceAimChanged: return "已调整方向，暂用自由模式"
        case .sequenceNoRoute: return "未找到直进路线，暂用自由模式"
        case .planningHelp: return "操作说明"
        case .planningIssue: return "当前问题"
        case .planningStep: return "当前步骤"
        case .planningBackShort: return "上一步"
        case .planningArea: return "落区"
        case .planningEnd: return "落点"
        case .planningVia: return "过点"
        case .planningAreaShort: return "落区"
        case .planningEndShort: return "落点"
        case .planningViaShort: return "过点"
        case .planningClear: return "清除"
        case .planningSpin: return "允许左右塞"
        case .planningBasic: return "仅基础走位（≤1库）"
        case .planningSolution: return "解"
        case .planningIndex: return "解{index}/{count}"
        case .planningIndexShort: return "解{index}/{count}"
        case .planningModified: return "微调"
        case .planningEditedTitle: return "{title}，微调"
        case .planningCycle: return "轻点切换下一解，末解后回到第一解"
        case .planningNoSolution: return "暂无可切换的解"
        case .planningBank: return "翻袋备选"
        case .planningOutside: return "未满足约束"
        case .planningAdvanced: return "进阶"
        case .planningNeedsSpin: return "需横塞"
        case .planningRolePocket: return "{role}，{pocket}"
        case .planningPocketMissing: return "袋口未选择"
        case .planningLockedValue: return "{role}，已锁定，重打后可调整"
        case .planningLocked: return "当前球和袋承接上一杆；点击重打后调整"
        case .planningFirst: return "先选择当前球"
        case .planningNext: return "先选择下一颗球"
        case .planningUsedFirst: return "这颗球已用于当前球"
        case .planningUsedNext: return "这颗球已用于下一球"
        case .planningUsedLater: return "这颗球已用于后续球"
        case .planningCue: return "请摆上母球"
        case .planningCannotShoot: return "当前方案无法出杆，请调整或切换下一解"
        case .planningNoPlan: return "未找到可用方案，请调整球形或计划"
        case .planningClearedLater: return "已清除后续选择，当前球承接上一杆"
        case .planningCleared: return "已清除选择"
        case .planningSolving: return "求解中…"
        case .planningNoFirstRoute: return "未找到解（试着放大区域或换第1杆目标袋）"
        case .planningNoRoute: return "未找到解（试着放大区域或换目标袋口）"
        case .planningNoBank: return "直击角度过大，且暂无翻袋备选（换袋口或移动球位）"
        case .planningPrediction: return "当前参数无完整预测，请调整后重试"
        case .planningReverted: return "已退回上一杆击打前"
        case .planningReplay: return "回放上一杆…"
        case .planningReplayDone: return "回放结束"
        case .planningReplayAfter: return "回放结束 · 球停在击打后局面"
        case .planningShooting: return "击球中…"
        case .planningFollow: return "请选择第二颗球袋口和第三颗球"
        case .planningChanged: return "球形已恢复，原微调路线已失效，请选择当前解"
        case .planningScratch: return "母球进袋，已自动回台"
        case .planningPlaceCue: return "请在桌面上把母球摆上桌"
        case .planningReady: return "约束已就绪"
        case .planningDefaultArea: return "推荐区域为默认落区"
        case .planningLastBall: return "台面仅剩此球，自动求解进袋"
        case .planningNoArea: return "暂无推荐区域，请调整球形或袋口"
        case .planningFinishSetup: return "请选齐计划"
        case .planningTarget: return "在桌面上点选一颗目标球"
        case .planningPocket: return "在桌面上点击袋口选择目标袋"
        case .planningAuto: return "条件已齐，自动求解走位"
        case .planningRect: return "在球桌上拖出矩形可行落区"
        case .planningCircle: return "在球桌上拖出圆可行落区"
        case .planningEndHint: return "在桌面上点按球桌标出母球期望停的落点（琥珀十字为目标，环为命中容差）"
        case .planningViaHint: return "在桌面上点按球桌标出母球需经过的 K 球点"
        case .planningIntro: return "拖球摆位，选择目标球、目标袋和约束；更多操作可查看说明。"
        case .planningSelectBall: return "选择目标球"
        case .planningSelectPocket: return "选择目标袋"
        case .planningDraw: return "拖出落区"
        case .planningMarkEnd: return "点选落点"
        case .planningMarkVia: return "点选过点"
        case .planningPlan: return "计划"
        case .planningPlanHelp: return "依次点球库里的当前球、当前袋口、下一球、下一袋口和后续球。要改选，先点球库中对应的已选球，再点替换球或袋口。第三球不需要选袋；长按球库中已选球可清除该项。"
        case .planningSetup: return "摆球与求解"
        case .planningSetupHelp: return "未击球时可直接拖动球或从球库摆球。按台面剩余球数选齐计划后自动求解；亮琥珀色虚线为自动推荐落区。暂无推荐区域时可调整球形或袋口。求解完成后可点击击球；改球形或计划后自动更新方案。计划未完整时，点击击球查看缺项提示。"
        case .planningUndo: return "上一步与重打"
        case .planningUndoHelp: return "上一步按第三球、第二颗球袋口、第二颗球、第一颗球袋口、第一颗球逐步返回，每次清除后续选择及标记，桌上的球保持原位。击球后承接的球和袋口仍可修改。退到第一步后，有上一杆时按钮变为重打，恢复上一杆击打前的球形、计划和方案；回放结束后恢复进入回放前的草稿。"
        case .planningSolutions: return "方案"
        case .planningSolutionsHelp: return "轻点解按钮切换下一解，按钮显示当前序号和总数。打点和杆速调整后显示“微调”。"
        case .planningSet: return "摆球与选择"
        case .planningSetHelp: return "拖动球调整球形；点选目标球和目标袋。选齐目标球、袋口和落区／落点／过点后自动求解；拖动或绘制松手后更新方案。"
        case .planningTools: return "约束工具"
        case .planningAreaHelp: return "落区：从空白台面起拖，画出母球期望停下的区域。"
        case .planningEndHelp: return "落点：点选母球期望停下的位置；琥珀十字表示目标，圆环表示容差。"
        case .planningViaHelp: return "过点：点选母球需要经过的位置。"
        case .planningMoveHelp: return "任一工具下均可从球旁起拖移球，轻点目标球和袋口进行选择。"
        case .planningAdjust: return "方案与微调"
        case .planningAdjustHelp: return "轻点解按钮切换下一解，按钮显示当前序号和总数。调整打点、杆速后，当前方案标记“微调”。不满足约束或超出筛选范围的方案仍保留提示。"
        case .planningNoCloseup: return "当前首碰暂无特写"
        case .sceneQuizGeneration: return "出题未完成"
        case .sceneQuizAdjust: return "调整范围"
        case .sceneQuizLimit: return "今日题量已用完"
        case .sceneQuizPrepare: return "暂时无法准备题目，请重试。"
        case .sceneQuizCoverage: return "本轮母球：{cue}；距袋：{pocket}"
        case .sceneQuizResampled: return "已重新抽取合格球形"
        case .sceneQuizTarget: return "当前目标球"
        case .sceneQuizReference: return "参考球"
        case .sceneQuizPalette: return "题目球库"
        case .sceneQuizStage: return "{title}球桌区域"
        case .sceneQuizAid: return "辅助"
        case .sceneQuizOn: return "已开启"
        case .sceneQuizOff: return "已关闭"
        case .sceneQuizNext: return "下一题"
        case .sceneQuizSummary: return "总结"
        case .sceneQuizRate: return "正确率"
        case .sceneQuizAnswer: return "作答"
        case .sceneQuizIndependent: return "独立"
        case .sceneQuizAssisted: return "辅助"
        case .sceneQuizResult: return "作答 {answer}° · 答案 {actual}° · 误差 {error}°"
        case .sceneQuizPocket: return "目标袋：{pocket}"
        case .sceneQuizPocketInput: return "目标袋口：{pocket}"
        case .sceneQuizNumber: return "第 {count} 题"
        case .sceneAimRepeat: return "复练"
        case .sceneAimGrade: return "评级"
        case .sceneAimRating: return "评级：{grade} · {deviation}"
        case .sceneAimHint: return "本题瞄准角：{value}°"
        case .sceneAimError: return "误差"
        case .sceneAimLeft: return "左"
        case .sceneAimRight: return "右"
        case .sceneAimThin: return "薄"
        case .sceneAimThick: return "厚"
        case .sceneAimBack: return "方向反了"
        case .sceneAimWrongSide: return "瞄错侧"
        case .sceneAimOff: return "未对准目标球"
        case .theoryT01Heading: return "自然滚动的母球，在合适厚度里碰后偏约 30°"
        case .theoryT01Lead: return "母球碰到目标球时已经自然滚动，击球厚度又在四分之一球到四分之三球之间，就可以用约 30° 预估它接下来的走向。这个角度从母球碰前的行进方向量起。"
        case .theoryT01Caption: return "先以不加左右塞的常规击球理解。自然滚动是碰球时的状态，不由高杆或中杆的名称决定。"
        case .theoryT01InRange: return "切角在约 14°–49° 的适用范围内，图中理想模型的偏折角为 {angle}°。30° 是便于判断的近似值。"
        case .theoryT01OutOfRange: return "切角已超出口诀的常用范围，图中理想模型的偏折角为 {angle}°。角度连续变化，不会在边界突然改变。"
        case .theoryT01Why: return "为什么会偏约 30°"
        case .theoryT01Friction: return "自然滚动时，母球的前进速度与转动相匹配，接触台呢的位置没有相对滑动。碰撞改变了它的前进速度，原有的前旋却仍在起作用。母球随后与台呢发生摩擦，路线从接近切线的方向逐渐弯向前方。"
        case .theoryT01Legend: return "白实线 = 母球到假想球的原瞄准线，白虚线是它过假想球后的延长——偏折角就是从这条延长线量起；绿色线 = 自然滚动碰后的走向。拖上面的切角，两条线的夹角会跟着变。"
        case .theoryT01Curve: return "母球碰球时已自然滚动，厚度在四分之一球到四分之三球之间时，可以用约 30° 估算偏折角。图中画的是母球恢复滚动后的方向。实际走位时，还要给碰球后的弧线留出余量。"
        case .theoryT01Range: return "30° 在哪一段靠得住"
        case .theoryT01Overlap: return "不是任何厚度都记 30°。只在球厚度 1/4–3/4（切角 14°–49°）这一段，偏折角才大致贴着 30° 走。"
        case .theoryT01TurnColumn: return "偏折角约"
        case .theoryT01Quarter: return "1/4 球"
        case .theoryT01CutQuarter: return "约 48.6°"
        case .theoryT01NearLimit: return "约 27°"
        case .theoryT01NearHalf: return "半球附近"
        case .theoryT01CutPeak: return "约 28.1°"
        case .theoryT01Peak: return "33.7°（极值）"
        case .theoryT01Half: return "半球"
        case .theoryT01TurnHalf: return "约 34°"
        case .theoryT01ThreeQuarters: return "3/4 球"
        case .theoryT01CutThreeQuarters: return "约 14.5°"
        case .theoryT01Model: return "表中数值来自等质量、理想碰撞模型，极值约 33.7°，出现在切角约 28.1°。超出范围后仍要看自然滚动的实际走向，不能只因厚度变了就改套 90° 法则。"
        case .theoryT01VectorTitle: return "更准一点的记法（可选）"
        case .theoryT01Vector: return "理想模型中，恢复滚动后的速度向量 = 5/7 × 碰后瞬间速度向量 + 2/7 × 碰前速度向量。前一项沿切线，但大小随切角变化；这不是把两条等长方向线按 5∶2 拼起来，也不是最终停点公式。"
        case .theoryOnTable: return "台上怎么用"
        case .theoryT01CheckRoll: return "先看是不是自然滚动"
        case .theoryT01CheckRollDetail: return "判断到达目标球时是否已经滚起来。打点、力度、距离和台呢都会影响这个状态，不能只凭两球相隔多远来决定。"
        case .theoryT01GaugeHit: return "估厚度"
        case .theoryT01GaugeHitDetail: return "在脑子里看一眼瞄准线会撞到目标球多厚：1/4、半球还是 3/4。"
        case .theoryT01Gesture: return "V 字手势"
        case .theoryT01GestureDetail: return "先练熟约 30° 的手势夹角。一指沿母球碰前方向，另一指提示碰后的大致走向；手势是估计，不是精密量角。"
        case .theoryT01Speed: return "力度修正"
        case .theoryT01SpeedDetail: return "同样的到球旋转状态下，速度越快，弯向稳定方向前经过的距离通常越长。附近有障碍或袋口时，要看整段路线，不能只看最后朝向。"
        case .theoryT01Hanger: return "袋口球：用半球找走位参照"
        case .theoryT01HangerDetail: return "袋口球能从较宽的方向打进，难点往往在母球接下来去哪。下面两种接近方向可以帮助记忆，但要先确认目标球在袋口的实际位置、击球厚度和母球旋转。"
        case .theoryT01HangerColumn: return "半球打完后母球往哪走"
        case .theoryT01HangerRail: return "接近沿库朝角袋"
        case .theoryT01HangerRailResult: return "可向斜穿台面的方向找走位"
        case .theoryT01HangerAcross: return "斜向接近角袋"
        case .theoryT01HangerAcrossResult: return "可向沿库的方向找走位"
        case .theoryT01HangerLimit: return "这两行是观察方向，不保证母球必到某个袋或严格平行库边。袋口球能否作关键球，要看能不能稳定给下一颗留下合适位置。"
        case .theoryRuleScope: return "什么时候成立"
        case .theoryT01Limits: return "先确认碰球时自然滚动，再看厚度是否在常用范围内。约 30° 帮你估方向，不能单独告诉你母球会走多远，也不能替代吃库和障碍判断。"
        case .theoryT01Exceptions: return "容易失效的几处"
        case .theoryT01Extreme: return "极薄或极厚（切角小于约 10° 或大于约 60°）：偏折角会明显离开 30°，往 0° 靠。"
        case .theoryT01Spin: return "仍带后旋、前旋不足或前旋过强时，都不属于自然滚动。只有到球时几乎没有前后旋的斯登状态，才用 90° 法则作参照。"
        case .theoryT01Sidespin: return "加了塞：挤偏和弧线会先改掉母球实际入射方向，30° 仍可当参考，但要先校正那条入射线。"
        case .theoryT01FullHit: return "自然滚动的正撞直球，母球碰后会继续向前跟进，不向侧面偏 30°。"
        case .theoryT01MistakeStop: return "半球撞一下，以为母球会停住"
        case .theoryT01ExplainStop: return "半球自然滚动时，母球碰后仍会向侧前方走。直球停球需要到球时几乎没有前后旋，是另一种状态。"
        case .theoryT01MistakeInstant: return "以为母球一碰完就立刻偏 30°"
        case .theoryT01ExplainInstant: return "30° 说的是恢复滚动后的大致方向。障碍很近时，还要检查碰后最初那段路线；只看远处朝向可能漏掉碰球或落袋风险。"
        case .theoryT01TurnTag: return "偏 {angle}°"
        case .theoryT01RollTag: return "滚动线"
        case .theoryObjectTag: return "进球线"
        case .theoryT02Heading: return "到球时没有前后旋，先用 90° 判断走向"
        case .theoryT02Lead: return "母球碰到目标球时几乎没有前后旋，这种状态叫斯登。切球时，母球大致沿切线离开，与目标球的走向接近垂直；正撞直球则接近停球。"
        case .theoryT02Caption: return "严格 90° 来自等质量、完全弹性且忽略球间摩擦的模型。实际偏差随条件变化，不能统一修正为 85°。"
        case .theoryT02Default: return "默认切角 30°，也就是半球。绿色虚线为理想斯登的切线方向，与目标球方向成 90°。"
        case .theoryT02Adjusted: return "改变切角，观察理想斯登的两条分离方向。图中的直角是几何参照，不是实测修正角。"
        case .theoryT02Why: return "直角从哪里来"
        case .theoryT02Mechanics: return "先看一个简化的碰撞：两球质量相同，目标球静止，碰撞完全弹性，并忽略球间摩擦。母球沿连心线的速度分量传给目标球，自己留下垂直于连心线的分量，也就是切线方向。"
        case .theoryT02Legend: return "绿色虚线表示母球的理想离开方向，彩色虚线表示目标球方向。这里的 90° 是两球分离角，不是出杆前的切角。"
        case .theoryT02Stun: return "到球时没有前后旋，母球碰后就不会因前后旋而明显弯离这条参照方向。因此，切线能帮助你判断母球先往哪边走，再用速度判断走多远。"
        case .theoryT02Roll: return "如果到球时已经自然滚动，就要考虑前旋带来的后续弯曲。在合适厚度内，可用 30° 法则估计稳定走向；它量的是相对母球碰前方向的偏折，和这里的分离角不是同一个角。"
        case .theoryT02How: return "怎样把斯登状态送到目标球"
        case .theoryT02Timing: return "关键是到球那一刻，而不是刚出杆时。常见做法是用中下打点，让母球起初带一点后旋；后旋沿途衰减，到目标球附近恰好接近零。距离和力度变了，合适的打点也会变。"
        case .theoryT02Adjustments: return "怎样理解"
        case .theoryT02Close: return "距离较近"
        case .theoryT02CloseDetail: return "到球前旋转变化较少，打点要避免留下过多后旋"
        case .theoryT02Far: return "距离增加"
        case .theoryT02FarDetail: return "通常需要更低的打点或更快的速度，延后转为前旋"
        case .theoryT02Change: return "换台呢或力度"
        case .theoryT02ChangeDetail: return "重新核对到球状态，旧的距离与打点搭配未必适用"
        case .theoryT02Practice: return "先用直球停球练习建立参照，再把相近的到球状态用于切球。没有一个固定距离，能替所有台呢、力度和打点划出斯登的边界。"
        case .theoryT02FindLine: return "先画出切线"
        case .theoryT02FindLineDetail: return "先确定目标球的进球方向，再找与它垂直的方向。估母球球心路线时，从碰撞时的母球中心，也就是假想球中心，沿这个方向看出去。"
        case .theoryT02Match: return "配合打点与力度"
        case .theoryT02MatchDetail: return "用熟悉的停球参照判断到球状态。想改变母球走多远时，也要复核改力度后是否仍是斯登，不能只改速度而忽略旋转。"
        case .theoryT02Margin: return "落点预判留一点余量"
        case .theoryT02MarginDetail: return "切线附近有袋口或障碍时，不要让预计路线刚好擦着通过。真实碰撞和出杆都有偏差，具体修正应来自当前球形的练习反馈。"
        case .theoryT02Limits: return "对有明确切角的斯登球，90° 是很有用的近似参照。它不保证真实球台上的每一杆都形成严格直角。目标球再撞另一颗球时，也必须重新判断那一刻的运动状态，不能直接照搬上一撞的结论。"
        case .theoryT02Exceptions: return "不成立的几处"
        case .theoryT02FullHit: return "正撞直球：斯登时母球接近停下，没有可比较的两条离开方向。接近擦边的极薄球，目标球运动很小，也不适合拿直角作精细判断。"
        case .theoryT02Draw: return "到球时仍有后旋，母球后续路线会向后弯，通常偏到切线的另一侧；不能把这条弯曲路线当成斯登直线。"
        case .theoryT02Follow: return "前旋会让母球后续路线偏向前方；只有到球时自然滚动且厚度合适，才进一步使用约 30° 的口诀。"
        case .theoryT02Side: return "左右塞需要另考虑挤偏、弧线和投掷；两球的真实离开方向未必与图中一致。"
        case .theoryT02MistakeStop: return "以为斯登一定会让母球停住"
        case .theoryT02ExplainStop: return "直球斯登接近停球；切球斯登仍会向切线方向走。到球状态相近，击球厚度不同，结果也不同。"
        case .theoryT02MistakeDistance: return "远距还用中杆，以为到球时仍是斯登"
        case .theoryT02ExplainDistance: return "距离增加后，同样打点和力度可能已让母球滚起来。先判断实际旋转，再选择方向参照，不按距离直接套规则。"
        case .theoryT02MistakeStart: return "盯着出杆那一刻有没有旋"
        case .theoryT02ExplainStart: return "有后旋不等于到球时仍有后旋，中杆也不保证斯登。观察直球能否停住，能帮助你建立打点、力度与距离的对应关系。"
        case .theoryTangentTag: return "切线"
        case .theoryT01TurnValue: return "母球偏折角 {angle}°"
        case .theoryT01RollPath: return "母球恢复滚动后的走向"
        case .theoryT02RightAngle: return "两球分离角 90°"
        case .theoryT02Tangent: return "母球沿切线离开"
        case .formationProgressRead: return "练习进度无法读取，原文件已保留"
        case .formationProgressMismatch: return "练习进度与球形不符"
        case .formationUnsupportedVersion: return "模板版本暂不支持，原文件已保留"
        case .formationInvalidArchive: return "模板数据重复或游标无效，原文件已保留"
        case .formationMissingSync: return "模板同步记录缺失，原文件已保留"
        case .formationInvalidSync: return "模板同步记录无效，原文件已保留"
        case .formationInvalidPending: return "待同步操作无效，原文件已保留"
        case .formationChangedElsewhere: return "其他设备也修改或删除了此球形，已将当前修改保留为副本"
        case .formationDeletedElsewhere: return "原球形已删除，当前修改已保存为副本"
        case .formationBothVersions: return "其他设备也修改了此球形，已保留两个版本"
        case .formationRetryDelete: return "其他设备已更新此球形，如需删除请再次操作"
        case .formationNameLimit: return "模板名称最多120字"
        case .formationLegacyLimit: return "同步球形超过旧版25颗目标球上限"
        case .formationGuideLimit: return "最多256条辅助线和512个端点"
        case .formationDataLimit: return "球形数据超过256KB"
        case .kickAimCushionFirst: return "请先碰库，再碰目标球"
        case .formationCopyName: return "{name} 副本"
        case .profileUnnamedAccount: return "{app} 用户"
        case .historyMadeValue: return "进球 {count}"
        case .historyScored: return "已评分 {count}题"
        case .historyFirstShotMean: return "首杆均分 {score}"
        case .historyNotScored: return "未评分"
        case .historyFirstAnswerMean: return "首答均分 {score}"
        case .historySkipped: return "跳过{count}条"
        case .historyValid: return "有效{count}/{total}题"
        case .historyLegacyDifficulty: return "旧版难度 {value}（越低越好）"
        case .historySafetyMean: return "防守均分 {score}"
        case .historySuccessful: return "成功{count}题"
        case .historyPlayedCount: return "已练{count}题"
        case .historyRateValue: return "成功率 {rate}"
        case .toleranceTopLeft: return "左上角袋"
        case .toleranceTopRight: return "右上角袋"
        case .toleranceBottomLeft: return "左下角袋"
        case .toleranceBottomRight: return "右下角袋"
        case .toleranceTop: return "上中袋"
        case .toleranceBottom: return "下中袋"
        case .toleranceLeft: return "左中袋"
        case .toleranceRight: return "右中袋"
        case .separationQuestionAverageLabel: return "本题均分"
        case .planDetailOpening: return "开场"
        case .formationLimit: return "最多15颗目标球（母球另计）"
        case .formationRange: return "目标球只能使用1至15号球"
        case .formationUnique: return "每个球号只能有一颗"
        case .formationNeedName: return "请填写模板名称"
        case .formationNeedBalls: return "模板需要一颗母球和至少一颗目标球"
        case .formationOutside: return "球位超出台面，请重新摆放"
        case .formationInvalidLines: return "辅助线数据无效，原模板已保留"
        case .formationCheckNumbers: return "请检查目标球的球号"
        case .formationRead: return "未能读取球形模板，请重试。"
        case .formationReloadFirst: return "请先重新读取模板，避免覆盖原文件"
        case .formationWrite: return "未能保存球形模板，请重试。"
        case .formationCopyFirst: return "请先复制内置球形再修改"
        case .formationOpen: return "未能打开这个球形，请重试。"
        case .formationLocal: return "已保存到本机"
        case .formationSyncFailed: return "同步未完成，本机模板已保留"
        case .formationPending: return "已保存到本机，待同步"
        case .formationSynced: return "已同步"
        case .extractShort: return "拍照建球形"
        case .extractPick: return "选择照片"
        case .extractAlign: return "对齐台面四角"
        case .extractMark: return "标记球与号码"
        case .extractReview: return "确认球形"
        case .extractStep: return "第 {number} 步 · {name}"
        case .extractProgress: return "第 {number} 步 / 共 4 步 · {name}"
        case .extractSaveAs: return "保存为自定义球形"
        case .extractName: return "球形名称"
        case .extractChoose: return "选择一张球桌照片"
        case .extractIntro: return "选择照片后，依次标出台面四角、球号和球位。\n建议从球桌一端较高处拍摄，光照均匀、球尽量分散。"
        case .extractLoading: return "加载中…"
        case .extractCorners: return "拖动四个角点，贴住台面内沿四角（台呢与库边的交界处）"
        case .extractChange: return "重新选图"
        case .extractNext: return "下一步"
        case .extractNear: return "离镜头最近的边（照片底边）是："
        case .extractLong: return "长库（长边）"
        case .extractShortRail: return "短库（端库）"
        case .extractTL: return "左上"
        case .extractTR: return "右上"
        case .extractBR: return "右下"
        case .extractBL: return "左下"
        case .extractMarkHelp: return "先在下方选球号，再点照片上球的底部；可拖动微调、按 ✕ 删除"
        case .extractPending: return "待标球号"
        case .extractMarked: return "已标 {count} 颗"
        case .extractEdit: return "拖动微调位置 · 点球后从下方改号 · 球库拖到桌上增球 · 拖回球库删球"
        case .extractSelected: return "已选 {number} 号 · 拖动球可移位 · 点球库改号"
        case .extractSelectedCue: return "已选母球 · 拖动球可移位 · 点球库改号"
        case .extractTotal: return "桌上 {count} 颗 · 拖动球可移位 · 点选可改号/移除"
        case .extractRemove: return "移除"
        case .extractUse: return "使用球形"
        case .extractRedo: return "重新标记"
        case .extractNeedCue: return "请先添加母球"
        case .extractNeedObject: return "请先添加至少一颗目标球"
        case .extractFailed: return "保存球形失败"
        case .extractSaved: return "已保存到自定义球形"
        case .extractUnreadable: return "无法读取照片，请重试"
        case .extractLoadError: return "照片加载失败：{reason}"
        case .extractOnTable: return "{number} 号已在桌上"
        case .extractCueOnTable: return "母球已在桌上"
        case .solverRestore: return "恢复球形"
        case .solverShowSolve: return "切换求解"
        case .solverShowFree: return "切换自由"
        case .solverAuto: return "自动"
        case .solverAll: return "自动，全部库数"
        case .solverRailCount: return "求解库数"
        case .solverScratch: return "母球落袋 · 可试打或重新调整"
        case .solverBankMiss: return "未完成翻袋 · 可试打或重新调整"
        case .solverKickMiss: return "未完成解球 · 可试打或重新调整"
        case .solverBankNearCount: return "目标球贴库，该库数下无可行翻袋解（需先扎库弹出），换库数 / 袋口或移动球位"
        case .solverBankNear: return "目标球贴库，暂无可行翻袋解（贴库翻袋需先扎库弹出），换袋口或移动球位再试"
        case .solverBankNoCount: return "该库数下无解，换库数 / 袋口或移动球位"
        case .solverBankNoPocket: return "该袋暂无翻袋解，换袋口或移动球位再试"
        case .solverKickNoCount: return "该库数下无解，换库数或移动球位"
        case .solverKickNoRoute: return "该位置暂无解，移动球位再试"
        case .solverMissWheel: return "空杆 — 用刻度轮瞄准"
        case .solverMissDrag: return "空杆 — 拖动台面或刻度轮瞄准"
        case .solverContact: return "首碰 {ball} · 切角 {angle}°"
        case .solverContactNamed: return "首碰 {ball} · 切角 {angle}° · {thickness}"
        case .solverBankInfo: return "翻袋原理"
        case .solverKickInfo: return "颗星解球原理"
        case .solverAbout: return "这是什么"
        case .solverBankAbout: return "翻袋（bank shot）：把母球和目标球放到台面任意位置，再选定一个想翻进的袋口，用真实物理引擎反解目标球经 1 库、2 库、3 库翻库后落袋的路线，并反推母球该如何瞄准。"
        case .solverBankPath: return "进球线与碰库"
        case .solverBankPathHelp: return "与目标球同色的虚线是它的真实进袋路线。「入射角 = 反射角」是几何底稿（求解先用「镜像展开」枚举候选库序），真实路线在此之上叠加库边吸收与旋转影响，由物理引擎逐段模拟得出。"
        case .solverAim: return "瞄准线与接触点"
        case .solverAimHelp: return "确定了目标球的出发方向后，反推出「假想球」（白色虚线圈，= 目标球沿出发方向反向 2R）。母球只要沿白色瞄准线撞向假想球位置，就能把目标球送上翻袋路线。绿点是母球与目标球的接触点（目标球表面，偏移 R·sinθ）。"
        case .solverUse: return "操作"
        case .solverBankUse: return "拖动母球与目标球到任意位置（松手后自动求解）；点选桌上的其他球，或点顶部球库中已在桌上的球，即可切换目标球，原目标球留作障碍球。直接点台面上的袋口即可选定翻进的袋（高亮皮革）；选「自动」按好打程度排序，或手选 1–3 库。多条解时点「下一解」切换；点「击球」演示这一杆（出杆 → 真实物理回放 → 自动复位，可重复击球）。"
        case .solverObstacles: return "障碍球"
        case .solverBankObstacles: return "从顶部球库把球拖上桌即成障碍球（拖回球库移除）。障碍球是真实碰撞体：目标球或母球撞上障碍的候选路线会被物理引擎自然淘汰，不做几何近似过滤。"
        case .solverPhysics: return "真实物理求解"
        case .solverBankPhysics: return "每条解都由完整物理引擎反解并复核：挤压偏移（squirt）、两球碰撞让点（throw）、传旋、速度衰减与库边吸收全部按真实物理计算——画面即物理，不做几何近似。力度是求解输入：无解时调整右侧力度柱（m/s）会自动搜索路线；已有解时调节力度会微调当前路线，低力度翻库「偏短」等真实现象会直接反映在解线上；该设置与颗星解球共享并会被记住。"
        case .solverBankFree: return "左侧切到「自由」即可亲手试打：拖动台面或左侧刻度轮瞄准，点右上打点盘设加塞，拖力度柱调力度，点「击球」真实物理开打——球停在哪是哪。台面显示当前瞄准的线路。「重打」撤销上次击球、「回放」重看、左侧「恢复球形」回到最近一次求解的球形（含袋口），切回「求解」按当前球形自动求解。"
        case .solverRanking: return "好打优先"
        case .solverBankRanking: return "多条解按「好打程度」排序：综合切角、球距、库数、路线长度评出难度档（易 / 中 / 难），再对每条解做小幅瞄准与力度扰动测出「容错」——容错越高，执行误差下仍进袋的概率越大。翻袋对力度极敏感，建议优先选容错高的解。"
        case .solverKickAbout: return "一个通用的颗星解球：把母球和目标球放到台面任意位置，用真实物理引擎反解母球经过 1 库、2 库、3 库反弹后碰到目标球的走位路线。"
        case .solverMirror: return "原理：入射角 = 反射角"
        case .solverMirrorHelp: return "「入射角 = 反射角」是台球走位的几何基础，著名的颗星 / 钻石公式（CB − TR = FR）正是该反射模型在「母球贴库、平行库」特例下的算术近似。求解先用「镜像展开」枚举候选撞库顺序，真实路线在此之上由物理引擎逐段模拟：低力度下反射「偏短」（库呢吸收）、滑动到滚动的状态过渡都会如实反映。"
        case .solverKickUse: return "拖动母球（白）与目标球（黑）到任意位置（松手后自动求解）；左侧选「自动」按好打程度排序，或手选 1–3 库。白色实线即母球解线，虚线是碰到后两球的真实去向。多条解时点「下一解」切换；点「击球」演示这一杆（出杆 → 真实物理回放 → 自动复位，可重复击球）摆球。"
        case .solverKickObstacles: return "从顶部球库把球拖上桌即成障碍球（拖回球库移除）。障碍球是真实碰撞体：母球绕库途中撞上障碍的候选路线会被物理引擎自然淘汰，不做几何近似过滤。"
        case .solverKickFree: return "左侧切到「自由」即可亲手试打：拖动台面或左侧刻度轮瞄准，点右上打点盘设加塞，拖力度柱调力度，点「击球」真实物理开打——球停在哪是哪。台面显示当前瞄准的线路。「重打」撤销上次击球、「回放」重看、左侧「恢复球形」回到最近一次求解的球形，切回「求解」按当前球形自动求解。"
        case .solverPhysicsSpeed: return "真实物理求解与力度"
        case .solverKickPhysics: return "每条解都由完整物理引擎反解并复核——画面即物理。力度是求解输入：无解时调整右侧力度柱（m/s）会自动搜索路线；已有解时调节力度会微调当前路线，力度不足时当前微调路线可能无法碰到目标球；该设置与翻袋共享并会被记住。"
        case .solverKickRanking: return "多条解按「好打程度」排序：综合首库入射角、库数、路线长度评出难度档（易 / 中 / 难），再对每条解做小幅瞄准与力度扰动测出「容错」——容错越高，执行误差下仍能碰到目标球的概率越大。"
        case .formationBuiltIn: return "内置球形"
        case .formationFour: return "4443球形"
        case .formationL: return "L型球形"
        case .formationOne: return "{count}颗目标球"
        case .formationMany: return "{count}颗目标球"
        case .formationActions: return "{name}，模板操作"
        case .formationCopyMine: return "复制到我的球形"
        case .formationTemplates: return "练习模板"
        case .formationReload: return "重新读取模板"
        case .formationEmpty: return "还没有球形模板"
        case .formationEditFirst: return "{issue}，请编辑后再练习"
        case .formationDuplicate: return "复制"
        case .formationRename: return "重命名"
        case .formationManage: return "模板管理"
        case .formationCreate: return "新建模板"
        case .formationRenameTitle: return "重命名模板"
        case .formationDelete: return "删除模板"
        case .formationDeleteBody: return "将删除“{name}”及其练习进度。"
        case .formationIncomplete: return "操作未完成"
        case .formationLeaveUnsaved: return "练习进度尚未保存，仍要返回？"
        case .formationNotSaved: return "球形尚未保存"
        case .formationSaveBack: return "保存并返回"
        case .formationDiscard: return "放弃修改"
        case .formationKeepEditing: return "继续编辑"
        case .formationClearAll: return "清空所有目标球？"
        case .formationResetQuestion: return "恢复初始球形并重新开始？"
        case .formationSaveBoard: return "将当前球形另存为模板"
        case .formationTemplate: return "模板"
        case .formationBackToSetup: return "返回摆球"
        case .formationAdopt: return "采用当前球形继续编辑"
        case .formationSaveCopy: return "另存为新模板"
        case .formationFinish: return "完成摆球"
        case .formationTools: return "摆球工具"
        case .formationLineTool: return "直线工具"
        case .formationClearGuide: return "清除辅助线"
        case .formationConfirm: return "确认"
        case .formationShortLine: return "直线"
        case .formationShortDistance: return "量距离"
        case .formationShortAngle: return "量角度"
        case .formationDistanceCM: return "距离 cm"
        case .formationAngleDeg: return "角度 °"
        case .formationBallCount: return "球数"
        case .formationGapCM: return "球距 cm"
        case .formationLengthCM: return "线长 cm"
        case .formationClear: return "清除"
        case .formationSortTitle: return "球号排序"
        case .formationOriginal: return "原始顺序"
        case .formationSortHint: return "依次切换左到右、右到左、原始顺序；竖线从上到下"
        case .formationDeleteBall: return "删球"
        case .formationDeleteLine: return "删线"
        case .formationSavedCopy: return "已另存为模板"
        case .formationCheckLayout: return "未能保存模板，请检查球形后重试。"
        case .formationSwap: return "点选目标球，与母球交换位置"
        case .formationPlaceInside: return "此处放不下，请移到台内空位"
        case .formationLineOverlap: return "线上空间不足或与其他球重叠，请调整端点"
        case .formationLineStart: return "点起点，可连接已有端点"
        case .formationLineEnd: return "点终点"
        case .formationPointOne: return "点第一点"
        case .formationPointTwo: return "点第二点"
        case .formationVertex: return "点角顶点"
        case .formationPointThree: return "点第三点"
        case .formationConnected: return "这两个端点已有连线"
        case .formationFull: return "台面没有可用空位"
        case .formationShortSegment: return "线段空间不足，请调整端点"
        case .formationOverlapLine: return "球位重叠，请调整端点或放球位置"
        case .formationOverlap: return "球位重叠，请调整位置"
        case .formationTooClose: return "球位重叠或线段过短，请调整端点"
        case .formationRemoveOverlap: return "移除后球位重叠，请先调整辅助线"
        case .formationGuideStart: return "点按球桌选起点"
        case .formationGuideDrag: return "可拖动微调起点"
        case .formationGuideEnd: return "点按球桌选终点"
        case .formationGuideSnap: return "±10° 自动吸附水平/垂直"
        case .formationUntitled: return "未命名球形"
        case .formationLeftRight: return "左→右"
        case .formationRightLeft: return "右→左"
        case .ghostRadius: return "球半径 R = {value} mm · 偏移以目标球心为基准"
        case .ghostQuestions: return "题"
        case .ghostMean: return "均差"
        case .ghostRightCut: return "切角 θ = {value}° · 向右切"
        case .ghostLeftCut: return "切角 θ = {value}° · 向左切"
        case .ghostRightGuide: return "向右切 = 目标球向右移动，母球应打目标球左侧。拖动假想球，使红色瞄准点符合该切角，然后提交"
        case .ghostLeftGuide: return "向左切 = 目标球向左移动，母球应打目标球右侧。拖动假想球，使红色瞄准点符合该切角，然后提交"
        case .ghostCurrentOffset: return "当前偏移 {value} mm"
        case .ghostSubmit: return "提交瞄准点"
        case .ghostError: return "误差 {value} mm"
        case .ghostCompare: return "正确偏移 {correct} mm · 你的偏移 {user} mm"
        case .ghostTooThin: return "瞄薄了一点（偏移偏大）"
        case .ghostTooFull: return "瞄厚了一点（偏移偏小）"
        case .feelPractice: return "在球桌上练习判断厚度"
        case .feelWhat: return "一句「凭感觉」，省略了什么"
        case .feelAsk: return "问一位打球熟练的人「这一杆怎么瞄」，你可能得到一句很简单的回答：「凭感觉。」他看一眼球形，俯身、运杆，便把球打了出去。自己照着试，却总觉得差一点：有时能进，有时不能，换个位置就更没把握了。"
        case .feelRecall: return "这句「凭感觉」省略了很多东西。眼前的厚薄关系是否熟悉，站到出杆位置后该看哪里，这种力度和杆法是否需要修正，都可能包含在那个很快的判断里。球员未必每次都把它们逐项想一遍，但以往打过的球、做过的调整，已经成了判断的参照。"
        case .feelBuild: return "我们要练的，就是让这种判断逐渐可靠起来。后面的瞄准原理、瞄准方法、瞄准修正，以及旋转与加塞，都能帮助你理解和积累这份经验。"
        case .feelAdjust: return "熟悉的感觉，也包含修正"
        case .feelEffects: return "基本的几何瞄准给了你一个起点。实际击球时，球与球之间的摩擦可能改变目标球的离开方向；加左右塞时，还会涉及母球的挤偏和弧线。这些影响，会让实际需要的瞄准与最初的几何参照出现差别。"
        case .feelSpeed: return "因此，熟悉一个球形，还要知道自己熟悉的是哪一种打法。同样的位置，原先用一种力度打得很有把握，为了走下一颗换了力度或加了塞，原来的瞄准感觉就未必能直接照用。"
        case .feelHow: return "「瞄准修正」会解释这些偏差从哪里来，「旋转与加塞」则帮助你理解打点、旋转与母球运动的联系。学这些内容，是为了在换打法时知道应该留意什么。至于具体需要怎样调整，还要通过相应的练习去认识，不能把一个固定的让点用在所有球上。"
        case .feelConditions: return "换了球桌、球的清洁程度或器材，原先熟悉的结果也可能变化。袋口容许的偏差有大有小，偶尔进一颗球，还不足以说明判断已经稳定。出杆若总偏向一侧，也应先检查动作，不要把迁就偏差当成必须保留的感觉。"
        case .feelRecognize: return "练得熟了，你可能看见这一类球，就知道用这套打法该怎样瞄。这个快速判断里，既有对厚薄的辨认，也有已经熟悉的修正经验。"
        case .feelAnchor: return "感觉需要有参照"
        case .feelStart: return "刚接触一种球形时，直接问自己「感觉该瞄哪里」，往往很难得到明确的答案。先找清目标球的进球方向，再判断母球应该怎样碰上它，才有可以核对的依据。「瞄准原理」中的进球线、接触点和假想球，就是用来理解这层关系的。"
        case .feelCompare: return "例如，一种厚薄关系练熟以后，再遇到相近的球形，你就可以比较：这一杆比熟悉的球厚一些，还是薄一些？下面是沿瞄准方向观察时的等比例重叠示意，可作为最初的参照；真实站位下的远近和透视，还需要另外熟悉。"
        case .feelThin: return "薄球"
        case .feelRoutine: return "怎样练到凭感觉也能瞄准"
        case .feelRepeat: return "先把一类球练清楚"
        case .feelRepeatBody: return "选一个容易重摆、自己能够稳定出杆的球形，用一种熟悉的打法练。每杆先想清楚瞄准方向、打点和力度，观察站着与俯身时各自看到的球形，再完成击球。尽量保持观察位置和打法一致，才便于比较前后两杆的判断。"
        case .feelCheck: return "看结果，也检查这一杆怎么打的"
        case .feelCheckBody: return "除了看进没进，也要看目标球实际走向哪里，以及这一杆有没有按原来的打算打出去。一次没进，不能立即认定瞄准点错了；对线、出杆和打点偏差都值得检查。先弄清楚偏差可能出在哪里，再有针对性地调整，避免每打一杆就另换一个瞄法。"
        case .feelTrust: return "先凭感觉选，再用方法核对"
        case .feelTrustBody: return "对这个球形逐渐有把握后，可以在出杆前先凭第一感觉选一个方向，再用学过的方法核对。两者不一致时，停下来看看差在哪里。这样练，你既在尝试独立判断，也保留了检查判断的依据。"
        case .feelVary: return "逐渐改变球形和打法"
        case .feelVaryBody: return "把球摆得稍厚、稍薄一些，或者改变球距，比较新球形与熟悉球形的差别。然后再练同一球形下不同力度、不同杆法的瞄准。每次先弄清改变了什么，预想是否需要修正，再用实际结果核对；把球形和打法一起记住。"
        case .feelMix: return "把练过的球混在一起"
        case .feelMixBody: return "换顺序、换位置，先自行判断，拿不准时再回到方法上检查。混合练习能帮助你发现：哪些球已经能认出来，哪些只是连续练习时暂时打顺了。"
        case .feelApp: return "在 App 中，可以先用几何练习和 2D 球台看清球位关系，再到 3D 视角辨认同一杆球。回到真实球桌后，还要把观察、出杆和击球结果连起来核对。"
        case .feelClose: return "从每杆都要有意识地找参照，到看到熟悉球形就能较快确定瞄准方向，中间靠的是一次次「先判断、再击球、再核对」的积累。随着你熟悉的球形和打法越来越多，需要临时推想的步骤就会越来越少。凭感觉瞄准，也就在这个过程中逐渐形成了。"
        case .feelViews: return "2D 到 3D 的视角差异"
        case .feelAbove: return "俯视角度（2D）"
        case .feelStance: return "站位视角（3D）"
        case .feelPerspective: return "上下两图是同一杆 30° 切球。俯视时容易看清两条线的夹角；到了出杆位置，看到的是带有远近、遮挡的球形。球位没有变，画面却变了。观察位置和俯身高度也会影响你看到的样子，因此不能把一张重叠示意直接当成每个人眼前的画面。先在 2D 看懂关系，再到 3D 辨认同一杆球；「瞄准方法」会进一步介绍实际瞄准时可用的参照。"
        case .adjustIntro: return "找到几何方向以后，还要看什么"
        case .adjustSources: return "按假想球找到方向以后，同一个球形，换一种力度或杆法，目标球可能不再沿原来的方向走。原因有的发生在碰球时，有的发生在母球到达之前：球间摩擦会带来投掷，加塞还会涉及挤偏与弧线。先分清偏差从哪里来，再讨论怎样调整瞄准。"
        case .adjustReference: return "d = 2R × sin(θ) 仍是几何参照。下面的交互用当前模拟条件展示修正量，帮助你比较变化；具体让多少，还需要在自己的球杆、球台和打法下核对。"
        case .adjustControlsGuide: return "改变力度、高低杆或左右塞，下面四组图会重新计算。先一次改一项，比较瞄准线和碰后方向怎样变化。打点范围与 App 打点盘一致，上下打得越偏，可选的左右塞越少。"
        case .adjustCompare: return "同一局面：几何瞄准 vs 求解瞄准"
        case .adjustCompareBody: return "虚线是按假想球找到的几何方向，实线是当前力度和杆法下自动求解得到的方向。两线的夹角记作 Δ。先保持球位不变，调整上方控件，看看需要修正的方向和幅度是否改变。"
        case .adjustPocket: return "偏差是否影响进球，还与目标球到袋口的距离和袋口容错有关。不要只看 Δ 的数字大小，也要看这样的方向差会把目标球带到袋口哪里。"
        case .adjustThrow: return "投掷效应（Throw）"
        case .adjustFrictionBody: return "两球碰撞时，除了沿连心线的挤压，接触面的摩擦也会给目标球一个侧向作用，使它偏离理想离开方向。这种现象叫投掷。图中把方向差放大，方便观察；读数来自当前模拟结果。"
        case .adjustKinds: return "不加左右塞，切球本身也能产生投掷，称为切角投掷（CIT）。加塞会改变接触面相对滑动，形成塞致投掷（SIT）。两种作用可能加强，也可能抵消，不能把塞量直接换成固定的目标球偏转角。"
        case .adjustConditions: return "碰球时接近斯登状态，也就是几乎没有前旋和后旋，投掷通常比较明显。无塞斯登球的切角投掷常在半球附近较大，不能理解为切得越薄就一直增大。较慢的击球在不少条件下投掷更明显，但小切角斯登球对速度可能并不敏感；判断时还要看碰球时的旋转。"
        case .adjustBasics: return "切角与假想球几何见「瞄准原理」「瞄准方法」；本节省去复述。"
        case .adjustTipTitle: return "为什么换了高低杆，原来的瞄法会变"
        case .adjustTipInput: return "有时同一球形，中杆能进，换成高杆或低杆却偏了，看起来像是碰厚或碰薄了。两球的大小没有变；需要检查的是，换打法以后，母球到达时的速度、旋转和实际入射方向发生了什么变化。"
        case .adjustTipReadout: return "上图保留相同的几何瞄准方向，比较三种打点。读数表示目标球离开方向相对理想进球方向的偏差，正值标作偏薄侧，负值标作偏厚侧；它不是要直接照搬的让点量，也不是相对中杆的差值。"
        case .adjustTipState: return "关键是碰球时的状态，不只是出杆时打得高还是低。低杆的后旋可能在途中逐渐消失，甚至转成自然滚动。前旋和后旋都可能使投掷比斯登时减小，因此「高杆一律瞄厚、低杆一律瞄薄」不能作为通用口诀。先比较同一球形下自己熟悉的打法，再根据实际偏差调整。"
        case .adjustChart: return "厚度与切角对照仍见「瞄准点对照表」；本页只讲杆法对有效厚度的修正。"
        case .adjustSpinTitle: return "加塞：挤偏与弧线"
        case .adjustSquirtBody: return "挤偏（Squirt）发生在出杆瞬间：杆头打在母球左侧，母球通常先偏向杆线右侧出发；右塞则相反。它主要与偏心打点和球杆特性有关。图中的白虚线是杆指向，亮绿轨迹是母球实际行进路线，可以比较两者从哪里开始分开。"
        case .adjustSwerveBody: return "弧线（Swerve）发生在行进途中。加塞并带有杆身仰角时，台呢摩擦会使母球路线逐渐向加塞一侧弯回；仰角、速度、行程和上下旋都会影响弯回的过程。理想水平出杆、纯侧旋的母球，不会只因为有左右塞就必然画出明显弧线。"
        case .adjustCombined: return "挤偏先改变出发方向，弧线再改变到达位置和入射方向，碰球时还可能产生投掷。最终需要让向哪边、让多少，要看这些作用合起来的结果。换距离或力度以后，原来合适的让点就未必仍然合适。"
        case .adjustSpinLink: return "母球旋转状态与分离角见「旋转与加塞」；本页只讲加塞对瞄准线的影响。"
        case .adjustSolverTitle: return "自动求解在替你算什么"
        case .adjustShotA: return "档 A · 中杆中速"
        case .adjustShotB: return "档 B · 低杆轻推+左塞"
        case .adjustSolverBody: return "自动求解会在当前模拟条件下尝试不同的瞄准方向，计算母球怎样到达目标球、碰后目标球朝哪里走，再寻找通向袋口的方向。上图固定比较两套打法：A 是中杆中速无塞，B 是低杆轻推加左塞。它们的力度和打点同时不同，所以两条线的差别是综合结果，不能只归因于其中一个因素。"
        case .adjustChecklist: return "判断修正时，先核对这些条件"
        case .adjustAimLink: return "切球角 · 假想球 · d = 2R·sinθ"
        case .adjustMethodsLink: return "管道 · 接触点 · 平行线"
        case .adjustSpinDetail: return "旋转四态 · 分离角 · 打滑极限"
        case .adjustPractice: return "实战启示"
        case .adjustSolverCTA: return "自动求解 · 力度与塞如何改瞄准线"
        case .adjustDrill: return "练挤偏认知"
        case .adjustDrillDetail: return "直球近台 · 比较带塞后的瞄准变化"
        case .aimContactTag: return "接触点"
        case .adjustIdeal: return "理想进球线"
        case .adjustActual: return "实际离开"
        case .adjustFriction: return "摩擦"
        case .adjustBase: return "基准"
        case .adjustNearCenter: return "≈中杆"
        case .adjustRealPath: return "实际轨迹"
        case .adjustLive: return "实况参数"
        case .adjustHeight: return "高低杆"
        case .adjustSide: return "左右塞"
        case .adjustNone: return "中塞 0"
        case .adjustInfeasible: return "当前参数下几何不可行"
        case .adjustThrowAngle: return "投掷角 ≈ {value}°"
        case .adjustSpeed: return "力度 {value} · {tier}"
        case .adjustThin: return "偏薄侧"
        case .adjustFull: return "偏厚侧"
        case .adjustBias: return "偏差 {value}°（{side}）"
        case .adjustSquirt: return "挤偏 ≈ {value}°"
        case .adjustNegative: return "负值 = 向右"
        case .adjustPositive: return "正值 = 向左"
        case .adjustNoSquirt: return "无挤偏"
        case .adjustDrift: return "弧线横向漂移 ≈ {value} mm（{side}）"
        case .adjustStraight: return "近似直"
        case .adjustBendLeft: return "向左弯"
        case .adjustBendRight: return "向右弯"
        case .adjustLight: return "轻力"
        case .adjustLightEffect: return "留意投掷与弯回的变化"
        case .adjustLightNote: return "仍要比较碰球速度、旋转和行程"
        case .adjustCutEffect: return "半球附近的斯登球值得特别留意"
        case .adjustCutNote: return "投掷不会随切角无限增大"
        case .adjustHighEffect: return "检查到达时是怎样的前旋"
        case .adjustHighNote: return "不能一律按「瞄厚一点」处理"
        case .adjustLowEffect: return "检查后旋是否还保留到碰球"
        case .adjustLowNote: return "打低不等于到达时仍有后旋"
        case .adjustLeftEffect: return "母球通常先向杆线右侧挤偏"
        case .adjustLeftNote: return "最终让点还取决于弧线和投掷"
        case .adjustInitial: return "挤偏"
        case .adjustInitialEffect: return "先看打点和球杆特性"
        case .adjustInitialNote: return "起始偏角与最终横向偏差要分开"
        case .adjustCurve: return "弧线"
        case .adjustCurveEffect: return "看仰角、速度和行程"
        case .adjustCurveNote: return "它发生在途中，不是出杆瞬间的偏角"
        case .adjustEnlarge: return "Δ ×{value} 夸大"
        case .adjustThinner: return "较中杆薄"
        case .adjustFuller: return "较中杆厚"
        case .adjustTag: return "挤偏 {value}°"
        case .adjustPracticeGuide: return "练习时，先固定一个容易重摆的球形，用熟悉的力度和打点建立参照。再一次改变一项，观察目标球偏向哪里，并检查出杆是否按原计划完成。把调整后的瞄准与这套打法一起记住；换球距或换球台后，再重新核对。也可以到「{page}」中比较不同打法的瞄准线，帮助理解变化从哪里来。"
        case .atlasCutShort: return "切角"
        case .atlasHeightLegend: return "八档高低杆，高杆在上低杆在下，至少留一档"
        case .atlasSideLegend: return "8 档左右塞色序，点选开关轨迹，左塞在上右塞在下，至少留一档"
        case .atlasKeepOne: return "至少保留一档轨迹"
        case .atlasHidePath: return "轻点隐藏这条轨迹"
        case .atlasShowPath: return "轻点显示这条轨迹"
        case .atlasComputing: return "计算中…"
        case .atlasPlaceBalls: return "请摆好母球与目标球"
        case .atlasIncomplete: return "部分轨迹模拟未完成，请调整击球参数后重试"
        case .atlasHighSpeed: return "高力度"
        case .atlasMinSpeed: return "最低力度"
        case .theoryT03Heading: return "先找切线，再判断母球会怎样偏离"
        case .theoryT03Lead: return "切线给碰后的母球一个方向参照。到球时几乎没有前后旋，路线接近这个方向；带着前旋或后旋时，后续路线会向不同一侧弯开。"
        case .theoryT03Caption: return "两球接触处的切线垂直于连心线。判断球心路线时，要把同方向的参照线移到碰撞时的母球中心。"
        case .theoryT03Default: return "默认切角 30°，也就是半球。图中目标球进球方向固定，因此与它垂直的切线方向也固定。"
        case .theoryT03Adjusted: return "本图改变母球入射方向，目标球进球方向保持不变。三条路径用于比较杆法，不是当前切角下的精确轨迹。"
        case .theoryT03Why: return "切线给了我们什么参照"
        case .theoryT03Geometry: return "先把碰撞时的两个球心连起来，再找垂直于连心线的方向，这就是这里说的切线方向。几何方向本身不随力度变化，但实际母球是否沿它走，还要看碰撞条件和旋转。"
        case .theoryT03Legend: return "图中按理想碰撞画出连心线与目标球方向的对应，直角标记说明垂直关系。实战中的投掷可能使目标球偏离连心线方向。"
        case .theoryT03Mechanics: return "在等质量、完全弹性且忽略球间摩擦的模型里，母球沿连心线的速度分量传给目标球，切向分量保留下来，因此碰后瞬间沿切线方向运动。真实碰撞会有能量损失和摩擦，所以把切线当参照比把它当绝对路线更合适。"
        case .theoryT03Baselines: return "90° 法则用它描述斯登球的分离方向；30° 法则则继续考虑自然滚动母球碰后的旋转变化。两者有关联，但角度的测量基准不同。"
        case .theoryT03References: return "三条参考线"
        case .theoryT03Compare: return "同一球形下，改变到球时的前后旋，可以比较母球怎样从切线附近向两侧偏开。先认识方向差别，再到演示页看完整路线。"
        case .theoryT03SpinColumn: return "碰撞瞬间的旋转"
        case .theoryT03PathColumn: return "母球碰后怎么走"
        case .theoryT03Stun: return "斯登"
        case .theoryT03StunSpin: return "几乎没有前后旋"
        case .theoryT03StunPath: return "碰后大致沿切线方向走"
        case .theoryT03Roll: return "自然滚动"
        case .theoryT03RollSpin: return "前进与转动匹配"
        case .theoryT03RollPath: return "后续向前弯；合适厚度内，相对碰前方向偏约 30°"
        case .theoryT03Backspin: return "后旋"
        case .theoryT03DrawSpin: return "到球时仍在倒转"
        case .theoryT03DrawPath: return "后续向后旋一侧弯，幅度取决于剩余后旋与球形"
        case .theoryT03Schematic: return "图上三条是教学折线示意（相对进球线 90° / 60° / 120°），用来记住三种走向；实战分离角随切角、力度与滑动→滚动进度连续变化，见「{page}」。"
        case .theoryT03Sliding: return "看的是碰球时的状态。母球带后旋时也可能在台呢上滑动，所以不能把所有滑动都叫斯登；斯登特指到球时几乎没有前后旋。"
        case .theoryT03Early: return "碰后最初那段路线也要看"
        case .theoryT03Curve: return "带前后旋时，母球碰后会逐渐改变方向。靠近碰撞点的路线可能看起来接近切线，但不代表它先走完一段固定直线才开始转弯。同样旋转状态下，速度越快，方向变化展开的距离通常越长。"
        case .theoryT03Check: return "因此，切线附近有球或袋口时，不能只看母球最终朝向。要同时检查最初离开的位置、弯曲过程以及之后的停位。"
        case .theoryT03Find: return "怎么在台上把切线找出来"
        case .theoryT03Ghost: return "先按理想进球方向找到假想球，再过假想球中心看一条垂直方向。这样观察的是母球球心将经过的位置，不会把两球接触处的切线误当球心路线。"
        case .theoryT03Cue: return "球杆比一下"
        case .theoryT03CueDetail: return "练习时用杆身在空中比出与目标球进球方向垂直的方向，不碰动台上的球，再把这个方向对应到假想球中心。"
        case .theoryT03Fingers: return "三指量一下"
        case .theoryT03FingersDetail: return "手指可以帮助估计通道宽度，但每个人的手宽不同。先与实际球径对照；判断会不会碰到旁边的球，还要给母球本身的半径留位置。"
        case .theoryT03GestureDetail: return "用手势比较两条方向。使用 30° 口诀时，一指要沿母球碰前方向，不能把切线当作 30° 的起点；后旋也没有统一偏 30° 的规则。"
        case .theoryT03Position: return "用切线挑走位"
        case .theoryT03NextLine: return "估出母球碰后大致会走到哪之后，再想一下下一杆的进球线——也就是下一颗目标球到袋口那条线，往母球这一侧延长出来。"
        case .theoryT03Zone: return "如果母球能沿着所需落位区较长的方向进入，走长或走短一点仍可能留下合适角度。横穿很窄的区域时，力度就更难控制。先选有余量的路线，再配合打点和力度，不为追求一条线而增加不必要的难度。"
        case .theoryT03FullHit: return "垂直于连心线的方向始终可以作为几何参照；母球严格沿这个方向离开，则有理想碰撞的前提。直球时没有侧向速度分量，斯登接近停住，前旋会跟进，后旋会拉回。"
        case .theoryT03Distinctions: return "两个容易混的说法"
        case .theoryT03Finish: return "切线方向不等于最终停位：即使斯登方向判断正确，速度和之后的吃库仍会影响停点。"
        case .theoryT03Cut: return "切线 ≠ 切角：切线是一条几何方向，切角是瞄准线与进球线的夹角。"
        case .theoryT03MistakeFinish: return "「母球沿切线走」= 母球最后停在切线上"
        case .theoryT03ExplainFinish: return "斯登时可以沿切线估方向；带前后旋时，后续路线会弯开。还要把吃库和速度一起考虑，才能判断停位。"
        case .theoryT03MistakeHigh: return "打高杆、距离又近，以为母球会「立刻往前跑」"
        case .theoryT03ExplainHigh: return "先观察母球从碰撞点怎样离开，再看前旋如何改变后续路线。不要把高杆理解成母球一碰球就沿目标球方向前进。"
        case .theoryT03MistakeLine: return "把切线画成沿着连心线的方向"
        case .theoryT03ExplainLine: return "切线垂直于连心线，两者正好差 90°。画反了，预测出来的母球路线会完全错。"
        case .theoryT03Centers: return "连心线"
        case .theoryT09Heading: return "先明确加塞的目的，再选需要的塞量"
        case .theoryT09Lead: return "如果不加左右塞就能完成进球和走位，可以先选这条更熟悉的路线。需要改变吃库方向或完成特定走位时，再用足够完成任务的塞量，不把加塞变成每杆的习惯动作。"
        case .theoryT09Caption: return "不加塞仍可使用高杆、低杆或斯登。少用不必要的塞，与练好加塞技术并不矛盾。"
        case .theoryT09Effects: return "加塞后，要多判断哪些变化"
        case .theoryT09Phases: return "加塞时，母球出手可能偏离杆身指向，这叫挤偏；行进途中，侧旋配合抬杆会使路线弯曲，这叫弧线；碰撞时，球间摩擦还可能改变目标球的方向，这叫投掷。先分清变化发生在哪个阶段，才知道该观察什么。"
        case .theoryT09Combine: return "三种效应可能相互抵消，也可能加强，不能把误差简单相乘。不加塞也可能有切球投掷；合适的外侧塞可减小它，但仍要考虑挤偏和弧线。"
        case .theoryT09Distance: return "距离越长，出手方向的一点偏差越容易变成明显的位置偏差。实际难度还取决于塞量、速度、抬杆、球杆和球台条件，不能用一个固定的精度百分比概括所有长台加塞球。"
        case .theoryT09Technique: return "先把打点和补偿练稳定"
        case .theoryT09Stroke: return "加塞确实能扩展走位选择，但效果要靠稳定的打点和速度来重复。只说「松握一点」或「抖一下手腕」，并不能说明母球会带多少侧旋，更不能代替瞄准修正。"
        case .theoryT09Experiment: return "练习时，先固定球形、速度和抬杆程度，只改变一个条件，观察母球出手、目标球方向和吃库后的变化。这样积累的参照，才能用到比赛里。"
        case .theoryT09Equipment: return "球杆能帮到哪里"
        case .theoryT09Shaft: return "低偏杆可以减小挤偏，但不会消除弧线和投掷。换杆后仍需重新熟悉补偿量；不要把器材变化当成免修正。"
        case .theoryT09Order: return "加塞量的四级优先"
        case .theoryT09Amount: return "加多少"
        case .theoryT09When: return "什么时候用"
        case .theoryT09None: return "不加塞"
        case .theoryT09NoneDetail: return "先看是否已有合适路线"
        case .theoryT09Little: return "少量塞"
        case .theoryT09LittleDetail: return "先试能否完成需要的调整"
        case .theoryT09More: return "增加塞量"
        case .theoryT09MoreDetail: return "少量不够时，重新核对补偿"
        case .theoryT09Far: return "较大偏心"
        case .theoryT09FarDetail: return "需要专门练习，留意打滑风险"
        case .theoryT09OrderScope: return "这里的四级表示选择顺序，不是统一的打点刻度。高低杆可以提供不加左右塞的替代路线，但也要控制到球时的旋转状态。"
        case .theoryT09Choose: return "决定加不加塞"
        case .theoryT09CheckRoute: return "先看不加塞的路线"
        case .theoryT09CheckRouteDetail: return "结合到球时的旋转状态，用 30°、90°和切线判断方向，再看力度是否好控制。"
        case .theoryT09Vertical: return "再试上下旋"
        case .theoryT09VerticalDetail: return "比较高杆、低杆或斯登能否完成走位，选自己更熟悉、落位范围更宽的方案。"
        case .theoryT09Purpose: return "说清加塞的收益"
        case .theoryT09PurposeDetail: return "例如改变吃库后的方向，或减少切球投掷。先用较少的塞量试出效果，再决定是否增加。"
        case .theoryT09Long: return "长距离再比较一次"
        case .theoryT09LongDetail: return "距离长、目标薄或落位区窄时，补偿更难重复。重新比较路线收益与自己的实际把握。"
        case .theoryT09Questions: return "每次加塞前的四问"
        case .theoryT09What: return "① 这点塞具体要改变什么？有没有更熟悉的替代路线？"
        case .theoryT09Less: return "② 少一点塞能否达到同样目的？"
        case .theoryT09Tried: return "③ 当前距离和角度下，我练过这种补偿吗？"
        case .theoryT09Combined: return "④ 挤偏、弧线和投掷的综合影响，是否已考虑到瞄准里？"
        case .theoryT09Useful: return "什么时候仍要加塞"
        case .theoryT09Reliable: return "当需要调整吃库后的方向和速度，或某条路线用侧旋更容易完成时，加塞就是有用的工具。判断标准是它是否让整杆球更可靠，而不是塞量越少就一定越好。"
        case .theoryT09Elevation: return "绕过障碍的明显弧线球还涉及抬杆和专门技术，不能理解成普通水平加塞就能拐弯。加塞后的碰撞判断，要以母球实际到球方向为参照，不能直接沿用杆身指向。"
        case .theoryT09MistakeHabit: return "每杆都习惯性加一点塞"
        case .theoryT09ExplainHabit: return "先说明它要完成什么。没有明确收益的加塞，只会增加需要判断的变化。"
        case .theoryT09MistakeWrist: return "以为某种握杆或抖腕能改掉挤偏比例"
        case .theoryT09ExplainWrist: return "先稳定打点、速度和抬杆，再练补偿。动作名称本身不能保证消除挤偏。"
        case .theoryT09MistakePro: return "看职业加塞就照着加"
        case .theoryT09ExplainPro: return "先看他为什么用塞、路线有什么收益，再用自己的练习结果判断是否适合照用。"
        case .theoryT09Squirt: return "挤偏"
        case .theoryT09SquirtDetail: return "出手时偏离杆身方向"
        case .theoryT09Swerve: return "弧线"
        case .theoryT09SwerveDetail: return "途中因侧旋和抬杆弯曲"
        case .theoryT09Throw: return "投掷"
        case .theoryT09ThrowDetail: return "碰撞摩擦改变目标球方向"
        case .theoryT09Stages: return "分清三个阶段"
        case .theoryT09Result: return "综合判断：可能抵消，也可能加强"
        case .theoryT09EffectsAX: return "出手看挤偏，途中看弧线，碰撞看投掷；综合影响可能抵消，也可能加强。"
        case .theoryT09RankZero: return "0 不加塞"
        case .theoryT09First: return "默认首选"
        case .theoryT09RankOne: return "1 少量塞"
        case .theoryT09Test: return "先试够不够"
        case .theoryT09RankTwo: return "2 增加塞量"
        case .theoryT09Adjust: return "核对补偿"
        case .theoryT09RankThree: return "3 大偏心"
        case .theoryT09Train: return "专门练习"
        case .theoryT09OrderAX: return "加塞的选择顺序：先看不加塞的路线，再试少量塞，需要时增加塞量；较大偏心需要专门练习。这不是统一的打点刻度。"
        case .learnSpinControl: return "拖动切角改变球形，再选择旋转状态比较方向。三条线是示意，不随切角计算精确分离角；默认球形为 30° 半球。"
        case .learnSpinHeading: return "看打点，也要看碰球时的旋转"
        case .learnSpinLead: return "打了低杆，母球碰后却没有拉回来，并不一定是打点选错了。后旋可能在到达目标球之前已经消失。判断碰后走向，要把打点、力度和球距联系起来，看看母球碰球时还带着怎样的旋转。"
        case .learnSpinIntroNote: return "先比较前后旋怎样影响碰后路线，再看左右塞怎样影响吃库。加塞带来的瞄准变化，另见「{page}」。"
        case .learnSpinTangent: return "从切线看前旋与后旋"
        case .learnSpinTangentLead: return "先把目标球离开方向当作参照，与它垂直的方向就是切线。忽略球间摩擦时，切球后的母球最初沿切线出发，随后前旋或后旋通过台呢摩擦改变路线。图中用三条直线概括最终偏向哪边；点选状态可以高亮对应线。"
        case .learnSpinState: return "旋转状态"
        case .learnSpinReference: return "示意角 ≈ {angle}°"
        case .learnSpinStun: return "斯登（Stun）：碰球时几乎没有前旋和后旋。切球后母球大致沿切线走，与目标球离开方向约成 90°，这就是切线法则。正球打成这种状态时，母球才会留在碰撞附近，也就是定杆。"
        case .learnSpinFollow: return "前旋：碰球后，母球路线逐渐向前偏离切线。自然滚动是前旋的一种特定状态；切角约在 14°–49° 时，最终路线相对原入射方向大约偏转 30°。这是方便估计的 30° 法则，不能套在所有高杆球上。"
        case .learnSpinDraw: return "后旋：碰球时若还保留后旋，母球路线会逐渐向切线后方偏。在这类理想切球中，最终路线与目标球方向的夹角大于 90°；具体能拉回多少，取决于剩余后旋、速度和切角。"
        case .learnSpinGuideNote: return "图中相对进球线固定画出 90°、60°、120°，只帮助辨认切线、前偏和后偏，不表示真实轨迹会沿直线立即转向。上面的 30° 法则则以原入射方向为基准，两种角度不要混用。要比较不同打点的模拟轨迹，可打开「{page}」。"
        case .learnSpinTerms: return "母球旋转状态"
        case .learnSpinStunTerm: return "母球仍在前进，但几乎没有前后旋。这是滑动的一种特殊状态，不能把所有滑动都叫斯登。"
        case .learnSpinRollTerm: return "前进速度与向前滚动的转速匹配：v = Rω。球与台呢的接触处没有相对滑动。"
        case .learnTopspin: return "前旋"
        case .learnSpinTopTerm: return "球向前转，但转速未必与行进速度匹配；有前旋，不一定已经自然滚动。"
        case .learnSpinBackTerm: return "球向前走，却向后转。台呢摩擦会逐渐消耗后旋，碰球时是否还剩下后旋很关键。"
        case .learnSpinTransition: return "以低杆为例，母球可能先带后旋向前滑行，随后后旋减到接近零，再逐渐获得前旋，最后进入自然滚动。碰球可能发生在这段过程中的任何时刻。同样的打点，换了球距或力度，碰球时的状态就可能不同；高杆也可以很快进入自然滚动，不必先经历无旋阶段。"
        case .learnSpinAimNote: return "切角、假想球与瞄准点本身见「{page}」；本页不重复瞄准几何。"
        case .learnSpinTip: return "打点如何产生旋转"
        case .learnSpinTipLead: return "从出杆方向看，皮头打在球心上方或下方，会产生不同的前后旋；打在左侧或右侧，则会加入侧旋，也就是左右塞。上下与左右打点可以组合，但偏离球心越多，越需要控制好出杆。"
        case .learnSpinTipVertical: return "高杆和低杆先改变的是母球出发时的旋转。能有多少旋转保留到碰球，要结合力度和路程判断，再据此预计碰后路线。"
        case .learnSpinTipSide: return "左右塞常用来调整吃库后的路线，但它的影响从出杆时就开始了。即使母球还没碰到库，也可能需要考虑挤偏、弧线和球间投掷。"
        case .learnSpinTipNote: return "图中虚线圈半径约为球半径的 {percent}，与 App 可选打点范围一致。它是练习时的范围参照，圈内也仍需良好的皮头、巧粉和出杆。"
        case .learnSpinLimit: return "最小加塞与打滑极限"
        case .learnSpinMinimum: return "先用厚薄、力度和高低杆安排路线；如果已经能到合适的位置，就不必额外加左右塞。确实需要改变吃库路线时，再用能完成目的的塞量。这样更容易分清失误来自瞄准、力度，还是加塞后的补偿。"
        case .learnSpinOffset: return "打点越靠近球边，越容易滑杆。App 将可选打点限制在球半径的 {percent}，即约 {radius}R 范围内。这个距离按上下和左右的合成偏移计算：已经打得很高或很低时，就不能再横向加同样多的塞。"
        case .learnSpinLimitNote: return "真实的滑杆边界还受皮头、巧粉和击球条件影响。练习从较小偏移开始，不要把图中的边界当作每杆都要打到的位置。"
        case .learnSpinRail: return "左右塞与吃库反弹"
        case .learnSpinRailLead: return "碰库时，母球的侧旋会通过与库边的摩擦改变反弹方向。「入射角约等于反射角」可以作为最初的镜面参照，但真实库边并不是镜子；即使没有左右塞，速度、前后旋和库边条件也会让结果偏离这个参照。"
        case .learnSpinRunning: return "顺塞（Running）：在当前这次吃库中，侧旋有助于母球继续沿库边的行进方向走。与相近条件下的无塞球比较，反弹通常更开，也就是更偏离库边法线。"
        case .learnSpinReverse: return "逆塞（Reverse）：侧旋与这次沿库行进的方向相反，反弹通常更收，靠近库边法线；塞量足够大时，还可能改变沿库方向。"
        case .learnSpinSideSense: return "左塞不固定等于顺塞，右塞也不固定等于逆塞，要看母球碰哪条库、从哪边来。先比较同一入射路线下的变化，再把它用到需要改变吃库方向的走位中。"
        case .learnSpinRailNote: return "这幅图只比较反弹变开、变收的方向，不给出实测角度。想进一步比较不同塞量，可以打开「{page}」查看对应模拟轨迹。"
        case .learnSpinAtlasOpen: return "打开{page}"
        case .learnSpinAtlasDetail: return "中杆 · 8 档左右塞 · 吃库后出射"
        case .learnSpinAdjust: return "加塞还会改变瞄准"
        case .learnSpinAdjustDetail: return "加塞后，母球可能不沿杆指向直走，目标球也可能因碰撞摩擦偏离理想离开方向。因此先确定要用什么打法，再核对瞄准，比先瞄好、临出杆才决定加塞更容易保持一致。"
        case .learnSpinCorrectionDetail: return "投掷 · 挤偏 · 弧线：几何之外的偏差"
        case .learnSpinSquirt: return "练挤偏认知"
        case .learnSpinSquirtDetail: return "直球近台 · 比较带塞后的瞄准变化"
        case .learnSpinChartDetail: return "8 档高低杆 · 碰后轨迹对比"
        case .learnSpinAimDetail: return "切角 · 假想球 · 接触点"
        case .learnSpinHigh: return "高杆 → 前旋"
        case .learnSpinLow: return "低杆 → 后旋"
        case .learnSpinLeft: return "左塞 → 侧旋"
        case .learnSpinRight: return "右塞 → 侧旋"
        case .learnSpinCircle: return "虚线内：建议打点范围"
        case .learnSpinRadius: return "打点范围 ≤ {radius}R"
        case .learnSpinInside: return "区内：塞可传递"
        case .learnSpinOutside: return "区外：易滑杆"
        case .learnSpinIncoming: return "入射"
        case .learnSpinPlain: return "无塞"
        case .learnSpinOpens: return "顺塞更开"
        case .learnSpinCloses: return "逆塞更闭"
        case .learnSpinStunTag: return "切线 90°"
        case .learnSpinFollowTag: return "前旋前弯"
        case .learnSpinDrawTag: return "后旋后弯"
        case .theoryT03CentersAX: return "碰撞时的两球连心线"
        case .theoryT03RightAngle: return "切线与连心线成 90°"
        case .learnSpinStunPath: return "母球沿切线离开，示意分离角 90°"
        case .learnSpinFollowPath: return "母球带前旋，碰后向前弯"
        case .learnSpinDrawPath: return "母球带后旋，碰后向后弯"
        case .learnSpinWider: return "顺塞通常让反弹角更大"
        case .learnSpinNarrower: return "逆塞通常让反弹角更小"
        case .learnSpinRailEntry: return "母球入射方向"
        case .learnSpinRailNoSide: return "无左右塞时的反弹"
        case .chartControls: return "从 0° 正球拖到 90° 擦边极限，比较瞄准点、接触点和偏移量。90° 只表示几何边界。"
        case .chartCompare: return "拖动查看瞄准点与接触点"
        case .chartGuide: return "先选一个切角，看红色瞄准点离目标球心多远，再与绿色接触点比较。它们作用不同：红点帮助确定母球球心的行进方向，绿点表示两球应该在哪里相碰。这里先看几何关系，不包含力度和加塞后的修正。"
        case .chartRatio: return "偏移 / 球径"
        case .chartPocket: return "袋口方向"
        case .chartAim: return "瞄准点"
        case .chartOffset: return "d 是目标球心到瞄准线的垂直距离，也就是球心到红点的距离。θ 是切角，R 是球半径。注意量取方向垂直于瞄准线，不是垂直于进球线。"
        case .chartDiameter: return "表中的「偏移%」以一个球的直径为 100%，即 d ÷ 2R；d/R 则以半径为单位。比如 30° 时，偏移为 50%，d/R = 1，表示瞄准点偏离球心一个半径。等比例投影下，重叠厚度 = 100% − 偏移%，所以此时是半球。"
        case .chartSize: return "「d(mm)」按球径 57.15 mm 计算。换用其他球径时，毫米数会变，但 d/R、偏移百分比和对应切角不变。完整推导见「瞄准原理」。"
        case .chartEstimate: return "实战估角：中心连线法"
        case .chartEstimateGuide: return "实际球桌上没有画出的假想球，可以先用母球与目标球的球心连线，和进球线比较，大致估计切角。但球心连线不是正确的切球瞄准线，两者有一个角度差。下面固定为 30° 球形，只改变母球到假想球的距离，看看这个近似差在哪里。"
        case .chartError: return "估角误差 Δ"
        case .chartErrorGuide: return "两线夹角 = 用中心连线估角时引入的角度误差"
        case .chartDistance: return "到假想球的距离"
        case .chartEstimateNote: return "把母球移远，白色瞄准线与金色球心连线的夹角会缩小；移近，差别就更明显。因此球心连线更适合用来粗估较远球形，近距离切球需要更仔细地找假想球或接触点关系。这里只说明估角近似变得更接近，并不表示远台更容易打进。"
        case .chartAimLine: return "真实瞄准线"
        case .chartCenters: return "中心连线"
        case .chartTable: return "对照表"
        case .chartPercentage: return "偏移%"
        case .chartName: return "通称"
        case .chartCurve: return "d/R = 2sin(θ) 曲线"
        case .chartCurveNote: return "偏移量随切角增大而增加，但不是每增加 5° 就移动相同的距离。曲线前段上升较快，靠近 90° 时逐渐变平。可以用它核对趋势，再回到上面的图看具体位置。"
        case .aimCheck: return "检验你的估角直觉"
        case .aimTerms: return "先看清一杆球里的点和线"
        case .aimIntro: return "想把目标球送向袋口，首先要确定母球从哪里碰上它。下面先看最基本的几何关系：两球大小相同，暂不计碰撞摩擦和母球途中偏转。后面的「瞄准修正」再讨论实际击球为什么会与这个参照有差别。"
        case .aimContactGuide: return "接触点是目标球背向袋口一侧、进球线穿过球面的那个点。它告诉你两球应该在哪里相碰，并不是让母球球心直接朝它走。切球时这样直瞄，通常会把球打厚；正球时，两者才在同一条瞄准方向上。"
        case .aimWhy: return "为什么用角度瞄准"
        case .aimTop: return "从上方看，两球的位置和目标球的进袋方向比较容易分辨。我们用切角 θ 描述这一杆有多厚或多薄：θ 越大，需要碰到的部分越薄。"
        case .aimPerspective: return "俯身以后，球位关系没有变，但你看到的是带有远近和遮挡的画面，角度不再像俯视图里那样好读。这时需要把对角度的判断，落到眼前的瞄准方向上。"
        case .aimRelationship: return "角度与瞄准点偏移之间有确定的几何关系：d = 2R × sin(θ)。理解它，可以帮助你把「大约多少度」与「应该瞄多偏」联系起来。练熟一些典型球形后，就不必每杆临时计算。"
        case .aimDefinition: return "什么是切角 θ"
        case .aimDefinitionBody: return "切角 θ 是母球入射方向与目标球预期进袋方向的夹角。正球是 0°，越接近 90° 越薄；90° 是擦边的几何极限，不能当作正常有撞击量的进球。图中把两条线反向延长，在假想球心后方标出相同的夹角，方便避开球体读图。"
        case .aimDerive: return "公式从哪来"
        case .aimDeriveBody: return "这里的偏移量 d，指目标球心到瞄准线的垂直距离。看清下面这个直角三角形，就能知道它与切角有什么关系。"
        case .aimTriangle: return "几何推导（速查）"
        case .aimTriangleOne: return "假想球心 G 在进球线的反向延长线上，与目标球心 T 相距恰好 2R（两球相切时球心距 = 两个半径）。"
        case .aimTriangleTwo: return "从 T 向瞄准线作垂线，得到直角三角形：斜边 GT = 2R，G 处的夹角就是切角 θ。"
        case .aimTriangleThree: return "直角三角形中「对边 = 斜边 × sin(夹角)」，所以垂线段长 d = 2R × sin(θ)。这条垂线的垂足就是瞄准点：它到目标球心的距离恰好是 d。"
        case .aimTriangleSide: return "角度越大，d 越大，瞄准点越偏离目标球心。还要结合球在袋口哪一侧，判断偏向左还是右；公式给出的是距离大小。"
        case .aimFormula: return "核心公式"
        case .aimFormulaBody: return "需要核对数值时，可以查下面的公式。R 是球半径，2R 就是一个球的直径。"
        case .aimQuick: return "速查表"
        case .aimHalfExample: return "30° 示例：sin(30°) = 0.5，因此 d = R。沿瞄准方向看，母球球心的行进线恰好对着目标球边缘，这就是半球的几何关系。"
        case .aimDerived: return "派生公式"
        case .aimContactFormula: return "接触点偏移 = R × sin(θ)"
        case .aimContactHalf: return "同样沿垂直于瞄准线的方向量取，接触点相对目标球心的偏移只有 d 的一半。这也是切球时不能让母球球心直接瞄向接触点的原因。"
        case .aimGhostMethod: return "假想球法（Ghost Ball）"
        case .aimPocketStep: return "确定进球线"
        case .aimPocketStepBody: return "连接目标球中心与袋口中心点。"
        case .aimGhostStep: return "放置假想球"
        case .aimGhostStepBody: return "在目标球背向袋口的一侧，想象一颗与母球等大的球，让它与目标球相切。两个球心相距 2R，连心线与进球线重合。用向量表示，就是：假想球心 = 目标球心 − 2R × 进球方向单位向量。"
        case .aimStrokeStep: return "沿瞄准线出杆"
        case .aimStrokeStepBody: return "让母球球心朝假想球心走，母球到达那里时，就会在预期位置碰上目标球。先用这条线建立几何参照，实际需要的让点，再结合力度和杆法判断。"
        case .aimFullness: return "厚薄球概念"
        case .aimOverlap: return "厚薄说的是沿瞄准方向看，两球横向重叠的比例。这里用等比例投影示意：满球全部重叠，四分之三球重叠 75%，半球重叠 50%。它们适合用来记住常见球形，真实低视角下还要考虑透视。"
        case .aimCenterG: return "G 假想球心"
        case .aimCenterT: return "T 目标球心"
        case .aimCenterF: return "F 瞄准点"
        case .aimCueDefinition: return "你用球杆直接击打的白球。"
        case .aimTargetDefinition: return "你想送进袋口的球。"
        case .aimGhostDefinition: return "与母球等大的虚拟球（虚线圈）：碰撞瞬间母球应到达的位置，恰好与目标球相切。"
        case .aimLineDefinition: return "连接母球球心与假想球球心的直线（白色实线），给出这杆球的几何瞄准方向。"
        case .aimPocketDefinition: return "目标球球心 → 袋口中心的直线（随目标球本色的虚线）。"
        case .aimPointDefinition: return "瞄准线与「过目标球心、垂直于瞄准线的直线」的交点（红点）。它参考目标球定义：瞄准线穿过目标球时在球内/球面上，从旁边经过时在球外——不是假想球心。"
        case .aimTouchDefinition: return "碰撞瞬间两球球面相触的点（绿点），在目标球表面、两球心连线上。"
        case .aimVariableD: return "目标球心到瞄准线的垂直距离；横向均以垂直于瞄准线为准"
        case .aimVariableR: return "球半径（本页按球径 57.15 mm，即 R = 28.575 mm）"
        case .aimVariableCut: return "切角（0°–90°）"
        case .aimVariableRatio: return "= 2sin(θ)，无量纲比"
        case .aimStep: return "步骤 {count}"
        case .aimTouchTitle: return "接触点"
        case .methodGuide: return "先选一个切角，再往下比较不同方法。所有图都会跟着变化；默认 30°，也就是半球。"
        case .methodIntro: return "三种常用瞄准法"
        case .methodIntroDetail: return "知道母球应到达假想球的位置，还要在出杆时找到容易辨认的参照。管道法看路线的宽度，接触点法看两个对应点，平行线法则把这两个点的连线移到母球球心。先用同一杆球比较它们，看看自己更容易理解哪一种。"
        case .methodScope: return "下面都以不计摩擦和偏转的几何关系为基础，与「瞄准原理」中的 d = 2R × sin(θ) 一致。它们帮助你确定起始方向；换力度或加塞后的调整，另见「瞄准修正」。"
        case .methodLegend: return "符号图例"
        case .methodOverlapTitle: return "补充：重合比例法（厚薄法）"
        case .methodOverlapDetail: return "也可以把注意力放在厚薄上：沿瞄准方向看，母球的轮廓要与目标球重叠多少？重叠越多，切角越小。拖动页顶切角，比较满球、四分之三球和半球这些熟悉的参照，再看它们之间的球形。"
        case .methodOverlapNote: return "等比例投影下，sin(θ) = 1 − 重合比例，因此 d/R = 2 × (1 − 重合比例)。图表用这一关系展示厚薄；真实站位的透视会改变画面，不能直接拿屏幕上两球的大小和重叠量代入。接近常用厚度时，对应表行会高亮。"
        case .methodCurrent: return "当前厚度"
        case .methodChartDetail: return "常用角度的瞄准点速查"
        case .methodCorrectionDetail: return "投掷 · 高低杆 · 加塞对瞄准的修正"
        case .methodPrincipleDetail: return "瞄准原理 · 切角与 d = 2R·sin(θ)"
        case .methodTubeTitle: return "管道瞄准法（隧道瞄准法）"
        case .methodTubeOne: return "先把目标球到袋口的路线想象成一条管道，管道半径与球半径 R 相同，宽度就是一个球径。"
        case .methodTubeTwo: return "再给母球的入射路线画出同样宽的管道。图中黄管通向袋口，白管从母球通向碰撞位置。"
        case .methodTubeThree: return "在碰撞位置，两段管道的端部恰好相切时，母球到达假想球的位置，两球在 Q 点接触。这里比较的是入射段与离开段，不是两条无限延长的直管。"
        case .methodTubeNote: return "试着把白管往两侧转一点，观察端部由相切变成相交或分离。这种看法把两球的半径也包括进来，避免只盯着目标球表面的一个点。"
        case .methodLocal: return "局部试瞄"
        case .methodLocalDetail: return "仅本管道节 · 不改页顶 θ"
        case .methodTrial: return "试瞄角 φ"
        case .methodTrialNote: return "拖动 φ，只改变这一幅图的试瞄方向。看两管怎样由相切变为相交或分离；偏得很远时，也可能从另一侧完全错开。接近正确角度会自动贴合；改变页顶 θ 后，这里会回到新球形的正确方向。"
        case .methodContactQ: return "Q 接触点"
        case .methodPocketTag: return "进球管道"
        case .methodTrialTag: return "试瞄管道"
        case .methodContactTitle: return "接触点瞄准法（点对点）"
        case .methodReplay: return "重播碰合过程"
        case .methodContactOne: return "先找目标球上的 Pt：沿进球线，取背向袋口一侧的球面点。"
        case .methodContactTwo: return "再找母球上的 Pc：从母球球心出发，沿目标球的进袋方向前进一个半径。注意，这个方向不是母球当前的瞄准方向。"
        case .methodContactThree: return "想象把这两个对应位置碰到一起。点击回放，观察 Pc 怎样靠近 Pt，以及母球球心最终落在哪里。"
        case .methodContactNote: return "Pc 到 Pt 的位移，与母球心 C 到假想球心 G 的位移相同，所以两点碰合时，母球心恰好到达 G。图中的 Pc 是相对球心确定的几何位置，不是一块随球滚动的固定球面标记。"
        case .methodContactCaution: return "灰虚线让母球球心直接瞄着 Pt。对图中的切球，它比正确方向更厚；上面的角差显示两者差了多少。要碰合的是 Pc 与 Pt，不是球心与 Pt。"
        case .methodMeet: return "两点碰合于 Q"
        case .methodWrong: return "心对点（误导）"
        case .methodParallelTitle: return "平行线瞄准法"
        case .methodParallelOne: return "沿用上节找到的 Pc 和 Pt，把它们连起来，得到图中的金线。"
        case .methodParallelTwo: return "保持金线的方向不变，把它平移到母球球心，得到白色瞄准线。"
        case .methodParallelThree: return "沿白线看，母球应到达的位置就是假想球心。碰撞瞬间，两球心分处 Q 的两侧，且到 Q 的距离都为一个半径。"
        case .methodParallelNote: return "金线负责确定方向，白线负责把方向落到母球球心。改变页顶切角，检查这两条线是否仍然平行，有助于理解为什么这一方法与假想球法一致。"
        case .methodVariant: return "变体：Mosconi 平行线"
        case .methodVariantNote: return "这幅辅助图先画进球线，再过母球心画一条平行线。δ 表示两线之间的垂直距离，用来观察两球相对进袋方向错开了多少；它不是瞄准点偏移 d。仅凭 δ 不能确定瞄准线，还需要结合两球前后距离与假想球位置。白线仍连接母球心与假想球心；具体找方向可沿用上面的 Pc—Pt 平行线步骤。"
        case .methodSymmetry: return "Q（点对称）"
        case .methodPoints: return "接触点连线 Pc→Pt"
        case .methodAimParallel: return "瞄准线（平行）"
        case .methodGhostG: return "假想球 G"
        case .methodCenterParallel: return "过心平行线"
        case .methodPaths: return "管道法"
        case .methodPointsTitle: return "接触点法"
        case .methodLines: return "平行线法"
        case .methodPathsBody: return "把瞄准线、进球线扩成圆管，用相切代替点瞄准"
        case .methodPointsBody: return "把瞄准变成「两个点碰到一起」"
        case .methodLinesBody: return "用两球接触点连线定出瞄准方向"
        case .methodTheta: return "切角：瞄准线与进球线的夹角"
        case .methodPhi: return "试瞄角（管道法）：拖到 φ≈θ 时两管相切"
        case .methodQ: return "接触点：碰撞瞬间两球切点（碰合点）"
        case .methodPt: return "目标球侧接触点（背袋点）"
        case .methodPc: return "母球侧接触点（对应点）"
        case .methodG: return "假想球球心（虚线圈中心）"
        case .methodC: return "母球球心"
        case .methodTube: return "管"
        case .methodR: return "管道（隧道）：瞄准线/进球线扩成半径 R 的圆管"
        case .methodCurrentCut: return "当前 θ = {value}°"
        case .methodThickOverlap: return "太厚 · 管道相交"
        case .methodTooFull: return "太厚"
        case .methodTangent: return "✓ 相切 · 切点 = 接触点 Q"
        case .methodThin: return "太薄 · 管道相离"
        case .methodSeparation: return "轴距 {value} mm · 相切时 = 2R（{diameter} mm）"
        case .methodWrongAngle: return "误差角约 {value}° · 别「心对点」"
        case .methodNamedOverlap: return "{name} · 切角 {angle}"
        case .methodOtherOverlap: return "重合 {value}% · 切角 {angle}"
        case .theoryT08Lead: return "不只看能不能进，也看打完会怎样"
        case .theoryT08Detail: return "进球有多大把握，进了能走到哪里，没进会留下什么局面？把这三件事放在一起，再比较进攻、防守和其他路线。"
        case .theoryT08Caption: return "三问用来帮助选择，不是任一项拿不准就自动判防守。防守本身也有成功率和失败代价。"
        case .theoryT08Why: return "为什么这三问管用"
        case .theoryT08Pocket: return "看到一颗能进的球，很容易把注意力全放在袋口上。但这一杆的价值，还包括进球后的衔接，以及失误后留给对手的机会。同样难度的球，打丢后的局面不同，选择也可能不同。"
        case .theoryT08ZoneNote: return "图中是相对比较：把握较高、失败代价较小，通常更有利于进攻；其他区域提醒你多比较方案。虚线不是概率及格线，图里也没有包含清台收益和防守质量，不能单凭所在区域决定打法。"
        case .theoryT08Checklist: return "熟悉以后，这三问可以成为上台时的短检查。遇到球团、收尾或复杂防守，再多花一点时间，把可能的结果想完整。"
        case .theoryT08Goal: return "判断的目标不是永远避开风险，而是在现有选择里，找到更有机会赢下这局、又能按自己的能力执行的一杆。"
        case .theoryT08Questions: return "开打前的三问"
        case .theoryT08PotQ: return "进得了吗？"
        case .theoryT08PotA: return "用自己练过的同类球作参照，考虑距离、角度、杆法和当前状态，不只凭这一眼的信心。"
        case .theoryT08ShapeQ: return "走得到位吗？"
        case .theoryT08ShapeA: return "进球后能否进入可用区域？走过或走不到时，是否还有下一杆？最后一颗则重点看母球落袋等风险。"
        case .theoryT08CostQ: return "打不进的代价多大？"
        case .theoryT08CostA: return "看母球和目标球可能留下的位置，对手是否有直接进攻、清台或轻松反防的机会。"
        case .theoryT08Hooked: return "别漏掉被挡住的风险"
        case .theoryT08HookedNote: return "进球后看不到下一颗，会明显影响衔接，应尽量避开。但这仍是比较方案的一部分；能否接受，要看替代路线和整局后果，不能独立当成无例外的禁令。"
        case .theoryT08Compare: return "最后再问一句：有没有收益接近、但更容易完成的选择？同时也检查防守是否真的能做成，别把想象中的好防守与真实的进攻风险作比较。"
        case .theoryT08Evidence: return "把握从哪里来"
        case .theoryT08Watch: return "看什么"
        case .theoryT08Measure: return "怎么校准"
        case .theoryT08Use: return "怎样使用"
        case .theoryT08Pot: return "进球"
        case .theoryT08Similar: return "同类球表现"
        case .theoryT08Record: return "重复练习并记录"
        case .theoryT08All: return "别只记成功的一杆"
        case .theoryT08Position: return "走位"
        case .theoryT08Leave: return "进球后的落位"
        case .theoryT08Area: return "记录可用区域"
        case .theoryT08Both: return "把两项一起评估"
        case .theoryT08Cost: return "失败代价"
        case .theoryT08Opponent: return "对手接手局面"
        case .theoryT08Replay: return "回看实际球位"
        case .theoryT08Ability: return "考虑对手能力"
        case .theoryT08Other: return "替代方案"
        case .theoryT08Alternatives: return "其他进攻与防守"
        case .theoryT08Outcomes: return "同样检查后果"
        case .theoryT08Value: return "比较整杆价值"
        case .theoryT08Threshold: return "没有适用于所有水平、球形和规则的统一进攻百分比。记录是帮助认识自己，不是把少量练习结果当成精确预测。"
        case .theoryT08End: return "收尾时多看后果"
        case .theoryT08EndNote: return "剩球少时，一次失误可能留下直接收尾机会。检查母球落袋、失位和对手接手路线，比机械抬高一个概率门槛更有用。"
        case .theoryT08CostTitle: return "打不进的代价有多大"
        case .theoryT08CostBody: return "失败代价要落到具体球位上：打丢后目标球会不会停在袋口，母球会留在开阔处还是被挡住，对手最容易从哪颗开始？"
        case .theoryT08Eight: return "最后一颗 8 号球"
        case .theoryT08EightNote: return "打丢黑 8 后，对手可能获得很好的机会，也可能仍被球团限制。要看剩余球的分布和母球位置，不能把某个球数比例当成输局概率。"
        case .theoryT08Resources: return "本方球逐渐减少，能用于遮挡和衔接的资源也会变化。防守应提前比较，而不是等进攻线路已经断了才临时寻找。"
        case .theoryT08Factors: return "哪些因素会改变选择"
        case .theoryT08FactorsBody: return "打法要随局面变化。进攻成功后能否清台，防守能否限制对手，以及失误后是否还有机会，都可能改变选择。"
        case .theoryT08Games: return "八球与九球的合法目标和击球顺序不同，打丢后留给对手的选择也不同。两种球都要判断具体结果，不能假定九球打丢就会自然变成防守。"
        case .theoryT08Numbers: return "球数只是线索。对手球多可能选择更多，也可能问题球更多；自己球少可能接近收尾，也可能缺少防守资源。不能只按球数倍数降低进攻门槛。"
        case .theoryT08WrongFinal: return "决胜局只问「能不能进」，跳过失败代价"
        case .theoryT08RightFinal: return "紧张时可以先停一下，把走位和失手后的局面也想完，再决定这一杆。"
        case .theoryT08WrongPerfect: return "为了完美走位去冒险"
        case .theoryT08RightPerfect: return "比较宽一些的可用落位区，别只盯一个完美点。但一般位置是否还能继续，也要事先看清。"
        case .theoryT08WrongSafe: return "永远只问第三问，能防就防"
        case .theoryT08RightSafe: return "防守也可能失误或让对手反制。训练时可以专门练不熟悉的进攻，扩大能力；比赛时再按真实把握比较方案。"
        case .theoryT08Q1: return "① 进得了吗？"
        case .theoryT08Q2: return "② 走得到位吗？"
        case .theoryT08Q3: return "③ 代价扛得住吗？"
        case .theoryT08Next: return "继续"
        case .theoryT08Review: return "再看"
        case .theoryT08Attack: return "选进攻"
        case .theoryT08CompareNode: return "比较\n其他方案"
        case .theoryT08Blocked: return "含被挡风险"
        case .theoryT08FlowAX: return "依次考虑进球、走位和失败代价；有疑问时比较其他进攻或防守，也要考虑被挡风险。完成比较后选择打法。"
        case .theoryT08Good: return "较有利"
        case .theoryT08More: return "再比方案"
        case .theoryT08High: return "把握\n高"
        case .theoryT08Low: return "低"
        case .theoryT08Axis: return "打不进的代价 →"
        case .theoryT08ZoneAX: return "风险与把握的相对比较：把握高、失败代价小通常较有利；其余区域需进一步比较方案。虚线不是概率及格线。"
        case .theoryT10Lead: return "从距离、库位和障碍，看防守留下了什么"
        case .theoryT10Detail: return "拉开距离可以增加进攻难度，贴库可能限制杆法，障碍球可以挡住直接路线。用这三个角度检查防守，再看自己能否做成、对手会怎样应对。"
        case .theoryT10Caption: return "三个维度可以配合使用，但数量不等于质量。一个可靠的限制，有时比勉强凑齐三个更有效。"
        case .theoryT10Why: return "防守是主动塑造对手困境"
        case .theoryT10Purpose: return "防守的目标，是限制对手下一杆，同时为自己保留机会。把母球藏住是一种方法，留下难以进攻的距离或不舒服的出杆位置，也可能有价值。要看对手实际剩下什么选择，而不只看球藏得深不深。"
        case .theoryT10FactorsAX: return "防守的三个观察角度：距离、库位和障碍。可以组合，但要检查实际限制与执行把握，不能按数量直接评定质量。"
        case .theoryT10Links: return "图中的连线表示可以组合使用，不表示三项彼此独立，也不保证叠加后一定更好。"
        case .theoryT10How: return "三个维度分别做什么"
        case .theoryT10Separate: return "拉开距离"
        case .theoryT10DistanceBody: return "增加母球与合法目标球之间的距离，往往能提高瞄准和控制难度。但还要看目标球离袋多远、角度是否简单，不能只用两球距离判定安全。"
        case .theoryT10Rail: return "占住库位"
        case .theoryT10RailBody: return "母球贴库可能限制低打点和舒适出杆，目标球靠库也会改变进攻与解球路线。但贴库不自动等于难打，还要检查薄球、翻袋和一库解球等选择。"
        case .theoryT10Block: return "用障碍球挡住"
        case .theoryT10BlockBody: return "用另一颗球或球团挡住直接路径，让对手需要绕路。检查是否真的挡住了合法目标，以及仍可用哪些库线；即使完全遮挡，也未必难解。"
        case .theoryT10Shadow: return "沿阴影走，别横切"
        case .theoryT10ShadowBody: return "可把目标球想成光源、障碍球想成遮光物，帮助寻找遮挡区。这只是直观比喻，实际要算上球的大小和可击边缘。若母球沿遮挡区较长的方向进入，通常比横穿狭窄区域更容易控制停点。"
        case .theoryT10Simplify: return "从想要的结果，退到能稳定做到的结果"
        case .theoryT10StepsAX: return "检查三种限制的组合，复杂方案难以执行时简化到两种或一种。阶梯表示简化思路，不是防守质量等级。"
        case .theoryT10Resources: return "评估资源"
        case .theoryT10ResourcesBody: return "看看可用的障碍球、库边和空间，也看对手有哪些合法目标。"
        case .theoryT10Combine: return "检查组合"
        case .theoryT10CombineBody: return "能否同时利用距离、库位和障碍？先看路线是否可靠，不为凑齐三项增加无谓难度。"
        case .theoryT10Pair: return "简化到两项"
        case .theoryT10PairBody: return "例如远距离加遮挡。检查其中一项失手后，另一项是否仍有效。"
        case .theoryT10Single: return "保住一项"
        case .theoryT10SingleBody: return "复杂方案不稳时，选一个能做成的限制，再与进攻方案比较。"
        case .theoryT10Priority: return "确定主要控制对象"
        case .theoryT10PriorityBody: return "可以重点控制母球或目标球，让另一颗去较宽的区域；必要时仍需同时控制两球。检查落袋、组合球和容易的解球路线。"
        case .theoryT10Gain: return "可以得到什么"
        case .theoryT10Check: return "还要检查什么"
        case .theoryT10One: return "1 项"
        case .theoryT10OneGain: return "集中做好一个限制"
        case .theoryT10OneCheck: return "是否仍留简单进攻"
        case .theoryT10Two: return "2 项"
        case .theoryT10TwoGain: return "两种限制相互补充"
        case .theoryT10TwoCheck: return "路线是否难以兼顾"
        case .theoryT10Three: return "3 项"
        case .theoryT10ThreeGain: return "限制更多种选择"
        case .theoryT10ThreeCheck: return "能否稳定执行"
        case .theoryT10Before: return "出手前再过一遍"
        case .theoryT10FarQ: return "距离有用吗？"
        case .theoryT10FarA: return "拉开后，对手是否仍有简单的进球角度或袋口球？"
        case .theoryT10RailQ: return "库位限制了什么？"
        case .theoryT10RailA: return "是否真的影响出杆、杆法或进攻路线？"
        case .theoryT10BlockQ: return "障碍挡住了吗？"
        case .theoryT10BlockA: return "检查目标球两侧，以及对手其他合法目标。"
        case .theoryT10AimQ: return "控制重点清楚吗？"
        case .theoryT10AimA: return "哪颗球必须到位，哪颗可以落在较宽的区域？"
        case .theoryT10MissQ: return "有没有遗漏的机会？"
        case .theoryT10MissA: return "再看组合球、翻袋、容易的解球，以及自己击球的合法性。"
        case .theoryT10AreaQ: return "落位区够宽吗？"
        case .theoryT10AreaA: return "尽量沿可用区域较长的方向进入，留出力度余地。"
        case .theoryT10Execute: return "选好后，像认真进攻一样完成准备和出杆。防守也需要准确的厚度、速度和旋转，不能因为不瞄袋口就随手一推。"
        case .theoryT10When: return "什么时候进这条线"
        case .theoryT10WhenBody: return "进攻把握不足、后续路线困难，或防守能明显改善局面时，都值得把安全球放进比较。有自由球也不等于必须清台，可以先改善问题球，但不能把对手下一次犯规当成必然。"
        case .theoryT10Early: return "尽早比较进攻与防守，能保留更多选择。决定防守后，也要有明确的预期落点和下一步目的。"
        case .theoryT10Rules: return "八球与九球的合法目标不同，障碍是否有效必须按当前规则判断。藏住一颗目标，不代表八球里其他合法球也被挡住。"
        case .theoryT10Opponent: return "面对解球能力强的对手，要重新评估防守的实际收益，而不是一律转成冒险进攻。桌面空旷时，可以更多利用距离、角度和库位。"
        case .theoryT10WrongHide: return "以为安全球就是「藏球」"
        case .theoryT10RightHide: return "还要看距离与库位，并检查对手实际有哪些进攻和解球路线。"
        case .theoryT10WrongBoth: return "同时精确控母球和目标球"
        case .theoryT10RightBoth: return "先确定哪颗必须精确到位，让另一颗有更宽的容许区域。两球都要精确控制时，重新评估执行把握。"
        case .theoryT10WrongRail: return "目标球靠库，就认为一定难解"
        case .theoryT10RightRail: return "靠库有时会增加可碰到目标球的解球路线。看具体库线和可击范围，不能用固定离库距离一概判断。"
        case .theoryT10WrongFirst: return "停在第一眼看到的方案就出手"
        case .theoryT10RightFirst: return "再看一个替代方案，并从对手的位置检查解球与反防路线，再作选择。"
        case .theoryT10Distance: return "距离"
        case .theoryT10DistanceTag: return "检查长距离难度"
        case .theoryT10Rails: return "库位"
        case .theoryT10RailsTag: return "检查出杆与路线"
        case .theoryT10Blockers: return "障碍"
        case .theoryT10BlockTag: return "挡住直接路径"
        case .theoryT10FigureTitle: return "三个角度，检查实际限制"
        case .theoryT10FigureNote: return "可以组合 · 数量不等于质量"
        case .theoryT10All: return "3 维"
        case .theoryT10AllTag: return "距离 + 库位 + 障碍"
        case .theoryT10TwoRung: return "2 维"
        case .theoryT10PairTag: return "常见：远 + 挡"
        case .theoryT10OneRung: return "1 维"
        case .theoryT10OneTag: return "保住可靠限制"
        case .theoryT10LadderTitle: return "难以执行时，简化方案"
        case .theoryT05Heading: return "清台要从最后一颗球往回倒推"
        case .theoryT05Lead: return "先想最后一颗球从哪里打最合适，再找哪颗球能把母球送到那里。这样回头看当前一杆，就更容易知道该留什么角度、哪些球还不能先打。"
        case .theoryT05Caption: return "球少时可以连起整段顺序；球多时先选收尾方案，再从当前局面找路接上。"
        case .theoryT05Why: return "为什么要从尾往前想"
        case .theoryT05WhyDetail: return "只看眼前最容易进的球，可能连续打进几颗，却把最后的走位路线打没了。倒推先回答「最后需要站在哪里」，让前面每一杆有一个明确的去处。它帮助筛选路线，不保证只剩唯一答案。"
        case .theoryT05ChainAX: return "反向规划链条：从最后一颗球倒推到关键球、关键球二，再到当前一杆；每杆打完对照落点再重规划。"
        case .theoryT05DirectionNote: return "箭头表示思考顺序：从最后一颗的合适落位区，往前找能衔接它的球。实际击球顺序与箭头相反。"
        case .theoryT05SaveOptions: return "先留住那些能连接困难位置的球，别因为它们好进就提前清掉。选择多的时候处理难题，通常比只剩一条路线时再补救更从容。"
        case .theoryT05ThreeShots: return "练习可以从三杆衔接开始：这一杆把母球送到哪里，下一杆需要什么角度，再下一杆能否接上。三杆是练习方法，不是必须遵守的深度；球形复杂时先抓关键衔接，简单时可以看得更远。"
        case .theoryT05Steps: return "把倒推分成五步"
        case .theoryT05LastStep: return "找到最后一颗"
        case .theoryT05LastDetail: return "先确定收尾目标。八球通常围绕黑 8 安排收尾；九球还要遵守击球顺序，不能任意挑选关键球。"
        case .theoryT05ZoneStep: return "标出它的理想母球落位区"
        case .theoryT05ZoneDetail: return "选进球可靠、母球不容易落袋的位置。最后一颗不再需要为下一球留角，正撞也可能很好；前面的衔接球才要按后续路线留角度。"
        case .theoryT05KeyStep: return "找能自然走到那个区的球"
        case .theoryT05KeyDetail: return "这颗可以作为收尾的关键球。优先考虑走位短、落位区宽，而且容易接近的选择。"
        case .theoryT05BeforeStep: return "再倒推一层，找关键球二"
        case .theoryT05BeforeDetail: return "也就是能为关键球留出合适角度的前一颗。关键球再好，也要有办法走到它需要的位置。"
        case .theoryT05NowStep: return "让当前一杆对齐关键球二"
        case .theoryT05NowDetail: return "检查当前路线能否接上这段顺序。接不上时，比较其他合法击球、落位区或收尾方案，不必勉强原计划。"
        case .theoryT05Review: return "打完立刻复盘"
        case .theoryT05ReviewDetail: return "每杆后都看实际角度和通道。只偏一点也可能失去走位角度，偏得较远也可能仍有好路线；是否重排，看衔接有没有改变，不看固定距离。"
        case .theoryT05Commit: return "有了路线，再比较进攻与防守的收益和代价。准备击球前，把进球线、母球路线、力度和旋转一起确认好，避免趴下后临时换主意。"
        case .theoryT05Scope: return "什么时候这样用"
        case .theoryT05Few: return "球少、通道清楚时，适合把剩余顺序完整连起来。别只记球号，还要记住每颗球需要的母球位置和出球方向。"
        case .theoryT05Start: return "还不习惯看多杆时，先练最后几颗的衔接。其他球也要有用途：接近关键球、处理障碍，或为下一杆保留选择。"
        case .theoryT05Middle: return "中盘可以两头一起看：从收尾往回倒推，从当前往前寻找稳妥路线，在容易衔接的位置接起来。"
        case .theoryT05Priority: return "什么时候先看眼前的问题"
        case .theoryT05Opening: return "开局后球多、相互遮挡时，不必假装已经算清每一杆。先找问题球和可用通道，保留一个暂定收尾方案，随着局面变化再细化。"
        case .theoryT05Safety: return "球团没法安全处理，或关键衔接暂时不可达时，倒推仍能帮你看清缺什么。此时可以先改善局面或防守，不必把清台当成唯一目标。"
        case .theoryT05LastTwo: return "只剩两颗时，仍要比较不同袋口、落位区和母球路线。球少不代表打法只有一种。"
        case .theoryT05EasyWrong: return "每杆只挑眼前最好进的球"
        case .theoryT05EasyRight: return "先看它在后续路线里有没有用途。正向寻找机会与反向检查收尾，可以一起使用。"
        case .theoryT05OrderWrong: return "记住了顺序，却没想过落位"
        case .theoryT05OrderRight: return "球号顺序还不够。用三杆衔接练习，把每一杆需要的角度和落位区连起来。"
        case .theoryT05ForceWrong: return "失位了还硬撑原计划"
        case .theoryT05ForceRight: return "下一杆的角度或通道一变，就重新比较方案，不必等偏出某个距离。"
        case .theoryT05FinalBall: return "最后一颗"
        case .theoryT05PickZone: return "选择落位区"
        case .theoryT05KeyBall: return "关键球"
        case .theoryT05SendCue: return "送母球过去"
        case .theoryT05Previous: return "关键球二"
        case .theoryT05StepBack: return "再倒推一层"
        case .theoryT05Current: return "当前一杆"
        case .theoryT05Connect: return "对齐计划"
        case .theoryT05Direction: return "倒推方向"
        case .theoryT05Recheck: return "每杆核对落位 · 衔接改变时重新规划"
        case .theoryT06Heading: return "给最后一颗，留一颗好衔接的球"
        case .theoryT06Lead: return "这里说的关键球，是用来为最后一颗安排母球位置的球；再往前，负责衔接关键球的那颗，称为关键球二。选好这两段，收尾就不必临时寻找困难路线。"
        case .theoryT06Caption: return "关键球是一颗球在计划中的用途。局面变了，它也可以重新选择。"
        case .theoryT06Why: return "好进，还要好走"
        case .theoryT06WhyDetail: return "一颗球看起来容易进，不代表适合留到最后衔接。好的关键球，既容易接近，又能用熟悉的路线把母球送到收尾位置。反过来，一颗提前打掉的简单球，也可能正是后面最需要的桥梁。"
        case .theoryT06LayerAX: return "关键球双层结构：先选最后一颗的落位区，关键球把母球送过去，关键球二为关键球留出合适角度。"
        case .theoryT06DirectionNote: return "从上往下看需要什么位置，从下往上检查能否衔接。两层都要看进球线和母球路线。"
        case .theoryT06Review: return "收尾打丢时，不妨往前多看一杆：是最后的瞄准出了问题，还是之前已经留下了难球？分别检查关键球与关键球二，再把它们连起来验证，比只责怪最后一杆更有帮助。"
        case .theoryT06Questions: return "选关键球的四问"
        case .theoryT06Compare: return "用下面四问比较候选球。没有各方面都理想的选择时，优先保留自己能稳定完成、失位后仍有余地的方案。"
        case .theoryT06Reach: return "可达吗？"
        case .theoryT06ReachDetail: return "前面的球能否把母球送到它需要的位置？不要只看打完它很好走，却忽略根本走不到它的进位区。"
        case .theoryT06Angle: return "角度自然吗？"
        case .theoryT06AngleDetail: return "打完它，能否用熟悉的杆法走到收尾区域？最后一颗以进球可靠、避免母球落袋为先，不必刻意留一个固定切角。"
        case .theoryT06Margin: return "有保险吗？"
        case .theoryT06MarginDetail: return "母球稍微走过或走不到，是否仍有合适袋口和可控路线？落位区越宽，通常越容易重复。"
        case .theoryT06Risk: return "不破局吗？"
        case .theoryT06RiskDetail: return "母球会不会撞动已经安排好的球、被挡住或落袋？需要碰球时，能否预计后果并留下备用球？"
        case .theoryT06Before: return "关键球二怎么选"
        case .theoryT06Repeat: return "把上面四问里的「最后一颗」换成「关键球」，重做一遍。"
        case .theoryT06Stop: return "停球或短距离走位，常能让收尾更简单，但不必强求连续停球。有角度时，母球仍会沿相应路线离开；应选择容易控制的衔接，而不是为了套杆法勉强找位。"
        case .theoryT06Hanger: return "袋口球能不能当关键球"
        case .theoryT06HangerDetail: return "袋口球容易进，常适合作为过渡球或保险球，也可能成为关键球。关键在于从哪里接近、需要把母球送到哪里，不能只凭球离袋口近就肯定或否定它。"
        case .theoryT06Keep: return "适合留下"
        case .theoryT06Caution: return "需要谨慎"
        case .theoryT06Approach: return "接近位置"
        case .theoryT06ApproachGood: return "容易走到合适一侧"
        case .theoryT06ApproachRisk: return "进位区被挡或很窄"
        case .theoryT06Route: return "碰后路线"
        case .theoryT06RouteGood: return "方向熟悉，力度好控"
        case .theoryT06RouteRisk: return "易落袋或需复杂碰库"
        case .theoryT06Next: return "后续衔接"
        case .theoryT06NextGood: return "能连到下一颗"
        case .theoryT06NextRisk: return "只有进球，没有走位"
        case .theoryT06Half: return "自然滚动、约半球厚度时，可以借助 30° 法则估计碰后方向。沿库或沿对角线接近是可练习的情形，不是仅有的两种合法选择，也不保证固定落位精度。"
        case .theoryT06When: return "是否早打，要看它的用途。它可能连接收尾，也可能为碰开球团提供保险；清台机会不足时，还可能保留挡袋或防守价值。先想清用途，再决定顺序。"
        case .theoryT06ScopeOrder: return "球少时，这种衔接关系最容易看清；球多时也可以先选一个候选收尾。八球可以在本方球中比较选择，九球则要在规定击球顺序下安排相应位置。"
        case .theoryT06Reassess: return "关键球选择会变——前面几杆若失位，原计划可能要换。每杆复盘后重新评估它是否仍合适。"
        case .theoryT06NoKey: return "没有能顺利衔接的球时，先考虑怎样改善局面，并与防守比较。只剩决胜球和一颗本方球时，关键球的球号已确定，但袋口、进位区和母球路线仍可以选择。"
        case .theoryT06Special: return "三处值得多看一眼"
        case .theoryT06SpecialDetail: return "袋口球要查碰后路线；需要破球团的球要查碰撞后的不确定性；中央孤立球要查接近角和后续方向。它们都不是一律不能用，而是不能省略这一步检查。"
        case .theoryT06EasyWrong: return "球容易进，就认定是好关键球"
        case .theoryT06EasyRight: return "还要看是否容易接近、能否走到下一颗。袋口球也一样。"
        case .theoryT06PairWrong: return "关键球与关键球二一次拍板"
        case .theoryT06PairRight: return "分别检查两段的进球与走位，再连起来验证，避免只看好了其中一段。"
        case .theoryT06StickWrong: return "中段失位后不重选关键球"
        case .theoryT06StickRight: return "失位后原计划可能已经废了。每杆复盘，不合适就换。"
        case .theoryT06LastDetail: return "选择可靠的收尾位置"
        case .theoryT06KeyDetail: return "把母球送到收尾位置"
        case .theoryT06PreviousDetail: return "为关键球留出合适角度"
        case .theoryT06Layers: return "逐层衔接"
        case .theoryT07Heading: return "尽早看见球团，选好时机再处理"
        case .theoryT07Lead: return "先判断哪些球真的妨碍清台，再找能顺路碰开的机会。准备进攻时，尽量趁备用球还多处理难题；没有可靠后续时，也可以保留球团用于防守。"
        case .theoryT07Caption: return "球团不只指靠在一起的球，也包括相互挡住进球或走位的组合。靠得近，不一定需要碰开。"
        case .theoryT07Why: return "为什么通常要提前考虑"
        case .theoryT07WhyDetail: return "碰开球团后，球的位置会变化，原来的路线也可能跟着改变。桌上还有可用球时处理，比较容易找到下一杆；把所有散球打完才碰，选择就少了。因此要尽早安排，未必是上来第一杆就碰。"
        case .theoryT07PhaseAX: return "球团处理三段：识别问题球，寻找碰球机会和保险球，再安排合适的处理顺序。"
        case .theoryT07Insurance: return "保险球是碰开后仍有希望接着打的备用球。要看母球可能停在哪里，以及通道会不会被挡，不能只挑一颗离袋近的球就算有保险。"
        case .theoryT07Outcomes: return "处理前想两种结果：顺利散开后打谁；只松开一点，或母球被挡住时怎么办。能预留后续选择，才是真正降低了这次碰球的风险。"
        case .theoryT07Steps: return "处理球团的三段式"
        case .theoryT07Identify: return "识别"
        case .theoryT07IdentifyDetail: return "先找不能直接进袋、挡住必要通道或影响关键衔接的球。根据清台计划判断先处理哪组，不按外观紧不紧来决定。"
        case .theoryT07Pair: return "绑定"
        case .theoryT07PairDetail: return "寻找进球后母球能顺路碰到球团的球，同时保留保险球。看清接触球团的哪一侧，以及母球会继续走还是容易被夹住。"
        case .theoryT07Timing: return "顺序"
        case .theoryT07TimingDetail: return "尽量在收尾前处理，以便重新安排路线。力度以足够打开所需通道为准；太轻打不开，太重可能撞乱好球，要结合接触位置和后续落点选择。"
        case .theoryT07Priority: return "优先级一句话"
        case .theoryT07PriorityDetail: return "先解决真正挡住计划的问题；能直接打、能绕开或对防守有用的球团，不必为了散开而散开。"
        case .theoryT07Checks: return "四件容易忽略的事"
        case .theoryT07Leave: return "留下后续选择"
        case .theoryT07LeaveDetail: return "用掉最后一颗散球前，确认碰开后仍有可打的球，或有能接受的防守结果。"
        case .theoryT07Late: return "别无意拖到收尾"
        case .theoryT07LateDetail: return "剩球越少，补救选择通常越少。确实要晚处理，应当有明确的接近路线和后续安排。"
        case .theoryT07Both: return "把进球和碰球一起评估"
        case .theoryT07BothDetail: return "进球本身已经困难时，再承担破球团任务，整杆风险会增加；与防守或先改善位置比较。"
        case .theoryT07Spread: return "看球会散向哪里"
        case .theoryT07SpreadDetail: return "避免把球推向堵住的袋口、压住关键球，或让母球进入容易被挡的位置。"
        case .theoryT07Scope: return "什么时候可以松、什么时候别破"
        case .theoryT07Change: return "当前接近角不好，或碰开会撞乱已经安排好的球时，可以先换位置。提前清掉挡路的散球也有意义，但不要顺手把保险球一起打没了。"
        case .theoryT07NoBackup: return "没有保险球时，先比较能否创造更好的机会、边处理边防守，或暂时不动球团。直接碰开只是选项之一，不是唯一选择。"
        case .theoryT07Defend: return "本方暂时没有清台路径时，球团可能限制对手，也可能用来遮挡母球。主动打开之前，要同时看它会给对手带来什么机会。"
        case .theoryT07Intent: return "「尽早处理」是一种安排顺序的提醒，不是必须马上破球的命令。先把需要解决的问题看清，再选能完成任务、后果可控的时机。"
        case .theoryT07IgnoreWrong: return "上台扫桌时忽略球团"
        case .theoryT07IgnoreRight: return "先找出妨碍进球与衔接的球，再规划顺序，避免打到一半才发现路线不通。"
        case .theoryT07LastWrong: return "用最后一颗散球去砸球团"
        case .theoryT07LastRight: return "先看碰开后还能打谁。尽量保留保险球；没有可靠后续时，比较能否换时机处理，或边处理边防守。"
        case .theoryT07HardWrong: return "用最重的力度砸开"
        case .theoryT07HardRight: return "先选接触位置，再选足够打开通道的力度。不能盲目加大，也不能把所有碰球一律降成中等力度。"
        case .theoryT07PhaseOne: return "① 识别"
        case .theoryT07PhaseOneDetail: return "标球团，排优先级"
        case .theoryT07PhaseTwo: return "② 绑定"
        case .theoryT07PhaseTwoDetail: return "路过球 + 保险球"
        case .theoryT07PhaseThree: return "③ 顺序"
        case .theoryT07PhaseThreeDetail: return "安排时机，保留后续"
        case .theoryT07Warning: return "没有保险球 → 先比较风险与替代方案"
        case .flowSurvey: return "全桌扫描"
        case .flowAssess: return "风险评估"
        case .flowPlay: return "执行"
        case .flowReview: return "复盘"
        case .flowSeconds: return "{count} 秒"
        case .flowSafe: return "选防守"
        case .flowCommit: return "再执行"
        case .refNineScale: return "9 档"
        case .flowLead: return "先看清局面，再把想好的这一杆打出来"
        case .flowIntro: return "扫桌、规划、评估、执行、复盘，五步把一杆球前后的思考连起来。简单局面可以很快完成，遇到问题球时，再把需要的部分想细。"
        case .flowScope: return "流程帮助你少漏掉重要信息，不要求每杆都花相同时间，也不要求把后面所有球算死。"
        case .flowBefore: return "为什么先想好，再趴下"
        case .flowBeforeBody: return "看到一颗好进的球就马上出杆，容易漏掉后面的难题；趴下后还在换路线，又容易影响执行。五步流程让观察和选择尽量在站立时完成，准备击球后把注意力放回这一杆。"
        case .flowDiagramAX: return "五步主链：全桌扫描、反向规划、风险评估、执行、复盘；评估后可以选择进攻或防守，两者都需要认真执行。"
        case .flowBranch: return "风险评估后选择打法。图中的防守支路同样回到执行，提醒你防守也需要明确路线和落点。"
        case .flowLoop: return "五步可以互相回看：评估发现风险太大，就重新规划；打完发现角度变了，就更新路线。熟练的目标是少遗漏，而不是机械念完五个名称。"
        case .flowSurveyTitle: return "第 1 步 · 全桌扫描"
        case .flowSurveyBody: return "先看整张桌，再挑当前这一杆。重点是合法目标、可用袋口、问题球和通道，避免眼睛只跟着最好进的球走。"
        case .flowView: return "换角度确认"
        case .flowViewDetail: return "看不清的袋口或通道，走到合适位置检查，不必为了凑固定步数绕桌。"
        case .flowCount: return "数球数"
        case .flowCountDetail: return "己方还剩几颗、对手还剩几颗。"
        case .flowMarkClusters: return "标出所有球团"
        case .flowMarkDetail: return "位置、大小、有没有埋住将来要用的关键球。"
        case .flowDifficult: return "标出死球与难球"
        case .flowDifficultDetail: return "贴库的、进死角的、必须踢库才能碰到的。"
        case .flowHangers: return "标出袋口球"
        case .flowHangerDetail: return "在哪儿、对着哪个袋。"
        case .flowTakeaway: return "这一步交出什么"
        case .flowSurveyResult: return "记住哪些球可直接打、哪些需要处理，以及袋口球和球团能提供什么机会。"
        case .flowPlanTitle: return "第 2 步 · 反向规划"
        case .flowPlanBody: return "先选一个可行的收尾，再看当前能怎样接近它。球形暂时不允许清台时，就把目标缩到改善局面或保留机会。"
        case .flowHorizon: return "确定规划范围"
        case .flowHorizonDetail: return "球少时连起剩余顺序；球多或遮挡复杂时，先确定关键衔接与问题球处理机会。"
        case .flowOrder: return "从最后一颗往回排"
        case .flowOrderDetail: return "依次检查最后一颗、关键球和关键球二需要的位置，再寻找当前路线；把球团处理安排在合适时机。"
        case .flowTarget: return "定下当前一杆与落位区"
        case .flowTargetDetail: return "当前一杆打哪颗、打完母球应该停在哪一片区域。"
        case .flowPlanResult: return "当前候选球、希望到达的区域，以及下一段怎样衔接。"
        case .flowIncomplete: return "暂时排不出完整路线，可以把防守或处理问题球作为候选。开局后信息多，先抓主要障碍和后续选择，随着局面变清楚再补全计划。"
        case .flowInsurance: return "尤其在八球里，简单球也可能承担保险、衔接或挡袋的作用。先看用途再打，避免清掉了眼前的球，却失去后面需要的资源。"
        case .flowAssessTitle: return "第 3 步 · 风险评估"
        case .flowAssessBody: return "用三问比较候选方案：不只想成功时能得到什么，也想失误后会留下什么。防守同样需要这样检查。"
        case .flowCost: return "打不进的代价扛得住吗？"
        case .flowBlocked: return "会被挡住吗？"
        case .flowBlockedNote: return "把进球后看不到下一颗的风险算进去，再与替代路线比较，别等走到那里才发现问题。"
        case .flowPriority: return "重点看"
        case .flowCompare: return "再比较"
        case .flowAvoid: return "别只看"
        case .flowMiddle: return "中盘"
        case .flowNext: return "后续衔接"
        case .flowProblem: return "问题球的处理"
        case .flowEasy: return "眼前好进"
        case .flowFinish: return "收尾"
        case .flowProtect: return "进球与母球安全"
        case .flowMissLeave: return "失误后的局面"
        case .flowOdds: return "固定概率线"
        case .flowGap: return "剩球悬殊"
        case .flowAvailable: return "双方可用路线"
        case .flowSafetyOptions: return "防守资源"
        case .flowRatio: return "球数倍数"
        case .flowPressure: return "压力较大"
        case .flowKnown: return "熟悉的打法"
        case .flowControl: return "实际执行把握"
        case .flowConfidence: return "一时的信心"
        case .flowThreshold: return "没有通用的进攻及格线。把自己的同类球表现、当前局面和对手能力一起考虑。"
        case .flowAssessResult: return "选定这一杆的打法、预期结果和可以接受的偏差。仍不清楚时，回到规划调整方案。"
        case .flowPlayTitle: return "第 4 步 · 执行"
        case .flowPlayBody: return "把方案变成具体的进球线、母球路线、速度和打点。这几项互相影响，要在出杆前一起确认。"
        case .flowCheckLine: return "检查方向"
        case .flowCheckLineBody: return "用切线作几何参照，再根据到球时是斯登、自然滚动还是后旋，判断整段母球路线。"
        case .flowSetSpeed: return "选择速度"
        case .flowSetSpeedBody: return "参照练过的力度，结合运杆幅度和节奏，让母球进入可用区域。"
        case .flowChooseSpin: return "确认旋转"
        case .flowChooseSpinBody: return "选能完成路线的打点；需要加左右塞时，说清用途并考虑补偿，再核对进球线。"
        case .flowOrderNote: return "角度、速度、旋转是检查顺序，不是互不影响的三项。改变其中一项，其他两项也要重新核对。"
        case .flowGoals: return "直接走位、避开障碍、碰开球团和防守，各有不同的检查重点。但无论哪一种，都应在趴下前说清要让球往哪里走。"
        case .flowRoutine: return "出手前的固定动作"
        case .flowRoutineDetail: return "站立时确认路线和速度感，入位后完成熟悉的瞄准与运杆，平顺出杆并保持身体稳定。运杆次数按自己的稳定流程安排；趴下后若改变主意，起身重新准备。"
        case .flowPlayResult: return "观察目标球是否按计划入袋，以及母球的实际路线和停点，留给下一步核对。"
        case .flowReviewTitle: return "第 5 步 · 复盘"
        case .flowReviewBody: return "目的：拿实际落位跟计划落位比一比，决定下一杆按什么策略走。"
        case .flowAction: return "下一杆怎么办"
        case .flowUsable: return "仍在可用区域"
        case .flowContinue: return "确认通道后继续，不必追求停在同一个点"
        case .flowAngleChanged: return "角度变化，仍能衔接"
        case .flowAdjust: return "微调下一杆，并重新检查后续路线"
        case .flowRouteChanged: return "衔接或球形改变"
        case .flowRestart: return "重新扫桌，比较新的顺序与打法"
        case .flowChange: return "是否重排，不由偏差距离单独决定。差一点可能恰好失去角度，偏得远也可能仍有好路线。发生碰球、球团散开或必要通道变化时，重新看整张桌。"
        case .flowDiagnose: return "最后给自己一秒钟：这次偏差是技术问题（瞄准、速度、旋转），还是决策问题（球选错了、队列排错了）？下次遇到同类局面该怎么改。"
        case .flowReviewResult: return "决定继续、微调还是重排，并记住一个值得练习的问题。比赛中简短判断，练习后再详细复盘。"
        case .flowTime: return "整套走下来要多久"
        case .flowTimeAX: return "练习用时的三个分配示例，总计分别为 80 秒、43 秒和 28 秒。不是水平分级、统计结果或比赛达标线。"
        case .flowExampleA: return "示例一"
        case .flowExampleB: return "示例二"
        case .flowExampleC: return "示例三"
        case .flowTotal: return "总计"
        case .flowTimeNote: return "这些秒数只展示练习时怎样分配时间，不代表新手或高手的实测用时，也不是必须达到的标准。可先慢慢说清思路，再练习简短完成；比赛中按当场计时规则安排，复杂局面与简单球不必同样用时。"
        case .flowWhen: return "什么时候启动、什么时候结束"
        case .flowBallInHand: return "每次回到台前，先检查变化。拿到自由球时，也要先想放在哪里、为什么放在那里，别只摆成眼前最好进的位置。"
        case .flowReturn: return "继续击球时，根据上一杆结果更新计划；轮次结束后，观察对手留下的新局面。流程随信息更新，不必每次把已经确认的细节从头想一遍。"
        case .flowSkipped: return "跳步会付出什么代价"
        case .flowEffect: return "后果"
        case .flowSkipScan: return "漏看全桌"
        case .flowSkipScanNote: return "可能错过问题球、保险球和必要通道"
        case .flowSkipPlan: return "只想当前一杆"
        case .flowSkipPlanNote: return "可能提前用掉后续需要的衔接球"
        case .flowSkipRisk: return "不比较后果"
        case .flowSkipRiskNote: return "可能忽略失误代价或更好的替代方案"
        case .flowSkipShot: return "仓促出杆"
        case .flowSkipShotNote: return "计划清楚，动作却没准备好"
        case .flowSkipReview: return "不核对结果"
        case .flowSkipReviewNote: return "可能继续执行已经不适合的路线"
        case .flowSkippedNote: return "这些是容易遗漏的环节，不是对失败率的量化预测。"
        case .flowRush: return "上台先找最好打的那颗，直接趴下去打"
        case .flowRushFix: return "跳过了扫桌。球团和袋口球没标出来，到中后段才发现路早被堵死了。"
        case .flowLate: return "边打边想下一杆，不做倒推"
        case .flowLateFix: return "先想一个可行收尾和眼前的衔接，再根据实际结果调整，避免把必要的过渡球提前打掉。"
        case .flowAttack: return "默认这一杆就是要进攻"
        case .flowAttackFix: return "把进球、走位和失败代价一起看，也检查防守的实际把握，再选打法。"
        case .flowStick: return "失位了还照原计划打下去"
        case .flowStickFix: return "看角度和通道有没有改变；影响衔接时就调整，不必等偏出固定距离。"
        case .flowFigScan: return "① 全桌扫描"
        case .flowFigLook: return "看清楚"
        case .flowFigPlan: return "② 反向规划"
        case .flowFigThink: return "想清楚"
        case .flowFigRisk: return "③ 风险评估"
        case .flowFigChoose: return "选打法"
        case .flowFigPlay: return "④ 执行"
        case .flowFigStroke: return "怎么打"
        case .flowFigReview: return "⑤ 复盘"
        case .flowFigLearn: return "学到什么"
        case .flowFigFooter: return "先决定打法，再专心执行"
        case .flowFigTime: return "练习用时示例（非达标线）"
        case .flowFigPace: return "按球形复杂程度分配时间"
        case .refLead: return "上场前，回想这些判断要点"
        case .refIntro: return "把碰撞、控制和战术的重点放在一起，方便快速回看。遇到不熟悉的条件，点开对应页面看完整说明。"
        case .refScope: return "速记帮助你想起方法，不能省掉适用条件。数字是参照，具体球形还要具体判断。"
        case .refFlow: return "五步流程"
        case .refScan: return "数球数、标球团、找袋口球、标死球。"
        case .refPlan: return "先选收尾和关键衔接，球形复杂时先抓主要问题。"
        case .refAssess: return "比较进球、走位和失败后果，选定进攻或防守。"
        case .refPlay: return "一起确认方向、速度和旋转，再专心出杆。"
        case .refReview: return "看实际角度和通道是否仍能衔接，决定继续或调整。"
        case .refDiagramAX: return "五步流程各自会用到哪几条球理：扫桌用球团管理，倒推用反向规划与关键球原理，评估用风险报酬三问，执行用切线法则、速度分级与最少加塞，复盘回到反向规划。"
        case .refPair: return "两条配套速记"
        case .refZone: return "尽量沿可用落位区较长的方向进入，通常比横穿狭窄区域更容易控制；仍要保留下一杆需要的角度。"
        case .refHanger: return "袋口球可练习沿库、沿对角线等接近方式，用到球时的旋转和实际厚度判断碰后路线，不把它们当成仅有的两条固定走向。"
        case .refSpin: return "力度与加塞"
        case .refLevel: return "练习参照"
        case .refControl: return "控制重点"
        case .refOne: return "1 档"
        case .refOneGoal: return "极慢、短距控制"
        case .refOneTip: return "小幅度也要顺畅"
        case .refSoft: return "2–3 档"
        case .refSoftGoal: return "较轻的短距走位"
        case .refSoftTip: return "稳定幅度与节奏"
        case .refMedium: return "4–6 档"
        case .refMediumGoal: return "中等速度的常用参照"
        case .refMediumTip: return "观察到球状态与停点"
        case .refFirm: return "7–8 档"
        case .refFirmGoal: return "需要更大速度的路线"
        case .refFirmTip: return "别让动作随加速走样"
        case .refNine: return "9 档"
        case .refNineGoal: return "高速度的专门练习"
        case .refNineTip: return "不能当成所有开球标准"
        case .refSpeedRules: return "三条力度速记"
        case .refStop: return "停球要让母球正撞时没有前后旋。距离、速度和台呢共同影响后旋何时消退，没有固定的距离分界。"
        case .refRail: return "靠近库边落位时，可比较直接停下与碰库后停下；哪条更宽容，要看入库角度、旋转和可用区域。"
        case .refSide: return "加塞选择顺序：先看不加塞，再试少量，需要时增加。四级是选择顺序，不是统一打点刻度；距离越长，越要核对补偿。"
        case .refSafety: return "决策与安全球"
        case .refHow: return "怎么实现"
        case .refDistance: return "拉开距离"
        case .refDistanceNote: return "检查长距离是否真的增加对手进攻难度"
        case .refUseRail: return "占住库位"
        case .refUseRailNote: return "检查是否限制出杆，以及仍有哪些进攻或解球路线"
        case .refBlock: return "用障碍球挡住"
        case .refBlockNote: return "确认直接路线被挡，也检查其他合法目标与库线"
        case .refTradeoff: return "确定哪颗球必须精确到位，给另一颗留出较宽区域。再看组合球、翻袋和解球机会；不要只数满足了几个维度。"
        case .refSituations: return "遇到这些局面，先检查什么"
        case .refFocus: return "检查重点"
        case .refCluster: return "有球团"
        case .refClusterNote: return "是否妨碍计划，何时处理，碰开后打谁"
        case .refChoices: return "中盘选择较多"
        case .refChoicesNote: return "保留关键衔接，从当前路线接近收尾"
        case .refFinish: return "准备收尾"
        case .refFinishNote: return "进球是否可靠，母球是否安全，失误会留下什么"
        case .refObstacle: return "路径上有障碍"
        case .refObstacleNote: return "比较自己练过、规则允许的替代路线"
        case .refUncertain: return "三问有疑问"
        case .refUncertainNote: return "再比较其他进攻与防守，不自动判定打法"
        case .refDecided: return "决定防守"
        case .refDecidedNote: return "能否做成，对手还可以怎样应对"
        case .refInHand: return "拿到自由球"
        case .refInHandNote: return "比较处理问题球、衔接与防守的机会"
        case .refNear: return "碰后附近有障碍"
        case .refNearNote: return "检查整段曲线路径，不能只看最终方向"
        case .refCurve: return "母球碰后路线随速度、旋转和台况变化，不能用固定的一段距离判断是否避开障碍。"
        case .refNumbers: return "分清这几个参照"
        case .refMeaning: return "含义"
        case .refThirty: return "约 30°"
        case .refThirtyNote: return "自然滚动、约 1/4–3/4 厚度时，碰后稳定方向相对入射方向的偏折"
        case .refMaxNote: return "理想滚动模型的最大偏折，切角约 28.1°，不是实战固定角度"
        case .refStunNote: return "理想斯登时两球出射方向的夹角；正撞停球与极薄极限需另看"
        case .refWeights: return "5/7 与 2/7"
        case .refWeightsNote: return "滚动模型中的速度向量权重，不是两条单位方向线或停点的比例"
        case .refThree: return "三杆"
        case .refThreeNote: return "练习反向规划的起点，不是所有局面的最低深度"
        case .refNineScaleNote: return "力度练习参照；App 五档是另一套标尺，不能一一等同"
        case .refQuestions: return "三问"
        case .refQuestionsNote: return "进球、走位、失败代价，结合替代方案作判断"
        case .refFactors: return "三维"
        case .refFactorsNote: return "距离、库位、障碍，数量不直接代表防守质量"
        case .refSpinSteps: return "四级加塞"
        case .refSpinStepsNote: return "选择顺序，不是统一的杆头偏移刻度"
        case .refFive: return "五步"
        case .refFiveNote: return "观察到复盘的检查流程，用时随局面调整"
        case .refReminders: return "八句上台提醒"
        case .refSpinFirst: return "先认清到球时的旋转，再选碰后方向的参照。"
        case .refConnect: return "从收尾往回看，也从当前找路接上。"
        case .refKey: return "关键球不只要好进，还要好接近、好走位。"
        case .refBreakout: return "碰开球团前，先想下一杆打谁。"
        case .refCompare: return "成功的收益与失败的代价，要一起比较。"
        case .refAdjust: return "加塞要有目的，补偿要有练习参照。"
        case .refOpponent: return "藏住之后，再站到对手的位置看一遍。"
        case .refUpdate: return "打完核对角度和通道，计划可以随结果调整。"
        case .refForce: return "「这一杆要用点力」"
        case .refForceFix: return "用练过的运杆幅度与节奏形成速度，避免临时猛发力破坏动作。"
        case .refHabit: return "习惯性地加一点塞"
        case .refHabitFix: return "先说清它要改变什么，再判断收益是否值得承担额外补偿。"
        case .refLastOpen: return "用最后一颗散球去破球团"
        case .refLastOpenFix: return "先检查碰开后的衔接，尽量留下保险球。若没有可靠后续，再比较其他处理时机或防守方案。"
        case .refEasyKey: return "顺手把袋口球当关键球"
        case .refEasyKeyFix: return "检查接近位置、碰后路线和下一段衔接；容易进不代表一定适合，也不代表一定不适合。"
        case .refFigScan: return "① 扫桌"
        case .refFigPlan: return "② 倒推"
        case .refFigKey: return "反向规划 · 关键球原理"
        case .refFigRisk: return "③ 评估"
        case .refFigQuestions: return "风险报酬三问"
        case .refFigExecution: return "切线 · 速度 · 加塞"
        case .refFigReview: return "⑤ 复盘"
        case .refFigBack: return "回到反向规划"
        case .refFigTitle: return "每一步会用到哪几条球理"
        case .refFigFoot: return "点开任意一条看为什么"
        case .historyNoReadableRecords: return "暂无可显示的记录"
        case .historyNoSession: return "当天无训练记录"
        case .historyManual: return "补记训练"
        case .historyManualTag: return "补记"
        case .historyRecord: return "训练记录"
        case .historyManyDrills: return "{name} 等 {count} 项"
        case .historyMinutes: return "{count} 分钟"
        case .historyDetail: return "训练详情"
        case .historyBasicsShort: return "基础"
        case .historyBasics: return "基本功训练"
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
        case .historyScoresChanged: return "这条记录的成绩已更新。本次修改未保存，请记下修改内容，重新打开记录后再编辑。"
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
        case .trainingAccessTitle: return "暂时无法开始训练"
        case .trainingOwnerRestart: return "账号已切换，请重新开始训练"
        case .trainingOwnerSave: return "账号已切换，不能保存到其他账号"
        case .trainingNotLoaded: return "训练内容尚未加载完成，请稍后重试"
        case .trainingNotStarted: return "请先开始对应课程再保存"
        case .trainingScheduleChanged: return "今日安排已变更，本次训练未保存。成绩和笔记仍在当前页面，请先记下。"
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
        case .videoShotAndPosition: return "击球走位"
        case .videoNoRoute: return "本杆无可行解"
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
        case .frameHelp: return "球桌画面默认 60 帧，可选 30 帧。120 帧暂未开放。"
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
            // Only for authored translations. Direction controls can reverse shot numbers
            // and replacement characters indicate damaged text, even inside a valid label.
            if p.isBidiControl || scalar == "\u{fffd}" || scalar == "\u{fffc}" { return false }
            if p.generalCategory == .control {
                guard scalar == "\n" || scalar == "\r" || scalar == "\t" else { return false }
                continue
            }
            if p.isWhitespace { continue }
            if p.isDefaultIgnorableCodePoint || scalar == "\u{2800}" { continue }
            switch p.generalCategory {
            case .nonspacingMark, .enclosingMark, .spacingMark, .format, .unassigned, .privateUse: continue
            default: visible = true
            }
        }
        return visible
    }
}
#endif
