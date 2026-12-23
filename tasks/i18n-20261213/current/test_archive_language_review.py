import hashlib
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from archive_language_review import review_archive


class ArchiveTests(unittest.TestCase):
    def test_both_uuid_suffixes_legacy_frames_and_mismatched_receipts(self):
        with TemporaryDirectory() as folder:
            root = Path(folder)
            archive = root/'wave14/review-a'
            (archive/'all').mkdir(parents=True)
            tree = ("Window (Main), {{0, 0}, {390, 844}}\n"
                    "  Button, {{10, 20}, {100, 40}}, identifier: 'nickname', label: 'Edit', value: CuePhys 用户\n"
                    "  StaticText, {{10, 850}, {100, 40}}, label: '背景'\n").encode()
            digest = hashlib.sha256(tree).hexdigest()
            frames = [dict(file="old-zh-Hant.png", sha256="img", treeHash=digest)]
            (archive/'old-zh-Hant-tree.txt').write_bytes(tree)
            for i, suffix in enumerate(['tree', 'accessibility', 'tree', 'tree']):
                name = f"page-{i}-en"
                frames.append(dict(name=name, fn=f"{i}.png", method="one", sha="img"))
                frames.append(dict(name=name+'-'+suffix, fn=f"{i}.txt", method="two" if i == 3 else "one",
                                   sha=digest if i != 2 else "bad"))
                (archive/'all'/f"{i}.txt").write_bytes(tree)
            (archive/'frames.json').write_text(json.dumps(frames))
            result = root/'hits'
            stats = review_archive(root, result)
            self.assertEqual(stats['en checked'], 2)
            self.assertEqual(stats['zh-Hant checked'], 1)
            self.assertEqual(stats['no tree'], 1)
            self.assertEqual(stats['changed tree'], 1)
            for line in result.read_text().splitlines():
                row = json.loads(line)
                self.assertEqual(len(row['hits']), 1)
                self.assertIn('CuePhys 用户', row['hits'][0][2])
