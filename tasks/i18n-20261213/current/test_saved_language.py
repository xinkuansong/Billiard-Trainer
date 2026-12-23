from hashlib import sha256
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from check_saved_language import check, foreground

TREE = """
Window (Main), 0x0, {{0.0, 0.0}, {393.0, 852.0}}
  ScrollView, 0x1, {{0.0, 0.0}, {393.0, 770.0}}
    StaticText, 0x2, {{30.0, 124.0}, {100.0, 22.0}}, label: 'Stop Shots'
  ScrollView, 0x3, {{0.0, 62.0}, {393.0, 720.0}}
    StaticText, 0x4, {{30.0, 300.0}, {100.0, 22.0}}, label: 'Stop Shots'
    StaticText, 0x5, {{30.0, 342.0}, {100.0, 22.0}}, label: '1. 慢 slow'
"""


class SavedLanguageTests(unittest.TestCase):
    def test_background_cannot_satisfy_foreground(self):
        foreground(TREE, 'results-en', ['Stop Shots', '1. 慢 slow'])
        for tree in (TREE.replace('300.0', '40.0'), TREE.replace('300.0', '775.0'),
                     TREE.replace('Stop Shots', '定杆停点').replace('定杆停点', 'Stop Shots', 1)):
            with self.assertRaisesRegex(ValueError, 'missing'):
                foreground(tree, 'results-en', ['Stop Shots'])

    def test_official_leak_fails_even_beside_correct_copy(self):
        with self.assertRaisesRegex(ValueError, 'mixed=.*定杆停点'):
            foreground(TREE.replace('1. 慢 slow', '定杆停点'), 'results-en', ['Stop Shots'])

    def test_wrong_method_and_modified_screenshot_are_rejected(self):
        with TemporaryDirectory() as tmp:
            folder = Path(tmp)
            (folder / 'all').mkdir()
            data = {'shot.png': b'\x89PNG\r\n\x1a\n', 'shot-tree.txt': TREE.encode()}
            rows = []
            for name, content in data.items():
                (folder / 'all' / name).write_bytes(content)
                rows.append(dict(method='CuePhysUITests/CueLanguageUITests/testSaved',
                                 name=Path(name).stem, fn=name, sha=sha256(content).hexdigest()))
            check(folder, 'testSaved', 'shot', ['Stop Shots'], rows)
            with self.assertRaises(ValueError):
                check(folder, 'testOther', 'shot', ['Stop Shots'], rows)
            (folder / 'all' / 'shot.png').write_bytes(b'changed')
            with self.assertRaisesRegex(ValueError, 'digest'):
                check(folder, 'testSaved', 'shot', ['Stop Shots'], rows)
