"""Build a local, cross-snapshot index. A later result never erases an earlier failure."""
from argparse import ArgumentParser
from collections import Counter, defaultdict
from hashlib import sha256
from html import escape
import csv
import json
from pathlib import Path
import re


# Explicitly scoped companion cases from the plan. Keep the complete suite and method
# together so a similarly named diagnostic does not count as an acceptance run.
COMPANION_CASES = frozenset({
    'KBallPracticeUITests/testBaselineRetryAndSimplifiedMenu',
    'LoginFlowUITests/testMembershipLoginReturnsAfterConsentWithoutAutomaticPurchase',
    'LoginFlowUITests/testProfileLoginReceivesGlobalSyncChoice',
    'MultiBallPracticeUITests/testMultiPaletteEdgesAndUndoEnglish',
    'MultiBallPracticeUITests/testMultiPaletteEdgesAndUndoHans',
    'MultiBallPracticeUITests/testMultiPaletteEdgesAndUndoHant',
    'MultiBallPracticeUITests/testPlanningFailureScoreDetails',
    'OnboardingProUITests/testButtonAndSwipePagingThenGuestTraining',
    'OnboardingProUITests/testStoreKitLifetimePurchaseAndRestore',
    'P3_DrillLibraryUITests/testLibraryScrollRestoredAfterClosingDrill',
    'RemainingTeachingAdoptionUITests/testAtlasSpeedEnglish',
    'RemainingTeachingAdoptionUITests/testAtlasSpeedHans',
    'RemainingTeachingAdoptionUITests/testAtlasSpeedHant',
    'SceneTrainingRulesUITests/testEnglishLastSceneAim',
    'SceneTrainingRulesUITests/testEnglishLastSceneAngle',
    'SceneTrainingRulesUITests/testFreePracticeRestartAppliesDraftOnConfirmation',
    'SceneTrainingRulesUITests/testLastFreeAnswerKeepsResultAndAllowsSummary',
    'SceneTrainingRulesUITests/testSimplifiedLastSceneAim',
    'SceneTrainingRulesUITests/testSimplifiedLastSceneAngle',
    'SceneTrainingRulesUITests/testTraditionalLastSceneAim',
    'SceneTrainingRulesUITests/testTraditionalLastSceneAngle',
    'SeparationPracticeUITests/test2DCompleteShotRetryReplayAndSummary',
    'SeparationPracticeUITests/testFree3DAndSharedLastQuestionQuota',
    'SeparationPracticeUITests/testSavedFirstShotHistorySurvivesAccountRelaunch',
    'SnakePracticeUITests/testSnakePaletteEdgesAndOrderEnglish',
    'SnakePracticeUITests/testSnakePaletteEdgesAndOrderHans',
    'SnakePracticeUITests/testSnakePaletteEdgesAndOrderHant',
    'ThreeBallPracticeUITests/test2DTwoStagePlanning',
    'ThreeBallPracticeUITests/test3DUnplayableContinuationNoticeAndRetry',
    'ThreeBallPracticeUITests/testSettingsCancelAndAdaptiveStates',
    'TrainingMultiSelectionUITests/testSixSceneSettingsKeepMultiSelectionPopoverOpen',
    'TwoBallPracticeUITests/test2DFreeFlow',
    'TwoBallPracticeUITests/testLightLargeTextSettingsAndResult',
    'V54ScheduleUITests/testPlanDetailFourBusinessStatesAndComposerAccessibility',
    'V54ScheduleUITests/testTodayScheduleUnifiedTitlesAndHistoryDisclosure',
    'V54ScheduleUITests/testV79HistorySourceOpensActualLibraryPlayback',
})


def read(path):
    return json.loads(path.read_bytes())


def fixture_label(job):
    """Keep the all-lessons graphics fixture separate from the three-lesson app."""
    selectors = job['spec'].get('tests', [])
    if any(s.startswith(('CuePhysTests/CueDrillTextTests/testX1OldManifest',
                         'CuePhysUITests/CueLanguageUITests/testX1OldManifest')) for s in selectors):
        return 'X1 错版清单'
    if any(s.startswith('CuePhysTests/CueDrillTextTests/testX1SceneOnlyReader') for s in selectors):
        return 'X1 全库底图'
    return ''


