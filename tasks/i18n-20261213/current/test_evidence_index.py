from hashlib import sha256
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from evidence_index import check_methods, collect, domain, group, pilot_path, render


class EvidenceIndexTests(unittest.TestCase):
    def test_page_filters_separate_lookups_reviews_and_score_entry(self):
        for area, cases in {
            '动作库与收藏': ['testEnglishDrillIndexUnderTurkishLocale', 'testLibraryKeepsSearchFavoriteAndScrollAcrossSettings'],
            '精讲与配图': ['testLibraryDetailAndTutorialNavigation'],
            '练习与读数': ['testEnglishAnglePredictionLastQuestion', 'testDailyRulesEnglish',
                       'PracticeHomeLanguageUITests/testTopicSearchAndTwoBallInAllLanguages',
                       'RemainingTeachingAdoptionUITests/testAtlasSpeedEnglish',
                       'testSceneLimitCardInAllLanguages', 'testPhotoLayoutLanguagesKeepSaveAndCancel'],
            '保存与历史': ['testAngleStatisticsTraditional', 'testStatisticsEnglish', 'testMixedHistoryScoreHeadingsAndFields',
                       'testAccountHistoryMetrics', 'testSavedSummaryLeavesPreviousMonthStatisticsAndOpensCommittedDay'],
            '训练与录入': ['testMixedTrainingGridTraditional', 'testEnglishScoreGrid'],
        }.items():
            for method in cases:
                with self.subTest(method=method):
                    self.assertEqual(domain(method), area)

    def test_method_check_keeps_original_batch_and_outcome(self):
        rows = [dict(batch='14A', test='X1 全库底图 / testGuideEnglish', result='Failed')]
        method = dict(级别='UI', 证据='14A', 原始选择器='CueLanguageUITests/testGuideEnglish', 结果='Failed')
        self.assertEqual(check_methods(rows, [method, method, dict(级别='单元')]), 1)
        for checks in ([], [dict(method, 证据='14B')], [dict(method, 结果='Passed')],
                       [dict(method, 原始选择器='OtherUITests/testGuideEnglish')]):
            with self.assertRaises(ValueError):
                check_methods(rows, checks)

    def test_guest_onboarding_is_navigation_without_counting_a_language_change(self):
        _, review = self.archive('a', 1, 'Passed')
        path = review / 'tests.json'
        name = 'OnboardingProUITests/testButtonAndSwipePagingThenGuestTraining'
        path.write_text(path.read_text().replace('CueLanguageUITests/testGuideEnglish', name))
        self.assertEqual([row['test'] for row in collect(self.base, all_ui=True)], [name])
        self.assertEqual(domain(name), '语言与导航')
        self.assertEqual(pilot_path(name), '')
        path.write_text(path.read_text().replace(name, name + 'Other'))
        with self.assertRaisesRegex(ValueError, 'unclassified UI'):
            collect(self.base, all_ui=True)

    def test_all_ui_rejects_omissions_at_both_steps(self):
        _, review = self.archive('a', 1, 'Passed')
        path = review / 'tests.json'
        original = path.read_text()
        old = 'CueLanguageUITests/testGuideEnglish'
        for selector in ['KBallPracticeUITests/testUnassigned', 'OtherUITests/testLastSceneAngle',
                         'RemainingTeachingAdoptionUITests/testAtlasSpeedEnglishDiagnostic']:
            path.write_text(original.replace(old, selector))
            with self.assertRaisesRegex(ValueError, 'unclassified UI'):
                collect(self.base, all_ui=True)
        data = json.loads(original.replace(old, 'SettingsChecks/testLastSceneAngle'))
        data['testNodes'] = [dict(nodeType='UI test bundle', name='CuePhysUITests', children=data['testNodes'])]
        path.write_text(json.dumps(data))
        with self.assertRaisesRegex(ValueError, 'unclassified UI'):
            collect(self.base, all_ui=True)
        path.write_text(original.replace(old, 'CueLanguageUITests/testObserveEditingTotalBelowMade'))
        self.assertEqual(collect(self.base, all_ui=True), [])
        path.write_text(original)
        self.archive('b', 2, 'Failed')
        rows = collect(self.base, all_ui=True)
        entry = dict(级别='UI', 证据='11A', 原始选择器=old, 结果='Passed')
        with self.assertRaisesRegex(ValueError, 'without a scope'):
            check_methods(rows, [entry], all_ui=True)
        self.assertEqual(check_methods(rows, [entry, dict(entry, 证据='11B', 结果='Failed')], all_ui=True), 2)

    def test_scoped_companion_case_keeps_failed_run_and_ignores_lookalikes(self):
        name = 'TwoBallPracticeUITests/test2DFreeFlow'
        for code, at, result, method in [('a', 1, 'Failed', name), ('b', 2, 'Passed', name),
                                         ('c', 3, 'Passed', name + 'Diagnostic'),
                                         ('d', 4, 'Passed', 'OtherUITests/test2DFreeFlow')]:
            _, review = self.archive(code, at, result)
            path = review / 'tests.json'
            path.write_text(path.read_text().replace('CueLanguageUITests/testGuideEnglish', method))
        rows = collect(self.base)
        self.assertEqual([(r['test'], r['result']) for r in rows], [(name, 'Failed'), (name, 'Passed')])
        self.assertIn('配套回归 · 保留原测试的语言范围', render(rows))
        self.assertEqual(pilot_path(name), '')
        self.assertEqual(domain(name), '练习与读数')

    def test_end_of_scene_and_settings_results_require_a_scoped_selector(self):
        angle = 'SceneTrainingRulesUITests/testEnglishLastSceneAngle'
        aim = 'SceneTrainingRulesUITests/testTraditionalLastSceneAim'
        settings = 'TrainingMultiSelectionUITests/testSixSceneSettingsKeepMultiSelectionPopoverOpen'
        for i, name in enumerate([angle, aim, settings, angle + 'Preview', 'OtherUITests/testTraditionalLastSceneAim']):
            _, review = self.archive(chr(97 + i), i + 1, 'Failed' if i == 2 else 'Passed')
            path = review / 'tests.json'
            path.write_text(path.read_text().replace('CueLanguageUITests/testGuideEnglish', name))
        rows = collect(self.base)
        self.assertEqual([(r['test'], r['result']) for r in rows],
                         [(angle, 'Passed'), (aim, 'Passed'), (settings, 'Failed')])
        self.assertEqual({domain(row['test']) for row in rows}, {'练习与读数'})

    def test_companion_routes_override_suite_defaults(self):
        for case, area in [
            ('V54ScheduleUITests/testV79HistorySourceOpensActualLibraryPlayback', '保存与历史'),
            ('P3_DrillLibraryUITests/testLibraryScrollRestoredAfterClosingDrill', '动作库与收藏'),
            ('V54ScheduleUITests/testPlanDetailFourBusinessStatesAndComposerAccessibility', '计划和首页'),
            ('OnboardingProUITests/testStoreKitLifetimePurchaseAndRestore', '会员与恢复购买'),
        ]:
            self.assertEqual(domain(case), area)
            self.assertEqual(pilot_path(case), '')

    def test_tab_state_is_part_of_language_navigation(self):
        name = 'test_tabSelection_afterLanguageChange_keepsEachPageState'
        self.assertEqual(domain(name), '语言与导航')
        self.assertEqual(pilot_path(name), '1 · 语言选择与重启')

    def test_windowed_language_picker_is_part_of_settings_navigation(self):
        name = 'testLanguageSelectionInResizedPadWindow'
        self.assertEqual(domain(name), '语言与导航')
        self.assertEqual(pilot_path(name), '1 · 语言选择与重启')

    def test_recording_a_score_defect_is_not_a_pass(self):
        _, review = self.archive('a', 1, 'Passed')
        tests = review / 'tests.json'
        tests.write_text(tests.read_text().replace('testGuideEnglish()', 'testObserveEditingTotalBelowMade()'))
        self.assertEqual(list(collect(self.base)), [])
        self.assertEqual(pilot_path('testCorrectTotalAfterLanguageSwitch'), '2 · 训练、暂停与草稿')

    def test_duplicate_sidespin_destination_is_diagnostic_only(self):
        _, review = self.archive('a', 1, 'Passed')
        tests = review / 'tests.json'
        original = tests.read_text()
        case = 'CueLanguageUITests/testGuideEnglish()'
        tests.write_text(original.replace(case, 'SidespinLessonLinkTests/testLessonLinksAndReturn()'))
        self.assertEqual(list(collect(self.base, all_ui=True)), [])
        fixed = 'TheorySidespinLinkLanguageUITests/testLessonLinksAndReturn'
        tests.write_text(original.replace(case, fixed + '()'))
        rows = list(collect(self.base, all_ui=True))
        self.assertEqual([r['test'] for r in rows], [fixed])
        self.assertEqual(domain(fixed), '理论与速查')

    def test_isolated_graphics_success_does_not_hide_normal_failure_or_untranslated_label(self):
        from english_labels import scan
        self.english_capture('a', 1, '仍需核对', result='Failed')
        self.english_capture('b', 2, 'Shot')
        job = self.base / 'wave11/remote-b/job.json'
        payload = json.loads(job.read_bytes())
        payload['spec']['tests'] = ['CuePhysTests/CueDrillTextTests/testX1SceneOnlyReaderAcrossEveryFormation']
        job.write_text(json.dumps(payload))
        events = collect(self.base)
        self.assertEqual(len(group(events)), 2)
        self.assertEqual(events[0]['result'], 'Failed')
        self.assertEqual(domain(events[1]['test']), '精讲隔离测试')
        self.assertEqual(pilot_path(events[1]['test']), '')
        counts, labels = scan(self.base)
        self.assertEqual(counts['latest'], 2)
        self.assertEqual([(r['snapshot'], r['variant']) for r in labels], [('a', '')])

    def test_training_home_cases_are_separate_from_the_full_pilot_paths(self):
        for name in ('testScheduleRemovalFailureRetainsLessonUntilRetry', 'testHomeWithoutPlanInAllLanguages',
                     'testHomeCompletedScheduleInAllLanguages', 'testHomeMultipleSessionsCountDistinctDaysInAllLanguages'):
            self.assertEqual(domain(name), '计划和首页')
            self.assertEqual(pilot_path(name), '')

    def test_account_lesson_relaunch_includes_initial_failure_and_retry(self):
        name = 'testSavedOfficialLessonSurvivesAccountRelaunch'
        self.assertEqual(pilot_path(name), '4 · 保存、历史与恢复')
        self.assertEqual(domain(name), '保存与历史')

    def test_pilot_paths_separate_missing_art_from_normal_reading(self):
        methods = ['testLanguageSwitchPersistsAndReturnsToSystem', 'testDraftScoreAndNoteAfterSwitch',
                   'testGuideEnglish', 'testSummaryHistoryEnglishRetry', 'testMissingGuideReadingEnglish']
        self.assertEqual([pilot_path(name)[0] for name in methods], list('12345'))
        self.assertEqual(pilot_path('testGuideFormationFallbackAndReturn'), pilot_path(methods[-1]))
        self.assertEqual(pilot_path('SceneTrainingRulesUITests/testSceneAngleLanguagesKeepGridAndFirstAnswer'), '')
        self.assertEqual(domain('TheoryTangentSpinLanguageUITests/testEnglishTangentSpin'), '理论与速查')
        self.assertEqual(domain('SceneTrainingRulesUITests/testSceneAngleLanguagesKeepGridAndFirstAnswer'), '练习与读数')

    def test_path_filter_includes_failed_attempts(self):
        self.archive('a', 1, 'Failed')
        page = render(collect(self.base))
        self.assertIn('data-pilot="3 · 精讲与球形切换"', page)
        self.assertIn('data-history="open ever"', page)

    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.base = Path(tmp.name)

    def archive(self, batch, time, result, os='17.0'):
        remote = self.base / 'wave11' / ('remote-' + batch)
        evidence = remote / 'evidence'
        review = self.base / 'wave11' / ('review-' + batch)
        evidence.mkdir(parents=True)
        review.mkdir(parents=True)
        job = 'host-' + batch
        device = dict(deviceId='sim-' + batch, modelName='SE', osVersion=os)
        (evidence / 'tests.log').write_bytes(b'log')
        files = {
            remote / 'job.json': dict(job_id=job, spec=dict(snapshot_id=batch)),
            remote / 'fetch-verification.json': dict(verified=True, evidence_available=True,
                                                     job_id=job, snapshot_id=batch),
            evidence / 'evidence-sha256.json': {'tests.log': sha256(b'log').hexdigest()},
            review / 'summary.json': dict(totalTestCount=1, passedTests=int(result == 'Passed'),
                                          failedTests=int(result == 'Failed'), skippedTests=0,
                                          finishTime=time, devicesAndConfigurations=[dict(device=device)]),
            review / 'tests.json': dict(devices=[device], testNodes=[dict(
                nodeType='Test Case', result=result, nodeIdentifier='CueLanguageUITests/testGuideEnglish()')])
        }
        for path, value in files.items():
            path.write_text(json.dumps(value))
        return remote, review

    def english_capture(self, batch, timestamp, title, os="17.0", result="Passed", locale="en"):
        _, review = self.archive(batch, timestamp, result, os)
        summary = review / "summary.json"
        meta = json.loads(summary.read_bytes())
        meta["result"] = result
        summary.write_text(json.dumps(meta))
        png = review / f'sample-{locale}.png'
        png.write_bytes(b'image')
        tree = review / f'sample-{locale}-tree.txt'
        tree.write_text("Element subtree:\nWindow (Main), {{0.0, 0.0}, {375.0, 667.0}}\n"
                        "Button, {{1, -1}, {10, 12}}, identifier: 'name', label: 'Edit', value: " + title)
        (review / 'frames.json').write_text(json.dumps([dict(
            file=png.name, sha256=sha256(png.read_bytes()).hexdigest(), treeHash=sha256(tree.read_bytes()).hexdigest()
        )]))
        return tree

    def test_traditional_frames_reject_switches_and_partial_tags(self):
        from traditional_labels import is_traditional_frame
        for name in ('score-zh-Hant.png', 'zh-Hant-lesson.png', 'lesson-zh-Hant-retry.png'):
            self.assertTrue(is_traditional_frame(name), name)
        for name in ('zh-Hant-en.png', 'en-zh-Hant-end.png', 'zh-Hans-zh-Hant.png',
                     'zh-Hantish.png', 'zh-Hant-tree.txt', 'score-zh.png', 'labelzh-Hant.png'):
            self.assertFalse(is_traditional_frame(name), name)

    def test_traditional_labels_keep_source_and_failure_and_ignore_english_frames(self):
        from traditional_labels import collect_leads, render_leads
        self.english_capture('a', 1, '练习')
        self.english_capture('b', 2, '舊稿', locale='zh-Hant')
        tree = self.english_capture('c', 3, '系统标签 <x>', result='Failed', locale='zh-Hant')
        self.english_capture('d', 4, '練習', os='26.2', locale='zh-Hant')
        counts, rows = collect_leads(self.base, lambda chars: {'统': '統', '练': '練'})
        self.assertEqual((counts['pairs'], counts['latest'], len(rows)), (3, 2, 1))
        self.assertEqual(rows[0]['suite'], 'Failed')
        self.assertEqual(rows[0]['characters'], {'统': '統'})
        html = render_leads(counts, rows)
        self.assertIn('系统标签 &lt;x&gt;', html)
        self.assertIn('sample-zh-Hant.png', html)
        self.assertNotIn('英文页面', html)
        tree.write_text('changed')
        with self.assertRaisesRegex(ValueError, 'Changed attachment'):
            collect_leads(self.base, lambda chars: {})

    def test_english_frame_uses_a_whole_locale_token_in_either_position(self):
        from english_labels import is_english_frame
        for name in ('lesson-score-en.png', 'language-theory-spin-en-chart-back.png', 'routine-en-totals.png'):
            self.assertTrue(is_english_frame(name), name)
        for name in ('lesson-screen.png', 'open-entry.png', 'language-zh-Hant.png',
                     'switch-zh-Hans-en.png', 'switch-en-zh-Hant.png', 'item-en-tree.txt'):
            self.assertFalse(is_english_frame(name), name)

    def test_english_labels_match_latest_frame_not_latest_hit_or_pass(self):
        from english_labels import scan
        self.english_capture('a', 3, 'English')
        self.english_capture('b', 1, '旧文')
        self.english_capture('c', 2, '新文', os='26.2', result="Failed")
        counts, rows = scan(self.base)
        self.assertEqual((counts['pairs'], counts['latest']), (3, 2))
        self.assertEqual(len(rows), 1)
        self.assertEqual((rows[0]['runtime'], rows[0]['line'], rows[0]['suite']), ('26.2', 3, 'Failed'))
        self.assertEqual(rows[0]['area'], '与窗口相交')
        self.assertIn('新文', rows[0]['fields'])

    def test_english_labels_reject_changed_tree_and_image(self):
        from english_labels import scan
        tree = self.english_capture('a', 1, '原文')
        for file in (tree, tree.with_name("sample-en.png")):
            data = file.read_bytes()
            file.write_bytes(b'changed')
            with self.assertRaisesRegex(ValueError, 'Changed attachment'):
                scan(self.base)
            file.write_bytes(data)

    def test_english_labels_use_each_window_and_ignore_labels_that_mention_windows(self):
        from english_labels import candidates
        tree = """Window, 0x100, {{0, 0}, {100, 100}}
  StaticText, {{1, 1}, {9, 4}}, label: 'Window (Main) 中文'
  Button, {{40, 40}, {10, 10}}, label: '查看'
Window (Main), {{100, 100}, {100, 100}}
  Button, {{40, 40}, {10, 10}}, label: '查看'
Window, {{100, 100}, {0, 0}}
  Button, {{95, 95}, {10, 10}}, label: '查看'
Window, 0x102
  Button, {{95, 95}, {10, 10}}, label: '查看'"""
        rows = list(candidates(tree))
        self.assertEqual([row[-1] for row in rows],
                         ['与窗口相交', '与窗口相交', '窗外或零尺寸', '窗外或零尺寸', '窗口未知'])
        self.assertEqual(rows[0][-2], 'StaticText')

    def test_navigation_context_keeps_anonymous_buttons_and_stops_at_siblings(self):
        from english_labels import navigation_contexts
        tree = """Window (Main), {{0, 0}, {375, 667}}
  NavigationBar, {{0, 20}, {375, 44}}, identifier: 'General'
    Button, {{0, 20}, {44, 44}}, label: '返回'
  Other, {{0, 64}, {375, 603}}
    Button, {{0, 64}, {44, 44}}, label: 'NavigationBar, 返回'
  NavigationBar, {{0, 20}, {375, 44}}
    Other, {{0, 20}, {44, 44}}
      Button, {{0, 20}, {44, 44}}, identifier: 'BackButton', label: '返回'
Window, {{0, 0}, {375, 667}}
  Button, {{0, 20}, {44, 44}}, label: '返回'"""
        self.assertEqual(navigation_contexts(tree),
                         {2: "General", 3: "General", 6: "无标题", 7: "无标题", 8: "无标题"})

    def test_english_labels_filter_individual_rows_and_escape_bar_titles(self):
        from english_labels import render, scan
        self.english_capture('a', 1, '返回')
        counts, rows = scan(self.base)
        page = render(counts, rows + [dict(rows[0], navigation="<b>Info</b>")])
        self.assertEqual(page.count('<details '), 1)
        self.assertEqual(page.count('data-bar="0"'), 1)
        self.assertEqual(page.count('data-bar="1"'), 1)
        self.assertIn('导航栏「&lt;b&gt;Info&lt;/b&gt;」', page)

    def test_english_labels_keep_controls_separate_and_show_failed_batch(self):
        from english_labels import render, scan
        self.english_capture('a', 1, '重试', result='Failed')
        counts, rows = scan(self.base)
        page = render(counts, rows + [dict(rows[0], node='StaticText')])
        self.assertEqual(page.count('<details '), 2)
        self.assertIn('data-node="Button"', page)
        self.assertIn('data-node="StaticText"', page)
        self.assertIn('批次未通过', page)

    def test_english_labels_preserve_outside_and_unlocated_leads_and_escape_notes(self):
        from english_labels import candidates, render, scan
        tree = "Button, {{0, 1}, {2, 3}}, label: '文字'\nWindow (Main), {{0, 0}, {375, 667}}\n" \
               "Button, {{375, 1}, {2, 3}}, value: 中文\nButton, {{2, 4}, {0, 3}}, placeholderValue: '中文'"
        self.assertEqual([row[-1] for row in candidates(tree)], ['窗口未知', '窗外或零尺寸', '窗外或零尺寸'])
        self.english_capture('a', 1, '<b>用户笔记</b>')
        page = render(*scan(self.base))
        self.assertIn('&lt;b&gt;用户笔记&lt;/b&gt;', page)
        self.assertNotIn('<b>用户笔记', page)
        self.assertIn('sample-en.png', page)
        self.assertIn('sample-en-tree.txt', page)

    def test_account_language_routes_keep_their_suite(self):
        _, review = self.archive('a', 1, 'Passed')
        tests = review / 'tests.json'
        tests.write_text(tests.read_text().replace('CueLanguageUITests/testGuideEnglish()',
                                                  'AccountLanguageUITests/testPostDeletionNoticeOnly()'))
        rows = collect(self.base)
        self.assertEqual([r['test'] for r in rows], ['AccountLanguageUITests/testPostDeletionNoticeOnly'])
        self.assertIn('资料与同步', render(rows))

    def test_membership_excludes_unrelated_onboarding(self):
        for code, name in [('a', 'testMembershipOfferLanguages'), ('b', 'testTourPresentation'),
                           ('c', 'testProLargeTextKeepsPlansLegalStateAndPurchaseReachable'),
                           ('d', 'testLocalizedProductFailureAndInlineRetry'),
                           ('e', 'testLocalizedProductFailureAndFooterRetry')]:
            _, review = self.archive(code, 1, 'Passed')
            tests = review / 'tests.json'
            tests.write_text(tests.read_text().replace('CueLanguageUITests/testGuideEnglish()',
                                                      f'OnboardingProUITests/{name}()'))
        rows = collect(self.base)
        self.assertEqual([r['test'] for r in rows], [
            'OnboardingProUITests/testLocalizedProductFailureAndFooterRetry',
            'OnboardingProUITests/testLocalizedProductFailureAndInlineRetry',
            'OnboardingProUITests/testMembershipOfferLanguages',
            'OnboardingProUITests/testProLargeTextKeepsPlansLegalStateAndPurchaseReachable'])
        self.assertIn('会员与恢复购买', render(rows))

    def test_help_and_journal_are_separate_from_training_sessions(self):
        for code, suite in [('a', 'TrainingHelpLanguageUITests'), ('b', 'ManualTrainingLanguageUITests')]:
            _, review = self.archive(code, 1, 'Passed')
            tests = review / 'tests.json'
            tests.write_text(tests.read_text().replace('CueLanguageUITests/testGuideEnglish()',
                                                       f'{suite}/testJournal()'))
        rows = collect(self.base)
        self.assertEqual(len(rows), 2)
        self.assertIn('训练帮助与心得', render(rows))

    def test_retry_keeps_first_failure_and_splits_os(self):
        self.archive('a', 3, 'Passed')
        self.archive('b', 1, 'Failed')
        self.archive('c', 2, 'Failed', '26.2')
        rows = collect(self.base)
        histories = group(rows)
        self.assertEqual(len(histories), 2)
        self.assertEqual([e['result'] for e in histories['testGuideEnglish', 'SE', '17.0']], ['Failed', 'Passed'])
        page = render(rows)
        self.assertIn('data-history="pass ever"', page)
        self.assertIn('data-history="open ever"', page)

    def test_snapshot_selector_joins_only_identical_inputs_and_preserves_each_result(self):
        self.archive('a', 1, 'Failed')
        self.archive('b', 2, 'Passed')
        self.archive('c', 3, 'Passed')
        a, b, c = collect(self.base)
        old = 'a' * 64
        new = old[:-1] + 'b'
        page = render([dict(a, snapshot=old, missing=['missing']),
                       dict(b, snapshot=new), dict(c, snapshot=new)])
        self.assertEqual(page.count(f'<option value="{new}">'), 1)
        self.assertIn(f'<option value="{old}">11A · ', page)
        self.assertIn(f'<option value="{new}">11B、11C · ', page)
        self.assertIn(f'<details data-batch="11A" data-snapshot="{old}">', page)
        self.assertIn(f'data-snapshot="{old}" data-result="Failed"', page)
        self.assertEqual(page.count(f'data-snapshot="{new}" data-result="Passed"'), 2)

    def test_changed_log_rejected(self):
        remote, _ = self.archive('a', 1, 'Passed')
        (remote / 'evidence/tests.log').write_bytes(b'changed')
        with self.assertRaisesRegex(ValueError, 'unverified'):
            collect(self.base)

    def test_missing_receipt_rejected(self):
        remote, _ = self.archive('a', 1, 'Passed')
        (remote / 'fetch-verification.json').unlink()
        with self.assertRaises(FileNotFoundError):
            collect(self.base)

    def test_other_device_rejected(self):
        _, review = self.archive('a', 1, 'Passed')
        path = review / 'tests.json'
        path.write_text(path.read_text().replace('sim-a', 'sim-other'))
        with self.assertRaisesRegex(ValueError, 'mismatch'):
            collect(self.base)

    def test_setting_failures_are_retained_without_unrelated_rendering_tests(self):
        methods = ['P8_ProfileSettingsUITests/testSettingsAppearancePills',
                   'P8_ProfileSettingsUITests/testSettingsAppearancePersistsAcrossColdRelaunch',
                   'RenderQualityV62UITests/testFrameRateSettings',
                   'RenderQualityV62UITests/testReferenceShotSimulationPlayback']
        for index, method in enumerate(methods):
            _, review = self.archive('abcd'[index], index + 1, 'Failed')
            tests = review / 'tests.json'
            tests.write_text(tests.read_text().replace('CueLanguageUITests/testGuideEnglish', method))
        rows = collect(self.base)
        self.assertEqual([row['test'] for row in rows], methods[:3])
        for row in rows:
            self.assertEqual(row['result'], 'Failed')
            self.assertEqual(domain(row['test']), '通用设置与外观')
            self.assertEqual(pilot_path(row['test']), '')

    def test_library_and_template_ui_kept_without_model_tests(self):
        methods = ['LibraryLanguageUITests/testStopShotsEnglish', 'V54ScheduleUITests/testTemplateCardColumnsAndCount',
                   'V31W5WalkthroughUITests/test05_customPlanBuilderRoundsStepper', 'DrillListViewModelTests/testFilter']
        for i, method in enumerate(methods):
            _, review = self.archive('abcd'[i], i + 1, 'Passed')
            tests = review / 'tests.json'
            tests.write_text(tests.read_text().replace('CueLanguageUITests/testGuideEnglish', method))
        rows = collect(self.base)
        self.assertEqual([row['test'] for row in rows], methods[:3])
        self.assertIn('训练模版', render(rows))

    def test_multiletter_batch_keeps_selector_omissions_out_of_pass_count(self):
        remote, review = self.archive('za', 1, 'Passed')
        method = 'ControlLayoutPlacementUITests/testLayoutLanguageRoundTrip'
        tests = review / 'tests.json'
        tests.write_text(tests.read_text().replace('CueLanguageUITests/testGuideEnglish', method))
        job = remote / 'job.json'
        data = json.loads(job.read_bytes())
        data['spec']['tests'] = [method, 'UnknownTests/testSkipped']
        data['state'] = 'failed'
        job.write_text(json.dumps(data))
        rows = collect(self.base)
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0]['batch'], '11ZA')
        self.assertEqual(rows[0]['missing'], ['UnknownTests/testSkipped'])
        self.assertEqual(rows[0]['result'], 'Passed')
        html = render(rows)
        self.assertIn('球桌与控件', html)
        self.assertIn('1 项未执行', html)
        self.assertIn('UnknownTests/testSkipped', html)
