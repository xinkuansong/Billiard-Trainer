import unittest

from check_theory_routes import ANGLE, LINKS, PAGES, PRACTICE, ROOT, audit, destinations, links


class TheoryRouteTests(unittest.TestCase):
    def setUp(self):
        self.home = (ANGLE / 'Views/AngleHomeView.swift').read_text()
        self.main = (ROOT / 'App/MainTabView.swift').read_text()
        self.views = {p.stem: p.read_text() for p in PAGES.glob('*View.swift')}
        for view, _ in PRACTICE.values():
            folder = ROOT / 'Features/PositionPlay' if view == 'PositionPlayComposerView' else ANGLE
            self.views[view] = (folder / 'Views' / (view + '.swift')).read_text()

    def test_live_language_resources_and_access_policy(self):
        rows = audit()
        self.assertEqual(len(rows), 153)
        for lang in ('zh-Hans', 'zh-Hant', 'en'):
            current = [r for r in rows if r['language'] == lang]
            self.assertEqual(sum(r['target'] in LINKS for r in current), 38)
            self.assertEqual(sum(r['target'] in PRACTICE for r in current), 13)
            self.assertEqual(sum(r['premium'] for r in current), 5)

    def test_valid_destination_does_not_excuse_wrong_article(self):
        targets = destinations(self.home, self.main, self.views)
        swapped = self.views['TheoryT01View'].replace('.theoryStun)', '.theoryTangent)').replace(
            '.theoryPage(.t02)', '.theoryPage(.t03)')
        with self.assertRaisesRegex(ValueError, 'wrong link'):
            list(links('t01', swapped, targets))

    def test_sidespin_route_title_and_explanation_must_agree(self):
        targets = destinations(self.home, self.main, self.views)
        source = self.views['TheoryT09View']
        old = source.replace('.practiceHomeCorrection)', '.practiceHomeSpin)').replace(
            'route: .aimingCorrection', 'route: .spinAndEnglish')
        with self.assertRaisesRegex(ValueError, 'wrong link t09 -> aimingCorrection'):
            list(links('t09', old, targets))
        with self.assertRaisesRegex(ValueError, 'wrong explanation'):
            list(links('t09', source.replace('.theoryLinkAimEffects)', '.theoryLinkSideRebound)'), targets))

    def test_swapped_view_or_card_and_mismatched_navigation_title(self):
        swapped = self.main.replace('case .spinAndEnglish:\n            SpinAndEnglishView()',
                                    'case .spinAndEnglish:\n            AimingPrincipleView()')
        with self.assertRaisesRegex(ValueError, 'practice destination'):
            destinations(self.home, swapped, self.views)
        with self.assertRaisesRegex(ValueError, 'practice card'):
            destinations(self.home.replace('keys: (.practiceHomeRailChart,', 'keys: (.practiceHomeSpin,'),
                         self.main, self.views)
        self.views['TheoryT03View'] = self.views['TheoryT03View'].replace('.theoryTangent)', '.theoryStun)')
        with self.assertRaisesRegex(ValueError, 'article destination'):
            destinations(self.home, self.main, self.views)

    def test_both_composer_entries_must_reach_the_same_view(self):
        mismatched = self.main.replace('case .shotSimulation:\n            PositionPlayComposerView(',
                                       'case .shotSimulation:\n            SpinAndEnglishView(')
        with self.assertRaisesRegex(ValueError, 'composer routes'):
            destinations(self.home, mismatched, self.views)

    def test_unknown_link_format_must_not_silently_reduce_coverage(self):
        targets = destinations(self.home, self.main, self.views)
        source = self.views['TheoryT09View'].replace('LearnDocTextLink(', 'NewLink(', 1)
        with self.assertRaisesRegex(ValueError, 'incomplete links'):
            list(links('t09', source, targets))
