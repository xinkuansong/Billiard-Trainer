import unittest
from collections import Counter

from review_workload import LESSON, interval, inventory


class WorkloadTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.units, cls.packs, cls.lessons, cls.exclusions = inventory()

    def test_visible_content_and_shared_pictures(self):
        self.assertEqual(self.exclusions, [dict(id="drill_c022", path="sets/perFormation/*/doseNote", han=38, count=2)])
        for lang in ("en", "zh-Hant"):
            units = [u for u in self.units if u["lang"] == lang]
            self.assertEqual([sum(u[k] for u in units) for k in ("han", "fields", "sections", "pictures")],
                             [108837, 3988, 998, 704])
            self.assertEqual(len({(u["id"], path) for u in units for path in u["paths"]}), 3988)
            self.assertEqual(len({img for u in units for img in u["images"]}), 704)
            self.assertEqual([(u["unit"], u["fields"], u["han"], u["pictures"]) for u in units if u["pack"] == "C09"],
                             [("共用", 6, 234, 0), ("manual01", 57, 1745, 15), ("manual02", 57, 1740, 15)])
            self.assertEqual([(u["fields"], u["han"]) for u in units if u["unit"] == LESSON], [(2, 16)])

    def test_plan_and_references_both_required(self):
        for lang in ("en", "zh-Hant"):
            active = {p["pack"] for p in self.packs if p["pilot"] and p["lang"] == lang}
            def ready(packs):
                return {l["id"] for l in self.lessons if set(l["packs"]) <= packs}
            self.assertEqual(active, {f"C{i:02d}" for i in range(49)})
            self.assertEqual(len(ready(active)), 129)
            # Keep the original partial-enrollment scenario as a regression fixture.
            active = {"C00", "C09", "C44"}
            self.assertEqual(ready(active), {LESSON})
            self.assertFalse(ready(active - {"C44"}))
            self.assertFalse(ready(active - {"C00"}))
            self.assertEqual(len(ready(active | {"C01"})), 4)
            self.assertEqual(len(ready(active | {"C02"})), 5)
            self.assertEqual(len(ready(active | {"C01", "C02"})), 9)
            self.assertEqual(Counter(len(set(l["packs"]) - active) for l in self.lessons),
                             {0: 1, 1: 7, 2: 2, 3: 46, 4: 71, 5: 2})

    def test_checkpoints_require_one_verified_case(self):
        prefix = "Test Case '-[CuePhysUITests.CueLanguageUITests testSample]' "
        a = "    t =  1.01s Added attachment named 'one'\n"
        b = "    t =  2.12s Added attachment named 'two'\n"
        def case(body):
            return prefix + "started.\n" + body + prefix + "passed (2.500 seconds).\n"
        def read(log, seconds=2.5):
            return interval(log, "testSample", "one", "two", seconds)
        self.assertEqual(read(case(a + b)), (1.01, 2.12))
        for body in (a, b + a, a + a + b, a + b.replace("2.12", "2.51"), a + b.replace("two", "two-tree")):
            with self.assertRaises(ValueError):
                read(case(body))
        with self.assertRaises(ValueError):
            read(case(a + b), 2.55)
        with self.assertRaises(ValueError):
            read(case(a) + case(b))
        with self.assertRaises(ValueError):
            read(case(a + b) * 2)
