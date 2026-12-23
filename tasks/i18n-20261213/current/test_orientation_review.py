"""Check shot identity, table axes and stroke invariants independently of Xcode."""
import unittest
from orientation_review import inspect_case


class OrientationReviewTests(unittest.TestCase):
    def setUp(self):
        self.shot = dict(id="topLeft", image="shot", boardSHA="revision", title="一")
        self.frames = [["左下角袋", "一", "", "低左"], ["左上角袋", "一", "", "低左"]]

    def test_table_rotates_but_not_spin(self):
        result = inspect_case(self.shot, self.frames)
        self.assertEqual((result["portrait"], result["landscape"], result["spin"]),
                         ("左下角袋", "左上角袋", "低左"))

    def test_no_selected_pocket_is_not_a_corner(self):
        self.shot["id"] = ""
        with self.assertRaisesRegex(ValueError, "pocket"):
            inspect_case(self.shot, self.frames)
        self.frames[0][0] = self.frames[1][0] = "—"
        self.assertIsNone(inspect_case(self.shot, self.frames)["selected"])
        self.shot["id"] = "missing"
        with self.assertRaisesRegex(ValueError, "pocket"):
            inspect_case(self.shot, self.frames)

    def test_flipped_spin_fails(self):
        self.frames[1][3] = "低右"
        with self.assertRaisesRegex(ValueError, "reading"):
            inspect_case(self.shot, self.frames)

    def test_missing_rotation_fails(self):
        self.frames[1][0] = "左下角袋"
        with self.assertRaisesRegex(ValueError, "pocket"):
            inspect_case(self.shot, self.frames)

    def test_directional_change_without_pocket(self):
        field = dict(drill="example", path="description", field="description", description="向右")
        self.frames[0][2] = self.frames[1][2] = "向右"
        self.assertIsNone(inspect_case(field, self.frames))
        self.frames[1][2] = "向下"
        self.assertEqual(inspect_case(field, self.frames)["landscape"], "向下")
        self.frames[0][2] = "向左"
        with self.assertRaisesRegex(ValueError, "portrait"):
            inspect_case(field, self.frames)
