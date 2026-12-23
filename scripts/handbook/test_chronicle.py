"""Only offline source checks, without regenerating or publishing the handbook."""
from collections import Counter
import json
from pathlib import Path
import re
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import chronicle
import contract
import inventory
import kb
import reader


class History(unittest.TestCase):
    def test_repeated_numbers_and_limits(self):
        with tempfile.TemporaryDirectory(prefix="history-") as temp:
            root = Path(temp).resolve()
            (root / "tasks/archive").mkdir(parents=True)
            (root / "tasks/IMPLEMENTATION-LOG.md").write_text(
                "## DR-011\n- **任务**：旧格式题名\n" +
                "## DR-011 续记\n" * 11 +
                "FL-012 / DR-011 补充：此处正文不导入\n"
                "## ADR-013 另一套编号\n~~~md\n## FL-013 示例\n~~~\n")
            (root / "tasks/archive/FAILURE-LOG-2025.md").write_text("## FL-012 补记\n")
            cards = list(chronicle.entries(root))
            contract.check(cards, lambda ref: kb.locate(ref, root))
            claims = [c for card in cards for c in card["claims"]]
            self.assertEqual(len(claims), 14)
            self.assertEqual(len(set(c["sources"][0] for c in claims)), 14)
            self.assertTrue(all(1 <= len(card["claims"]) <= 10 for card in cards))
            self.assertTrue(any("旧格式题名" in c["value"] and c["sources"][0].endswith("#L1-L2")
                                for c in claims))
            self.assertTrue(any(c["exceptions"] for c in claims))
            self.assertNotIn("此处正文", json.dumps(cards, ensure_ascii=False))
            self.assertTrue(reader.rank(cards, "FL-012"))

    def test_unsafe_lines_and_undeclared_files(self):
        with tempfile.TemporaryDirectory(prefix="history-") as temp:
            root = Path(temp).resolve()
            (root / "tasks/archive").mkdir(parents=True)
            (root / "tasks/archive/secret.md").write_text("## DR-099 非白名单\n")
            log = root / "tasks/FAILURE-LOG.md"
            log.write_text("## FL-001 FAKE_PRIVATE_EXAMPLE\n## FL-002\n"
                           "- **任务**：token=example\nFL-003补记：fake@example.invalid\n"
                           "## FL-004 正常标题\n")
            gaps = []
            rows = list(chronicle.scan(root, gaps))
            self.assertEqual([row[0][0] for row in rows], ["FL-002", "FL-004"])
            self.assertEqual(rows[0][-1], "tasks/FAILURE-LOG.md#L2")
            self.assertEqual(sum(g[2] == "受限行" for g in gaps), 2)
            data = json.dumps(list(chronicle.entries(root)))
            self.assertNotRegex(data, "FAKE_PRIVATE|example|DR-099")
            (root / "tasks/archive/PROGRESS-old.md").symlink_to(log)
            with self.assertRaises(ValueError):
                list(chronicle.entries(root))

    def test_repository_contract_evidence_and_coverage(self):
        gaps = []
        rows = list(chronicle.scan(kb.ROOT, gaps))
        cards = list(chronicle.entries(kb.ROOT))
        self.assertEqual(len(set(x["id"] for x in cards)), len(cards))
        kb.validate(cards)
        contract.check(cards, kb.locate)
        self.assertFalse(any(n == 0 for _, n, _ in gaps))
        self.assertTrue(all(x["id"].startswith("archive.") and x["state"] == "待核"
                            and x["volume"] in {"V01", "V11"} and 1 <= len(x["claims"]) <= 10
                            for x in cards))
        refs = [c["sources"][0] for x in cards for c in x["claims"] if c["kind"] == "索引"]
        self.assertCountEqual(refs, (row[-1] for row in rows))
        self.assertEqual(len(refs), len(set(refs)))
        hashes, _ = kb.fingerprint(refs)
        self.assertNotIn("missing", hashes.values())
        codes = Counter(k for row in rows for k in row[0])
        aliases = {s.removeprefix("编号 ") for card in cards for s in card["aliases"]}
        self.assertEqual(set(codes), aliases)
        for prefix, last in (("DR", 507), ("FL", 428)):
            self.assertFalse({f"{prefix}-{n:03d}" for n in range(1, last+1)} - aliases)
        for key in ("DR-504", "FL-428", "FL-054"):
            self.assertGreaterEqual(codes[key], 3)
        by_file = {name: path.read_text().splitlines() for path, name, _ in chronicle.sources(kb.ROOT)}
        for labels, _, _, _, ref in rows:
            name, lines = ref.split("#L")
            n = int(lines.split("-")[0])
            self.assertTrue(all(key in by_file[name][n-1] for key in labels))
        # Compare independent Markdown heading locations, not a fixed count.
        referenced = {re.sub(r"-L\d+$", "", ref) for ref in refs}
        excluded = {f"{name}#L{n}" for name, n, _ in gaps}
        self.assertFalse(referenced & excluded)
        headings = {f"{name}#L{n}" for name, lines in by_file.items()
                    for n, line in enumerate(lines, 1)
                    if re.match(r"^#{1,6}\s+.*(?<![A-Za-z0-9_])(?:DR|FL)-[0-9]{3}", line)}
        self.assertFalse(headings - referenced - excluded)
        topics = list(inventory.decision_entries(kb.ROOT))
        for key in ("DR-507", "DR-504", "DR-490"):
            first = reader.rank(cards + topics, key)[0]
            self.assertTrue(first["id"].startswith("inventory.decision."))
        print("I08", len(cards), "cards", len(rows), "references", len(headings), "headings",
              len(codes), "distinct codes", len(gaps), "exclusions")
        print("types", dict(Counter(row[2] for row in rows)))
        print("volumes", dict(Counter(card["volume"] for card in cards)))
        print("occurrences", {k: codes[k] for k in ("DR-507", "DR-504", "FL-428", "FL-054")})


if __name__ == "__main__":
    unittest.main()
