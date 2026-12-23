from copy import deepcopy
import unittest

from pocket_review import build
from pocket_responses import render, validate


def sample(proof):
    rows = []
    for index in range(4):
        card = proof['cards'][index % 2]
        rows.append(dict(drill=card['drill'], field='nameZh' if index < 2 else card['key'],
                         prompt=card['title' if index < 2 else 'shot'],
                         reply='<example> 兩行\n試讀', marks=[] if index == 1 else [[0.1, 0.85]]))
    return dict(language=proof['language'], region='US' if proof['language'] == 'en' else 'TW',
                at='2026-12-14T01:15:00.000Z', revision=proof['revision'], answers=rows)


class PocketSheetTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.proof = build('zh-Hant')[1]

    def test_replay_preserves_verbatim_answers_and_image_relative_marks(self):
        response = sample(self.proof)
        validate(response, self.proof)
        response['region'] = 'HK'
        html = render(response)
        self.assertEqual(html.count('&lt;example&gt; 兩行\n試讀'), 4)
        self.assertNotIn('<example>', html)
        self.assertEqual(html.count('left:10.00000%;top:85.00000%'), 3)
        self.assertEqual(html.count('data:image/png;base64,'), 4)

    def test_reject_wrong_language_version_prompt_or_region(self):
        response = sample(self.proof)
        for key, value in [('language', 'en'), ('region', 'US'), ('revision', 'old'), ('answers', [])]:
            with self.subTest(key=key), self.assertRaises(ValueError):
                validate({**response, key: value}, self.proof)
        for key, value in [('prompt', 'another'), ('drill', 'drill_c010'), ('field', 'description'),
                           ('reply', '  '), ('marks', [[True, 0]]), ('marks', [[0, -1]]),
                           ('marks', [[0, float("nan")]]), ('marks', [[1]])]:
            invalid = deepcopy(response)
            invalid['answers'][0][key] = value
            with self.subTest(key=key), self.assertRaises(ValueError):
                validate(invalid, self.proof)

    def test_blank_marks_and_surrogates_cannot_qualify_as_text(self):
        for text in ("\u2800", "\u115f\u1160\u3164\uffa0", "\u200b\u0301", "ok\ud800"):
            data = sample(self.proof)
            data["answers"][0]["reply"] = text
            with self.subTest(text=text), self.assertRaises(ValueError):
                validate(data, self.proof)

    def test_current_and_previous_answers_keep_exact_words_and_marks(self):
        data = sample(self.proof)
        text = "  👩‍🏫 e\u0301 不清楚。\n  "
        data["answers"][0]["reply"] = text
        for revision in (self.proof["revision"], "936619e9878d3037d5f56504eacb54749f610f2ee86899afcbea3f1279d574d9"):
            data["revision"] = revision
            html = render(data)
            self.assertIn(text, html)
            self.assertEqual(html.count("left:10.00000%;top:85.00000%"), 3)
        data["revision"] = "unknown"
        with self.assertRaisesRegex(ValueError, "revision"):
            render(data)
