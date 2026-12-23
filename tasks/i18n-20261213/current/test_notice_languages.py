"""Keep raw practice event announcements paired with the on-screen presentation."""
from pathlib import Path
import re
import unittest


FEATURES = Path(__file__).resolve().parents[3] / 'CuePhys/Features'


class NoticeLanguageTests(unittest.TestCase):
    def test_practice_operations_use_the_same_projection_as_the_notice(self):
        checked = set()
        for path in FEATURES.glob('*Practice/*View.swift'):
            body = path.read_text()
            if 'operationNotices.show(' not in body:
                continue
            with self.subTest(page=path.stem):
                visible = re.findall(r'language\.(\w+Message)\(notice\.text\)', body)
                spoken = re.findall(r'operationNotices\.show\(event\.text,[^)]*localize:\s*language\.(\w+)\)', body)
                self.assertEqual(len(visible), 1)
                self.assertEqual(visible, spoken)
                checked.add(path.parent.name.removesuffix('Practice'))
        self.assertEqual(checked, {'TwoBall', 'ThreeBall', 'Defense', 'Accuracy',
                                   'Separation', 'Bank', 'Kick', 'KBall'})

    def test_quizzes_use_current_language_without_replacing_event_identity(self):
        spatial = (FEATURES / 'SpatialQuiz/SpatialQuizView.swift').read_text()
        self.assertRegex(spatial, r'notices\.show\(shot\.outcome\.text,[^)]*localize:\s*language\.spatialQuizMessage\)')
        self.assertIn('language.spatialQuizMessage(notice.text)', spatial)
        aim = (FEATURES / 'AngleTraining/Views/AimPointSceneTrainingView.swift').read_text()
        self.assertRegex(aim, r'resultNotices\.show\(score\.resultMessage\(in: \.simplified\),[^)]*'
                              r'localize:\s*\{ _ in score\.resultMessage\(in: layoutLanguage\)')
        self.assertIn('text: score.resultMessage(in: layoutLanguage)', aim)