def nodes(children):
    for node in children:
        yield node
        yield from nodes(node.get('children', []))


def results(review, *, all_ui=False):
    code = review.name.removeprefix('review-')
    remote = review.parent / f'remote-{code}'
    job = read(remote / 'job.json')
    receipt = read(remote / 'fetch-verification.json')
    summary = read(review / 'summary.json')
    tests = read(review / 'tests.json')
    evidence = remote / 'evidence'
    recorded = read(evidence / 'evidence-sha256.json')
    log = (evidence / 'tests.log').read_bytes()
    if (not receipt['verified'] or not receipt['evidence_available'] or receipt['job_id'] != job['job_id']
            or receipt['snapshot_id'] != job['spec']['snapshot_id'] or sha256(log).hexdigest() != recorded['tests.log']):
        raise ValueError(f'{review}: unverified archive or log')
    config, = summary['devicesAndConfigurations']
    device = config['device']
    run_device, = tests['devices']
    cases = [n for n in nodes(tests['testNodes']) if n['nodeType'] == 'Test Case']
    counts = Counter(n['result'] for n in cases)
    if (run_device['deviceId'] != device['deviceId'] or len(cases) != summary['totalTestCount']
            or counts['Passed'] != summary['passedTests'] or counts['Failed'] != summary['failedTests']
            or counts['Skipped'] != summary['skippedTests']):
        raise ValueError(f'{review}: xcresult summary mismatch')
    # Keep the executed cases and job-level omissions separate. A suite may
    # pass while an individual selector from the requested set was never run.
    def executed(tree, bundle=''):
        for item in tree:
            if item['nodeType'] in ('Unit test bundle', 'UI test bundle'):
                yield from executed(item.get('children', []), item['name'])
            elif item['nodeType'] == 'Test Case':
                yield (bundle + '/' if bundle else '') + item['nodeIdentifier'].removesuffix('()')
            else:
                yield from executed(item.get('children', []), bundle)
    ran = set(executed(tests['testNodes']))
    missing = [sel for sel in job['spec'].get('tests', [])
               if not any(name == sel.removesuffix('()') or name.startswith(sel + '/') for name in ran)]
    for node in cases:
        test = node['nodeIdentifier']
        # A capture-only diagnostic can succeed while recording invalid behavior.
        # Keep its original receipts outside the UI acceptance totals.
        if test in ('CueLanguageUITests/testObserveEditingTotalBelowMade()',
                    'SidespinLessonLinkTests/testLessonLinksAndReturn()'):
            continue
        if test.removesuffix('()') not in COMPANION_CASES and not re.fullmatch(r'(?:\w+LanguageUITests/test\w+|\w+UITests/test\w*Language\w*)\(\)', test) and not test.startswith(('CueLanguageUITests/', 'LoginAppearanceUITests/', 'AccountLanguageUITests/',
                                'LibraryLanguageUITests/', 'V54ScheduleUITests/testTemplateCardColumnsAndCount(',
                                'V54ScheduleUITests/testPlanListTemplateBackStack(',
                                'V31W5WalkthroughUITests/test05_customPlanBuilderRoundsStepper(',
                                'OnboardingProUITests/testMembership',
                                'OnboardingProUITests/testLocalizedProductFailureAnd',
                                'OnboardingProUITests/testProLargeTextKeepsPlansLegalStateAndPurchaseReachable(',
                                'P8_ProfileSettingsUITests/testWeChatLoginWithoutInstalledWeChatRecoversToGuest(',
                                'P8_ProfileSettingsUITests/testSettingsAppearancePills(',
                                'P8_ProfileSettingsUITests/testSettingsAppearancePersistsAcrossColdRelaunch(',
                                'RenderQualityV62UITests/testFrameRateSettings(',
                                'P8_ProfileSettingsUITests/testAccountSecurityShowsBindingAvailability(')):
            if all_ui and (test.partition('/')[0].endswith('UITests')
                           or 'CuePhysUITests/' + test.removesuffix('()') in ran):
                raise ValueError(f'{review}: unclassified UI case {test}')
            continue
        name = test.removeprefix('CueLanguageUITests/').removesuffix('()')
        if variant := fixture_label(job):
            name = variant + ' / ' + name
        yield dict(test=name, result=node['result'], missing=missing, job=job.get('state'),
                   batch=review.parent.name[4:] + code.upper(), model=device['modelName'],
                   os=device['osVersion'], finished=summary['finishTime'], snapshot=receipt['snapshot_id'],
                   files=review.relative_to(review.parent.parent).as_posix(), gallery=(review/'index.html').is_file())


