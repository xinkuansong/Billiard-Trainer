import unittest

from check_help_clearance import check_tree, expected_screens, check_membership_notice


class HelpClearanceTests(unittest.TestCase):
    membership = """Window (Main), {{0, 0}, {375, 667}}
      StaticText, {{77, 154}, {251, 43}}, label: 'Under 14'
      Button, {{172, 48}, {187, 44}}, identifier: 'subscription.restore'
      ScrollView, {{0, 92}, {375, 575}}, identifier: 'subscription.scroll'
        StaticText, {{24, 180}, {327, 50}}, label: 'First line
Second line'
        StaticText, {{24, 312}, {327, 60}}, label: 'Under 14'
        Button, {{24, 430}, {327, 102}}, identifier: 'subscription.product.lifetime'
      Button, {{24, 599}, {327, 56}}, identifier: 'subscription.purchase'"""

    def test_only_membership_sheet_notice_counts(self):
        self.assertEqual(check_membership_notice(self.membership, "Under 14"), ((24, 312, 351, 372), 430, 599))
        for bad in ["24, 544", "24, 91", "49, 312"]:
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                check_membership_notice(self.membership.replace("24, 312", bad), "Under 14")
        for old, new in [("        StaticText", "      StaticText"), ("24, 599", "24, 371"),
                         ("60}}, label: 'Under 14'", "60}}, label: 'Under…'")]:
            with self.subTest(new=new), self.assertRaises(ValueError):
                check_membership_notice(self.membership.replace(old, new), "Under 14")

    sample = """Window (Main), {{0, 0}, {375, 667}}
      NavigationBar, {{0, 20}, {375, 44}}
      StaticText, {{16, 354}, {343, 205}}, label: 'Read this.'
      Button, {{16, 559}, {343, 44}}, label: 'Open'"""

    def test_accepts_touching_edges_and_distinguishes_owner_states(self):
        self.assertEqual(check_tree(self.sample, "Read this.", "Open"), (290, 108, 64))
        screens = {n: keys for n, _, keys in expected_screens()}
        self.assertEqual(len(screens), 23)
        self.assertEqual(screens["help-local-zh-Hant"][0], "syncGuestLocalOnly")
        self.assertEqual(screens["help-age-en"][0], "loginAgeLocal")

    def test_offset_window_checks_both_the_answer_and_the_entire_link(self):
        # The 13 mini on iOS 17 can place its main window below the screen origin.
        tree = """Window (Main), {{0, 70.5}, {360, 639}}
      NavigationBar, {{0, 93}, {360, 49.5}}
      StaticText, {{16, 590}, {328, 69}}, label: 'Read this.'
      Button, {{16, 659}, {328, 50.5}}, label: 'Open'"""
        self.assertEqual(check_tree(tree, "Read this.", "Open"), (447.5, 50.5, 0))
        with self.assertRaises(ValueError):
            check_tree(tree.replace("328, 50.5", "328, 51"), "Read this.", "Open")

    def test_rejects_scroll_cutoff_overlap_and_wrong_window(self):
        for old, new in [("354", "603"), ("354", "60"), ("559", "558"), ("559", "640"),
                         ("343, 44", "376, 44"), ("Read this.", "Read…"), ("Open", "Other"),
                         ("Button,", "Window, {{0, 0}, {375, 667}}\n Button,")]:
            with self.subTest(new=new), self.assertRaises(ValueError):
                check_tree(self.sample.replace(old, new), "Read this.", "Open")
