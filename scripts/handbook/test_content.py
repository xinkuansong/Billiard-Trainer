"""Run with python3 -IB scripts/handbook/test_content.py -v. No App or index writes."""
from contextlib import contextmanager
import json
from pathlib import Path
from types import SimpleNamespace
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import content
import kb

ROOT = Path(__file__).resolve().parents[2]
PILOT = 'plan_beginner'
PLAN = 'plan_positioning2'
SNAKE = 'drill_c042'
COURSE = content.R + '/Drills/positioning/drill_c042.json'


@contextmanager
def isolated(name, data):
    # Only redirect the specified file to a real private copy. Exercise parsing,
    # validation, fingerprinting and retrieval with unmodified application data.
    original_file, original_locate = content._file, kb.locate
    with tempfile.TemporaryDirectory() as directory:
        target = Path(directory) / Path(name).name
        target.write_bytes(data)

        def file(root, relative):
            source = original_file(root, relative)
            return target if source == ROOT / name else source

        def locate(ref, root=None):
            source, start, end = original_locate(ref, root)
            return (target if source == ROOT / name else source), start, end

        with patch.object(content, '_file', file), patch.object(kb, 'locate', locate):
            yield


def trial():
    result = kb.trial(['content','engineering'])
    result['generation'] = 'isolated-' + result['inputs'][:12]
    return result


def query(data, cmd, key):
    return kb.seek(data, SimpleNamespace(command=cmd, args=[key], at='WORK', cursor=None, limit=5))


def claims(card):
    return {c['key']: c for c in card['claims']}


class ContentTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.data = trial()
        cls.cards = kb.table(cls.data['items'])
        print('WORK', cls.data['inputs'], 'missing', cls.data['missing'])
        print(cls.cards['content.coverage']['summary'])

    def test_registered_sources_and_routes(self):
        self.assertEqual(self.data['missing'], [])
        self.assertEqual(self.cards['content.coverage']['state'], '已核')
        self.assertTrue(all(value != 'missing' for value in self.data['hashes'].values()))
        for base in (PILOT, PLAN):
            for language in ('en', 'zh-Hant'):
                prefix = 'CuePlan' if base == PILOT else 'CuePlan-' + base
                path = f'{content.LANG}/{prefix}-{language}.json'
                self.assertIn(path, self.cards[base]['sources'])
                text = json.loads((ROOT / path).read_bytes())['strings']['nameZh']
                self.assertIn(text, [self.cards[base]['title'], *self.cards[base]['aliases']])
                print(base, language, path, text)
        self.assertIn('theory.t01', self.cards['theory.quickRef']['related'])
        self.assertEqual({k for k in self.cards if k.startswith('theory.')},
                         {'theory.' + t for t in ['flow', 'quickRef', *(f't{i:02}' for i in range(1, 11))]})
        required = {'grid', 'two', 'three', 'kball', 'defense.trajectory', 'defense.free',
                    'bank', 'kick', 'spatial.jump', 'spatial.masse', *(f'multi.{n}' for n in (4, 5, 6, 9, 15))}
        self.assertEqual({k for k in self.cards if k.startswith('bank.')}, {'bank.' + k for k in required})
        self.assertTrue({'bank.two', 'bank.three', 'bank.kball'} <= set(
            query(self.data, 'impact', 'bank.grid')['indirect']))

    def test_c042_boundaries(self):
        snake = query(self.data, 'show', SNAKE)['matches'][0]
        facts = claims(snake)
        self.assertEqual(snake['state'], '已核')
        self.assertIn('isPremium=false', facts['resource']['value'])
        self.assertIn('isPremium=true', claims(self.cards[PLAN])['resource']['value'])
        self.assertIn('snakePractice', facts['practice']['value'])
        self.assertEqual(facts['rightsDecision']['kind'], '决定')
        self.assertIn(content.SNAKE_DECISION, facts['rightsDecision']['sources'])
        self.assertIn('已废止', facts['rightsDecision']['value'])
        self.assertIn('需要 Pro', facts['practice']['value'])
        self.assertEqual(self.cards['guide.V04']['state'], '待核')
        self.assertEqual(claims(self.cards['guide.V04'])['V04.access']['kind'], '决定')
        self.assertIn('T02', facts['checks']['value'])
        self.assertIn('T08', facts['checks']['value'])
        expected = [f'{content.R}/Plans/{PLAN}.json#L{n}' for n in (711, 767, 842)]
        self.assertEqual(facts['planRefs']['sources'], expected)
        self.assertEqual(self.cards[PLAN]['related'].count(SNAKE), 1)
        self.assertEqual(snake['related'].count(PLAN), 1)
        self.assertIn(PLAN, query(self.data, 'impact', SNAKE)['indirect'])
        self.assertEqual(len([s for s in snake['sources'] if s.startswith(content.SEQ + '/')]), 2)
        self.assertEqual(len([s for s in snake['sources'] if s.endswith('.heic')]), 15)
        print('c042', facts['planRefs']['value'], facts['formations']['value'])

    def test_x14_broken_translation(self):
        path = f'{content.LANG}/CuePlan-zh-Hant.json'
        with isolated(path, b'{"truncated":'):
            data = trial()
            card = query(data, 'show', PILOT)['matches'][0]
            self.assertEqual(card['state'], '待核')
            self.assertNotIn(path, card['sources'])
            self.assertIn(f'{content.LANG}/CuePlan-en.json', card['sources'])
            self.assertIn(path, kb.table(data['items'])['content.coverage']['body'])
            unchanged = query(data, 'show', SNAKE)['matches'][0]
            self.assertEqual(claims(unchanged)['resource']['input'], claims(self.cards[SNAKE])['resource']['input'])
            impact = query(data, 'impact', SNAKE)
            self.assertIn('content.coverage', impact['missing'])
            self.assertFalse(impact['complete'])
            print('X14', path, card['summary'], impact['missing'], 'complete', impact['complete'])

    def test_x02_isolated_rights(self):
        original = (ROOT / COURSE).read_bytes()
        changed = original.replace(b'"isPremium": false', b'"isPremium": true')
        self.assertNotEqual(original, changed)
        before = claims(self.cards[SNAKE])
        with isolated(COURSE, changed):
            data = trial()
            item = query(data, 'show', SNAKE)['matches'][0]
            self.assertEqual(item['state'], '冲突')
            after = claims(item)
            self.assertEqual(after['rightsDecision']['kind'], '冲突')
            self.assertIn('isPremium=true', after['resource']['value'])
            self.assertNotEqual(after['resource']['input'], before['resource']['input'])
            for fact in ('practice', 'detail', 'planRefs', 'planAccess'):
                self.assertEqual(before[fact]['input'], after[fact]['input'])
            print('X02', before['resource']['value'], '→', after['resource']['value'], 'unchanged practice, planRefs, detail, planAccess')
        self.assertEqual((ROOT / COURSE).read_bytes(), original)
        self.assertIn('isPremium=false', before['resource']['value'])

    def test_c042_evidence_drift(self):
        cases = [
            (f'{content.R}/Plans/{PLAN}.json', '"isPremium": true', '"isPremium": false', 'rightsDecision', '冲突'),
            (content.SNAKE_DECISION.split('#')[0], 'isPremium=false', 'isPremium=true', 'rightsDecision', '待核'),
            (content.HOME, '.snakePractice, .positionPlaySolver', '.positionPlaySolver', 'practice', '待核'),
            (content.MAIN, 'route.requiresPremium &&', 'false &&', 'practice', '待核'),
            (content.DETAIL, 'return drill.isPremium &&', 'return false &&', 'detail', '待核'),
            (content.SCHEDULE.split('#')[0], 'try access.require(plan.isPremium)', '', 'planAccess', '待核'),
        ]
        for path, old, new, key, expected in cases:
            with self.subTest(path=path):
                source = (ROOT / path).read_text()
                self.assertIn(old, source)
                with isolated(path, source.replace(old, new).encode()):
                    item = kb.table(content._training(ROOT, [], []))[SNAKE]
                    self.assertEqual(item['state'], expected)
                    self.assertEqual(claims(item)[key]['kind'], expected)

    def test_additional_plan_ref_surfaces(self):
        path = f'{content.R}/Plans/{PILOT}.json'
        source = (ROOT / path).read_bytes()
        replacement = source.replace(b'"drillId": "drill_c012"', b'"drillId": "drill_c042"', 1)
        self.assertNotEqual(source, replacement)
        with isolated(path, replacement):
            errors = []
            items = kb.table(content._training(ROOT, [], errors))
            self.assertIn(SNAKE, items[PILOT]['related'])
            self.assertIn(PILOT, items[SNAKE]['related'])
            self.assertEqual(len(claims(items[SNAKE])['planRefs']['sources']), 4)
            self.assertTrue(any(e[0] == SNAKE and '变化' in e[2] for e in errors))
            print('added reference', claims(items[SNAKE])['planRefs']['sources'])

    def test_bad_packet_digest_and_board(self):
        path = f'{content.LANG}/CuePlan-{PLAN}-en.json'
        with isolated(path, (ROOT / path).read_bytes() + b' '):
            errors = []
            item = kb.table(content._training(ROOT, [], errors))[PLAN]
            self.assertTrue(any(e[0] == PLAN and e[1] == path for e in errors))
            self.assertNotIn(path, item['sources'])
        name = next(s for s in self.cards[SNAKE]['sources'] if '/DrillBoards/' in s)
        with isolated(name, b'{}'):
            issues = []
            content._sequences(ROOT, issues)
            self.assertTrue(any(e[0] == SNAKE for e in issues))


if __name__ == '__main__':
    unittest.main()
