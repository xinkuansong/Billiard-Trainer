import unittest

from layout_copy import check, compact, validate


class LayoutCopyTests(unittest.TestCase):
    def test_anchored_to_editor_and_error_surfaces(self):
        keys = check()
        self.assertEqual(len(keys), 150)
        self.assertIn("layoutPocketPreview", keys)

    def test_call_format_preserves_label_whitespace(self):
        self.assertEqual(compact('name: "数字 " + d'), 'name:"数字 "+d')

    def test_numeric_labels_keep_their_distinct_parameters(self):
        row = {"key": "layoutDigit", "zh-Hans": "数字 {digit}", "zh-Hant": "數字 {digit}",
               "en": "Digit {digit}"}
        validate(row, ["digit"])
        with self.assertRaises(ValueError):
            validate(dict(row, en="Digit {index}"), ["digit"])

    def test_reordered_user_name_keeps_literal_placeholder(self):
        row = {"key": "layoutExample", "zh-Hans": "{name}，设置", "zh-Hant": "{name}，設定",
               "en": "Settings for {name}"}
        validate(row, ["name"])
        for text in ["Settings", "{mode}", "{name}, {name}", "{name!s}", "模板 {name}", "{{name}}"]:
            with self.subTest(copy=text), self.assertRaises(ValueError):
                validate(dict(row, en=text), ["name"])