def collect(root, *, all_ui=False):
    rows = []
    for folder in root.glob('wave*'):
        if not re.fullmatch(r'wave[0-9]+', folder.name):
            continue
        for review in folder.glob('review-*'):
            if not re.fullmatch(r'review-[a-z]+', review.name):
                continue
            if (review / 'summary.json').is_file():
                rows.extend(results(review, all_ui=all_ui))
    return sorted(rows, key=lambda row: (row['finished'], row['test']))


def check_methods(rows, methods, *, all_ui=False):
    """Only compare archived UI runs. The two external login reports have no local queue receipts."""
    actual = {(r['batch'], r['test'].split(' / ')[-1], r['result']) for r in rows}
    required = set()
    for row in methods:
        if row['级别'] == '单元' or row['证据'] in ('login-after', 'login-compact'):
            continue
        if row['级别'] != 'UI':
            raise ValueError('Unknown method type: ' + row['级别'])
        name = row['原始选择器'].removeprefix('CueLanguageUITests/')
        required.add((row['证据'], name, row['结果']))
    if not required or required - actual:
        raise ValueError(f'Missing native UI results: {sorted(required - actual)[:5]}')
    if all_ui and actual - required:
        raise ValueError(f'UI results without a scope: {sorted(actual - required)[:5]}')
    return len(required)


def group(rows):
    groups = defaultdict(list)
    for row in sorted(rows, key=lambda r: r['finished']):
        groups[row['test'], row['model'], row['os']].append(row)
    return groups


def pilot_path(name):
    """Map reviewed UI cases to the five paths in PLAN-v1 §7, independent of outcome."""
    if name in ('testLanguageSwitchPersistsAndReturnsToSystem',
                'testLanguageSelectionInResizedPadWindow',
                'test_tabSelection_afterLanguageChange_keepsEachPageState',
                'testUnknownLanguageShowsSystemSelectionAndEffectiveSecondPreference',
                'AccountLanguageUITests/testLanguagePreferenceAcrossLoginAndLogout'):
        return '1 · 语言选择与重启'
    if name in ('testMinimizedSessionSurvivesLanguageChange', 'testDraftScoreAndNoteAfterSwitch',
                'testCorrectTotalAfterLanguageSwitch', 'testEnglishScoreGrid', 'testTraditionalScoreGrid', 'testSimplifiedScoreGrid',
                'testRestResumeFromScheduleRow', 'testRestActivityFollowsLanguage',
                'testRestNotificationUsesNewLanguage', 'testRestSessionFollowsLanguage'):
        return '2 · 训练、暂停与草稿'
    if name.startswith(('testMissingGuide', 'testLegacyV4Template')) or name == 'testGuideFormationFallbackAndReturn':
        return '5 · 旧版兼容与缺图回退'
    if name.startswith(('testGuide', 'testReader', 'testSidespin', 'LibraryLanguageUITests/testStopShot')):
        return '3 · 精讲与球形切换'
    if name.startswith(('testLessonSave', 'testSummaryHistory')) or name in (
            'testSavedOfficialLessonSurvivesAccountRelaunch',
            'testLessonUnsavedRelaunch', 'testBaselineRecord', 'testStoredRecordLabelsAndDisclosure',
            'testSavedSummaryLeavesPreviousMonthStatisticsAndOpensCommittedDay'):
        return '4 · 保存、历史与恢复'
    return ''


