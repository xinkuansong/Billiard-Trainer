"""Period label and AX checks. The real date calculation is covered in TrainingAnalyticsReadTests."""
import unittest

from check_angle_periods import check_empty, check_period, languages, validate_strings


class AngleHistoryPeriodTests(unittest.TestCase):
    def test_date_filter_does_not_promise_a_calendar_month(self):
        tables = languages()
        validate_strings(tables)
        for key, previous in (("statsAngleWeek", "本周"), ("statsAngleMonth", "本月")):
            with self.subTest(key=key), self.assertRaises(ValueError):
                validate_strings({**tables, "zh-Hans": {**tables["zh-Hans"], key: previous}})

    def test_selected_period_must_be_unique_on_screen_and_tappable(self):
        tree = """Window (Main), {{0.0, 0.0}, {360.0, 640.0}}
        Button, {{18.0, 102.0}, {148.5, 49.5}}, label: 'History'
        Button, {{193.5, 102.0}, {148.5, 49.5}}, label: 'Stats', Selected
        ScrollView, {{0.0, 160.5}, {360.0, 479.5}}, identifier: 'pro.authorized'
        TabBar, {{0.0, 585.0}, {360.0, 55.0}}
        Button, {{20.0, 401.0}, {91.0, 44.0}}, label: '1 week', Selected
        Button, {{135.0, 401.0}, {91.0, 44.0}}, label: '1 month'"""
        self.assertEqual(len(check_period(tree, "en", 0)), 2)
        for failure in (tree.replace("'1 week', Selected", "'1 week'"), tree + ", Selected",
                        tree.replace("49.5}}, label: 'Stats'", "52.1}}, label: 'Stats'"),
                        tree.replace("401.0", "118.0"), tree.replace("401.0", "542.0"),
                        tree.replace("44.0", "19.5"), tree.replace("135.0", "65.0"),
                        tree.replace("401.0", "630.0"), tree.replace("1 month", "This month")):
            with self.subTest(failure=failure), self.assertRaises(ValueError):
                check_period(failure, "en", 0)


    def test_empty_message_requires_readable_hint_above_tab_bar(self):
        tree = """Window (Main), {{0, 70.5}, {360, 639}}
        Button, {{18, 102}, {148.5, 49.5}}, label: 'History'
        Button, {{193.5, 102}, {148.5, 49.5}}, label: 'Stats', Selected
        ScrollView, {{0, 160.5}, {360, 549}}, identifier: 'pro.authorized'
        TabBar, {{0, 654.4}, {360, 55.1}}
        StaticText, {{77.4, 530}, {205.1, 22.9}}, label: 'No results for this filter'
        StaticText, {{83.1, 562}, {193.9, 43.1}}, label: 'Try a different question type or time range.'"""
        table = languages()["en"]
        self.assertEqual(len(check_empty(tree, "en", table)), 2)
        for y in ("634.5", "547"):
            with self.subTest(y=y), self.assertRaises(ValueError):
                check_empty(tree.replace("83.1, 562", "83.1, " + y), "en", table)
