import unittest

from check_aiming_tags import measure


def tree(cue_x=41, cue_y=170):
    # Keep the duplicate glossary definition 107 pt below the angle annotation.
    texts = [("Cue ball", cue_x, cue_y, 41), ("Object ball", 220, 202, 54), ("Ghost ball", 108, 174, 51),
             ("Aim line", 69, 220, 40), ("OB line", 280, 120, 36), ("θ 32°", 136, 217, 27),
             ("Contact", 220, 170, 40), ("Aim point", 224, 244, 48), ("Cue ball", 32, 324, 57)]
    rows = ["Window (Main), {{0.0, 0.0}, {375.0, 667.0}}"]
    for label, x, y, width in texts:
        rows.append(f"StaticText, {{{{{x}, {y}}}, {{{width}, 12}}}}, label: '{label}'")
    return "\n".join(rows)


class AimingTagsTests(unittest.TestCase):
    def test_glossary_does_not_replace_caption(self):
        self.assertEqual(measure(tree(), "en", "terms")["minSideMargin"], 4)
        with self.assertRaisesRegex(ValueError, "Cue ball"):
            measure(tree().replace("'Cue ball'", "'母球'", 1), "en", "terms")

    def test_padding_crosses_edge_or_another_tag(self):
        with self.assertRaisesRegex(ValueError, "margin=-1.30"):
            measure(tree(35.7), "en", "terms")
        with self.assertRaisesRegex(ValueError, "Aim line"):
            measure(tree(41, 220), "en", "terms")

    def test_identifier_reports_padded_capsule_only_once(self):
        padded = tree().replace("{{41, 170}, {41, 12}}, label:",
                                "{{36, 168.5}, {51, 15}}, identifier: 'aim.terms.cue', label:")
        self.assertIn("identifier:", padded)
        self.assertEqual(measure(tree(), "en", "terms"), measure(padded, "en", "terms"))
        for broken in [padded.replace("terms.cue", "cut.cue"), padded.replace("51, 15", "51, 12")]:
            with self.assertRaisesRegex(ValueError, "Unexpected caption bounds"):
                measure(broken, "en", "terms")

    def test_cut_figure_has_six_captions_but_terms_needs_eight(self):
        cut = tree().replace("'Contact'", "'X'").replace("'Aim point'", "'Y'")
        self.assertEqual(len(measure(cut, "en", "cut")["capsules"]), 6)
        with self.assertRaisesRegex(ValueError, "Contact"):
            measure(cut, "en", "terms")