def domain(name):
    if name == 'OnboardingProUITests/testButtonAndSwipePagingThenGuestTraining':
        return '语言与导航'
    for prefix, label in [
        (('X1 全库底图 / ', 'X1 错版清单 / '), '精讲隔离测试'),
        (('OnboardingProUITests/testMembership',
          'OnboardingProUITests/testLocalizedProductFailureAnd',
          'OnboardingProUITests/testProLargeTextKeepsPlansLegalStateAndPurchaseReachable'), '会员与恢复购买'),
        (('TrainingHelpLanguageUITests/', 'ManualTrainingLanguageUITests/'), '训练帮助与心得'),
        (('LoginFlowUITests/testMembershipLoginReturnsAfterConsentWithoutAutomaticPurchase',
          'OnboardingProUITests/testStoreKitLifetimePurchaseAndRestore'), '会员与恢复购买'),
        (('V54ScheduleUITests/testV79HistorySourceOpensActualLibraryPlayback',
          'SeparationPracticeUITests/testSavedFirstShotHistorySurvivesAccountRelaunch'), '保存与历史'),
        (('V54ScheduleUITests/testPlanDetailFourBusinessStatesAndComposerAccessibility',
          'V54ScheduleUITests/testTodayScheduleUnifiedTitlesAndHistoryDisclosure'), '计划和首页'),
        (('LibraryLanguageUITests/', 'P3_DrillLibraryUITests/testLibraryScrollRestoredAfterClosingDrill',
          'testEnglishDrillIndexUnderTurkishLocale', 'testLibraryKeepsSearchFavoriteAndScrollAcrossSettings'), '动作库与收藏'),
        (('V54ScheduleUITests/', 'V31W5WalkthroughUITests/', 'testBuildTemplate', 'testTemplate'), '训练模版'),
        (('AccountLanguageUITests/testLanguagePreference',), '语言与导航'),
        (('AccountLanguageUITests/testBinding',), '登录和绑定'),
        (('AccountLanguageUITests/testAppearance', 'AccountLanguageUITests/testAbout',
          'P8_ProfileSettingsUITests/testSettingsAppearance', 'RenderQualityV62UITests/testFrameRateSettings'),
         '通用设置与外观'),
        (('AccountLanguageUITests/', 'LoginFlowUITests/testProfileLoginReceivesGlobalSyncChoice'), '资料与同步'),
        (('LoginAppearanceUITests/', 'P8_ProfileSettingsUITests/'), '登录和绑定'),
        (('ControlLayoutPlacementUITests/', 'testSharedTable'), '球桌与控件'),
        (('Theory', 'AimingDocumentLanguageUITests/'), '理论与速查'),
        (('PracticeHomeLanguageUITests/', 'ComposerLanguageUITests/', 'CustomFormationUITests/',
          'testPhotoLayout', 'testDailyRules', 'testSceneLimitCard', 'testAnglePrediction',
          'testEnglishAnglePrediction', 'testSimplifiedAnglePrediction', 'testTraditionalAnglePrediction',
          'testBankLanguages', 'testKickLanguages', 'AngleDynamicAssistUITests/', 'MultiBallPracticeUITests/',
          'SpatialQuizUITests/', 'TrainingViewMergeUITests/', 'TrainingMultiSelectionUITests/', 'PocketToleranceUITests/',
          'SeparationPracticeUITests/', 'TwoBallPracticeUITests/', 'ThreeBallPracticeUITests/',
          'KBallPracticeUITests/', 'SnakePracticeUITests/', 'SceneTrainingRulesUITests/',
          'DefensePracticeUITests/', 'RemainingTeachingAdoptionUITests/'), '练习与读数'),
        (('testLanguage', 'testNative', 'testUnknownLanguage', 'test_tabSelection_'), '语言与导航'),
        (('testRest',), '休息和提醒'),
        (('testGuide', 'testReader', 'testLibrary', 'testMissingGuide', 'testSidespin'), '精讲与配图'),
        (('testLegacyV4Template',), '训练模版'),
        (('testLesson', 'testSavedOfficialLesson', 'testStored', 'testHistory', 'testSummary', 'testBaseline',
          'testAccountHistory', 'testCognitiveHistory', 'testMixedHistory', 'testSavedSummary',
          'testStatistics', 'testAngleStatistics'), '保存与历史'),
        (('testBefore', 'testPlan', 'testWeekly', 'testMountedHome', 'testCarry', 'testSuggested', 'testDiagonal',
          'testScheduleRemoval', 'testHomeWithoutPlan', 'testHomeCompletedSchedule', 'testHomeMultipleSessions'), '计划和首页'),
    ]:
        if name.startswith(prefix):
            return label
    return '训练与录入'


