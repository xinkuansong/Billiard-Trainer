"""Keep both sides of the route when a menu and a lesson share a test run."""
import contextlib
import io
import json
from pathlib import Path
import struct
from tempfile import TemporaryDirectory
import unittest

from record_review import attachment_stem, evidence, page, shared_scenes


class RecordReviewTests(unittest.TestCase):
    def test_safety_uses_article_captions(self):
        rendered = self.render('language-theory-nav-en-safety-check', 'language-theory-nav-en-safety-rail')
        self.assertIn('英文防守课', rendered)
        self.assertIn('靠库后的选择与一库解球', rendered)
        self.assertIn('防守自检', rendered)
        self.assertNotIn('课程与动作快照', rendered)

    def test_catalog_failure_and_existing_subscription_have_separate_evidence(self):
        faults = self.render('language-membership-catalog-stall-stuck-en',
                             'language-membership-catalog-throw-retry-zh-Hant',
                             'language-membership-catalog-empty-offer-zh-Hans')
        self.assertIn('商品加载超时 · 仍未出现重试', faults)
        self.assertIn('商品请求抛错 · 可重试', faults)
        self.assertIn('空列表使用设备分支的提示', faults)
        subscriptions = self.render('language-membership-monthly-profile-en',
                                    'language-membership-yearly-status-zh-Hant',
                                    'language-membership-yearly-upgrade-zh-Hans')
        self.assertIn('原月订阅 · 我的', subscriptions)
        self.assertIn('原年订阅 · 权益与到期日', subscriptions)
        self.assertIn('原年订阅 · 查看升级方案', subscriptions)
        self.assertNotIn('注入故障', subscriptions)

    def test_window_size_is_not_inferred_from_png_orientation(self):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            png = b"\x89PNG\r\n\x1a\n" + bytes(8) + struct.pack(">II", 1640, 2360)
            (root / "shot.png").write_bytes(png)
            tree = root / "shot-tree.txt"
            tree.write_text("Element subtree:\nWindow (Main), 0x1, {{0.0, 0.0}, {1180.0, 820.0}}")
            items = []
            card = evidence(root, "shot", "Summary", items)
            self.assertIn("主窗口 1180 × 820 pt · PNG 编码 1640 × 2360 px", card)
            self.assertEqual((items[0]["width"], items[0]["height"]), (1640, 2360))
            tree.write_text("Element subtree:")
            self.assertNotIn("主窗口", evidence(root, "shot", "Summary", []))

    def test_same_scene_distinguishes_methods_and_never_borrows_a_tree(self):
        with TemporaryDirectory() as tmp:
            archive = Path(tmp) / "all"
            archive.mkdir()
            tests = []
            for test, files in (("read<1>", ["a.png", "a.txt"]), ("save", ["b.png"])):
                attachments = []
                for file in files:
                    (archive / file).touch()
                    suffix = "-tree.txt" if file.endswith(".txt") else ".png"
                    attachments.append(dict(suggestedHumanReadableName="lesson-expanded" + suffix,
                                            exportedFileName=file))
                tests.append(dict(testIdentifier=test, attachments=attachments))
            (archive / "manifest.json").write_text(json.dumps(tests))
            first, second, _ = shared_scenes(Path(tmp)).split("</li>")
            self.assertIn("read&lt;1&gt;", first)
            self.assertIn("all/a.png", first)
            self.assertIn("all/a.txt", first)
            self.assertIn("all/b.png", second)
            self.assertNotIn("控件树", second)

    def render(self, *names):
        with TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / 'summary.json').write_text(json.dumps(dict(failedTests=0, passedTests=1, totalTestCount=1)))
            for name in names:
                (root / (name + '.png')).write_bytes(b'\x89PNG\r\n\x1a\n' + b'\x00' * 8 + struct.pack('>II', 10, 20))
                (root / (name + '-tree.txt')).write_text('Element subtree:')
            with contextlib.redirect_stdout(io.StringIO()):
                page(root, 'Test', before=False)
            rows = json.loads((root / 'frames.json').read_text())
            self.assertCountEqual([item['file'] for item in rows], [name + '.png' for name in names])
            return (root / 'index.html').read_text()

    def test_native_tab_states_have_distinct_start_and_system_frames(self):
        html = self.render("lesson-tabs-start", "lesson-tabs-stats-system", "lesson-tabs-stats-en",
                           "lesson-tabs-practice-zh-Hant")
        self.assertIn("五个标签页切语前后", html)
        self.assertNotIn("首课保存与历史读回", html)
        self.assertIn('id="tabs-start"', html)
        self.assertIn('id="tabs-practice"', html)
        self.assertNotIn('id="tabs-profile"', html)
        self.assertLess(html.index("lesson-tabs-stats-en.png"), html.index("lesson-tabs-stats-system.png"))
        self.assertIn("跟随系统 · 简体中文", html)

    def test_score_error_while_editing_is_separate_from_dismissed_keyboard(self):
        html = self.render('lesson-totalDraft-zh-Hans', 'lesson-totalConfirm-en',
                           'lesson-totalRefocus-en', 'lesson-totalCorrected-en')
        self.assertIn('收起键盘后 · 核对杆号与成绩', html)
        self.assertIn('再次编辑 · 英文提示与键盘', html)
        self.assertIn('总球数修正为 12', html)
        for stem in ('totalConfirm', 'totalRefocus', 'totalCorrected'):
            self.assertIn(f'lesson-{stem}-en-tree.txt', html)
            self.assertIn(f'lesson-{stem}-en.png', html)

    def test_help_and_reload_use_their_own_captions(self):
        help_page = self.render('language-help-4-en', 'language-sync-local-zh-Hans',
                                'language-help-4-en-end', 'language-journal-pair-zh-Hant')
        self.assertIn('训练帮助、心得与数据管理', help_page)
        self.assertIn('游客记录保留在本机 · 数据管理', help_page)
        paths = self.render('language-login-age-en', 'language-pro-age-zh-Hant',
                            'language-restore-age-en', 'language-login-local-zh-Hans')
        for title in ('从游客头像查看限制', '会员功能限制', '从恢复购买查看限制', '旧记录保留在本机 · 登录选项'):
            self.assertIn(title, paths)
        self.assertIn('同一天的两次训练', help_page)
        retry = self.render('language-membership-failed-footer-en', 'language-membership-reloaded-inline-en')
        self.assertIn('加载失败 · 底部操作区', retry)
        self.assertIn('方案区重试后', retry)

    def test_library_and_export_evidence_describe_the_fixture(self):
        library = self.render('lesson-librarySaved-zh-Hant', 'lesson-libraryScroll-en',
                              'language-layout-moved-zh-Hans', 'language-layout-applied-en')
        self.assertIn('动作库切语与球桌布局', library)
        self.assertIn('退出编辑 · 已应用的控件位置', library)
        tools = self.render('lesson-languageUnreadable-zh-Hans', 'lesson-languageMixedTools-en',
                            'lesson-languageMixedToolsLight-zh-Hant')
        self.assertIn('浅色外观下的工具记录', tools)
        photo = self.render('lesson-photoDenied-en', 'lesson-photoRestricted-zh-Hans', 'lesson-photoFailed-zh-Hant')
        self.assertIn('未写入真实相册', photo)
        self.assertIn('模拟相册访问受限', photo)

    def test_xctest_moves_dotted_figure_ids_after_the_uuid(self):
        prefix = "language-theory-nav-en-theoryT08"
        receipt = "_0_C2DBD5EA-D3A9-4284-B312-CE3079C0E573"
        for name in ("zoneFigure", "flowFigure", "phaseFigure-steps", "tangentFigure-detail"):
            for part in ("", "-tree"):
                self.assertEqual(attachment_stem(prefix + receipt + "." + name + part),
                                 prefix + "-" + name + part)
        self.assertEqual(attachment_stem(prefix + receipt + ".png"), prefix)
        self.assertEqual(attachment_stem("unrelated" + receipt + ".zoneFigure"), "unrelated")

    def test_document_and_drill_ids_are_preserved(self):
        stem = 'language-library-reference-drill_c023-en'
        suffix = '_0_C2DBD5EA-D3A9-4284-B312-CE3079C0E573'
        self.assertEqual(attachment_stem(stem + suffix + '.png'), stem)
        self.assertEqual(attachment_stem(stem + '-tree' + suffix + '.txt'), stem + '-tree')
        self.assertEqual(attachment_stem('test_0_other.png'), 'test_0_other')
        result = self.render(stem, 'language-library-reference-drill_c022-en', 'aim-terms-zh-Hans',
                             'lesson-multi-layout-en', 'methods-tangent-zh-Hant', 'adjustments-live-en',
                             'language-history-facts-result', 'language-history-disk-result')
        self.assertIn('language-history-disk-result-tree.txt', result)
        self.assertIn(stem + '-tree.txt', result)
        self.assertIn('lesson-multi-layout-en-tree.txt', result)

    def test_native_pairs_survive_mixed_step_and_language_order(self):
        result = self.render("language-angles-zh-Hans", "language-twoBall-free-en-aiming",
                             "language-three-settings-zh-Hant", "language-contact-settings-zh-Hans")
        for stem in ("twoBall-free-en-aiming", "three-settings-zh-Hant", "contact-settings-zh-Hans"):
            self.assertIn("language-" + stem + "-tree.txt", result)

    def test_drill_and_owner_can_share_a_run(self):
        result = self.render("language-owner-account-en", "language-owner-restored-zh-Hans",
                             "language-library-shot-zh-Hant", "language-library-add-en")
        self.assertIn("动作库与精讲 · 本机语言偏好", result)
        self.assertIn("模拟登录后", result)
        self.assertIn("language-library-shot-zh-Hant-tree.txt", result)

    def test_binding_and_equipment_share_one_device_archive(self):
        result = self.render("language-binding-info-wechat-en", "language-binding-security-tip-large-wide-zh-Hant",
                             "language-binding-info-offline-en", "language-style-changed-zh-Hans",
                             "language-about-top-en", "language-style-sound-zh-Hant")
        self.assertIn("通用设置、外观与关于 · 账号绑定", result)
        self.assertIn("language-binding-security-tip-large-wide-zh-Hant-tree.txt", result)
        self.assertIn("更换台呢后重进", result)
        self.assertNotIn("StoreKit", result)

    def test_membership_has_separate_scenes_for_large_text_and_receipt(self):
        result = self.render('language-membership-restored-zh-Hant', 'language-membership-price-large-en')
        self.assertIn('购买与已开通权益', result)
        self.assertIn('language-membership-price-large-en-tree.txt', result)
        self.assertIn('本地 StoreKit', result)

    def test_lesson_only_keeps_lesson_heading_and_links(self):
        result = self.render('lesson-draft-en', 'lesson-draft-before')
        self.assertNotIn('个人信息与账号提示', result)
        self.assertIn('href="#draft"', result)

    def test_mixed_menu_onboarding_and_lesson(self):
        result = self.render('language-menu-guest-top-zh-Hant', 'language-tour-5-en', 'lesson-draft-en',
                             'lesson-draft-before', 'lesson-draft-system', 'lesson-draft-zh-Hant')
        for scene in ('tour-5', 'menu-guest-top', 'draft'):
            self.assertIn(f'href="#{scene}"', result)

    def test_tablet_binding_and_both_shot_orientations(self):
        result = self.render('language-binding-info-large-wide-en', 'lesson-trainingPortrait-zh-Hans',
                             'lesson-trainingLandscape-zh-Hans', 'lesson-readerInitial-en',
                             'lesson-readerFirstDrag-en', 'lesson-readerSecondDrag-en')
        for scene in ('trainingPortrait', 'trainingLandscape', 'readerInitial', 'readerFirstDrag', 'readerSecondDrag'):
            self.assertIn(f'href="#{scene}"', result)
        self.assertIn("训练内精讲", result)

    def test_landscape_guide_is_next_to_its_portrait_counterpart(self):
        html = self.render("lesson-full-en", "lesson-fullLandscape-en", "lesson-next-en")
        self.assertLess(html.index('href="#full"'), html.index('href="#fullLandscape"'))
        self.assertLess(html.index('href="#fullLandscape"'), html.index('href="#next"'))

    def test_v4_record_can_share_a_template_run(self):
        html = self.render("language-v4-home-en", "language-v4-expanded-en", "language-v4-overview-zh-Hant",
                           "language-v4-drill-zh-Hans", "language-builder-reopened-en")
        self.assertIn("旧自建模版升级与重启", html)
        self.assertIn("language-v4-drill-zh-Hans-tree.txt", html)