def render(rows):
    groups = group(rows)
    snapshots = defaultdict(set)
    for row in sorted(rows, key=lambda item: -item['finished']):
        snapshots[row['snapshot']].add(row['batch'])
    total = len(groups)
    failed = sum(row['result'] == 'Failed' for row in rows)
    latest = sum(history[-1]['result'] == 'Passed' for history in groups.values())
    page = ['''<!doctype html><html lang="zh-Hans"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>CuePhys · 三语界面测试记录</title>
<style>
body{margin:auto;padding:2rem 4%;max-width:1060px;background:#f4f6f4;color:#142f29;font:16px/1.65 system-ui}
h1{font-size:clamp(1.55rem,5vw,2.2rem);line-height:1.3}p{max-width:52em}
a{color:#115b44}header{color:#2b6853;font-weight:700}small{color:#50605a}
nav,section{display:flex;flex-wrap:wrap;align-items:center;gap:.7em}
nav{padding:1rem 0;border-top:1px solid #b7c9bf}
select,input{max-width:100%;font:inherit;padding:.53rem .65rem;color:inherit;background:white;border:1px solid #9bb2a7;border-radius:9px}
article{border-radius:14px;background:white;padding:1.05rem 1.35rem;margin-bottom:.85rem}
h2{font-size:1.1rem;margin:.35em 0 .75em;overflow-wrap:anywhere;line-height:1.35}
section{gap:.4em 1em;border-top:1px solid #e4ebe6;padding:.45em 0}
section[hidden]{display:none}
strong{color:#1c664c}.fail{color:#a33c2a}code{color:#586762}
</style>
<header>CuePhys　/　内部试点</header>
<h1>三语界面测试记录</h1>''',
            '<p>配套回归只核对原操作、成绩或导航。会员交易使用本地测试环境。每条记录仅覆盖对应测试实际运行的语言。</p>',
            f'<p>共 {len(rows)} 次运行，保留 {failed} 次失败。精讲隔离测试单列，按用例名、机型和系统版本分为 {total} 组，其中 {latest} 组最近一次通过。</p>',
            '''<p>这里汇集语言测试、球桌与练习、动作库、训练模版、会员与恢复购买、登录外观测试与两条微信入口回归，包含旧版对照与故障包。不同快照的结果仅用于追溯，不能作为同一候选包的通过率。通过只代表该次用例的断言成立。原图需另查截断、遮挡与返回路径。</p>
<p><a href="evidence.json">原始索引</a>　<a href="wave4/review-c/summary.json">第四轮旧版基线失败</a>　<a href="../../tasks/i18n-20261213/current/WAVE4.md">后续修订记录</a></p>
<p>选择源码快照可查看同一版的各批结果。输入完整批次号时只看该批，否则按用例名或部分批次号搜索。最近一次和有过失败都按筛选后的记录判断。</p>
<nav><select id="snapshot" aria-label="源码快照"><option value="">全部源码快照</option>''']
    for digest, batches in snapshots.items():
        label = '、'.join(sorted(batches))
        page.append(f'<option value="{escape(digest)}">{escape(label)} · {escape(digest[:10])}</option>')
    page.append('</select><select id="pilot" aria-label="首课验收路径"><option value="">全部用例</option>')
    for path in sorted({pilot_path(key[0]) for key in groups} - {''}):
        page.append(f'<option value="{path}">M1　{path}</option>')
    page.append('</select><select id="area" aria-label="范围"><option value="">所有范围</option>')
    for area in sorted({domain(key[0]) for key in groups}):
        page.append(f'<option>{area}</option>')
    page.append('''</select><select id="device" aria-label="机型"><option value="">所有机型</option>''')
    for model in sorted({key[1] for key in groups}):
        page.append(f'<option>{escape(model)}</option>')
    page.append('''</select><select id="history" aria-label="筛选结果"><option value="">所有结果</option>
<option value="ever">有过失败</option><option value="open">最近一次未通过</option></select>
<input type="search" placeholder="用例名或批次" aria-label="搜索用例名或批次" id="term">
<output id="count" aria-live="polite"></output></nav>''')
    omissions = {(row['batch'], row['snapshot']): row['missing'] for row in rows if row.get('missing')}
    for (batch, digest), absent in sorted(omissions.items()):
        page.append(f'<details data-batch="{escape(batch)}" data-snapshot="{escape(digest)}">'
                    f'<summary class="fail">{escape(batch)} 批有 {len(absent)} 项未执行，未计入运行数</summary><ul>')
        page.extend(f'<li>{escape(item)}</li>' for item in absent)
        page.append('</ul></details>')
    for (name, model, os), events in sorted(groups.items(), key=lambda pair: -pair[1][-1]['finished']):
        area = domain(name)
        status = 'open' if events[-1]['result'] != 'Passed' else 'pass'
        if any(e['result'] == 'Failed' for e in events):
            status += ' ever'
        page.append(f'<article data-device="{escape(model)}" data-pilot="{pilot_path(name)}" data-area="{area}" data-history="{status}">'
                    f'<small>{area}　/　{escape(model)} · {escape(os)}</small><h2>{escape(name)}</h2>')
        if name in COMPANION_CASES:
            page.append('<small>配套回归 · 保留原测试的语言范围</small>')
        for e in reversed(events):
            result = {'Passed': '通过', 'Failed': '失败', 'Skipped': '跳过'}[e['result']]
            style = '' if result == '通过' else 'fail'
            if e.get('missing'):
                result += '（批次有漏跑）'
            base = e['files']
            gallery = f'<a href="{base}/index.html">批次原图</a>' if e['gallery'] else ''
            page.append(f'<section data-batch="{escape(e["batch"])}" data-snapshot="{escape(e["snapshot"])}" '
                        f'data-result="{e["result"]}"><strong class="{style}">{escape(e["batch"])}　{result}</strong>'
                        f'<code>{escape(e["snapshot"][:8])}</code><a href="{base}/tests.json">逐项结果</a>'
                        f'<a href="{base}/summary.json">批次摘要</a>{gallery}</section>')
        page.append('</article>')
    page.append('''<script>
const value = id=>document.getElementById(id).value;
const batches=new Set(Array.from(document.querySelectorAll('section'),s=>s.dataset.batch.toLowerCase()));
function filter(){
 const term=value('term').trim().toLowerCase();
 const exact=batches.has(term);
 const snapshot=value('snapshot');
 const history=value('history');
 const inSnapshot=s=>!snapshot||s.dataset.snapshot===snapshot;
 const batchMatches=s=>exact ? s.dataset.batch.toLowerCase()===term : s.dataset.batch.toLowerCase().includes(term);
 for(const warning of document.querySelectorAll('details')){
   warning.hidden=!inSnapshot(warning)||(exact&&!batchMatches(warning));
 }
 let count=0, runs=0;
 for(const row of document.querySelectorAll('article')){
   const nameMatches=!exact&&row.querySelector('h2').textContent.toLowerCase().includes(term);
   const matches=[];
   for(const run of row.querySelectorAll('section')){
     run.hidden=!inSnapshot(run)||!(nameMatches||batchMatches(run));
     if(!run.hidden) matches.push(run.dataset.result);
   }
   const visible=matches.length>0 && ['pilot','area','device'].every(id=>!value(id)||row.dataset[id]===value(id)) &&
     (!history || (history==='ever' ? matches.includes('Failed') : matches[0]!=='Passed'));
   row.hidden=!visible;
   if(visible){count++;runs+=matches.length;}
 }
 document.getElementById('count').textContent=count+' 组 · '+runs+' 次运行';
}
document.querySelector('nav').addEventListener('input',filter); filter();
</script></html>''')
    return '\n'.join(page)


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('root', type=Path)
    parser.add_argument('--methods', type=Path, help='Check scoped results before updating the index')
    parser.add_argument('--all-ui', action='store_true',
                        help='Require every non-diagnostic UI case to be indexed and assigned a scope')
    args = parser.parse_args()
    if args.all_ui and not args.methods:
        parser.error('--all-ui requires --methods')
    root = args.root
    rows = collect(root, all_ui=args.all_ui)
    if not rows:
        raise ValueError('No verified UI results')
    if args.methods:
        with args.methods.open(encoding='utf-8-sig') as stream:
            print(check_methods(rows, csv.DictReader(stream, delimiter='\t'), all_ui=args.all_ui), 'scoped UI results matched')
    html = render(rows)
    (root / 'evidence.json').write_text(json.dumps(rows, ensure_ascii=False, indent=2) + '\n')
    (root / 'evidence.html').write_text(html)
    print(len(group(rows)), 'groups', Counter(r['result'] for r in rows))
