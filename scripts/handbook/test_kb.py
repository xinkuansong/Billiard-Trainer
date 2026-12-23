"""Isolated regressions; no edits to the product tree."""
import copy, json, sys, tempfile, unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
import kb
def item(name,src='docs/test.md',rel=()):
    return dict(id=name,volume='V01',title=name,aliases=[],sources=[src],state='待核',
                summary='测试',body='样本',related=list(rel))
class Schema(unittest.TestCase):
    def test_contract(self):
        a=item('a')
        self.assertEqual(kb.validate([a]),[a])
        for key,v in [('schema',2),('related',['other']),('sources',['../secret']),
                      ('scope','1.0'),('visibility','private'),('state','unknown'),
                      ('body','FAKE_PRIVATE_hidden'),('title','<script>alert(1)</script>')]:
            with self.subTest(key=key), self.assertRaises(ValueError):
                kb.validate([dict(a,**{key:v})])
        with self.assertRaises(ValueError):kb.validate([a,a])
    def test_links(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);(root/'docs').mkdir();(root/'secret').touch()
            (root/'docs/b').symlink_to(root/'secret')
            with self.assertRaises(ValueError):kb.stamp('docs/b',root)
    def test_cycles(self):
        graph=[item('a','docs/a',['b']),item('b','docs/b',['a']),item('c','docs/c')]
        self.assertEqual(kb.touched(graph,{'docs/b'}),(['b'],['a']))
    def test_course_change(self):
        p=kb.ROOT/'CuePhys/Resources/Drills/positioning/drill_c042.json'
        old=json.loads(p.read_text())
        self.assertFalse(old['isPremium'])
        before=kb.digest(old)
        demo=copy.deepcopy(old)
        demo['isPremium']=True
        self.assertNotEqual(before,kb.digest(demo))
        self.assertEqual(kb.digest(json.loads(p.read_text())),before)
    def test_shared(self):
        group=[item('ProOffer','docs/offer'),item('purchase','docs/one',['ProOffer']),
               item('owned','docs/two',['ProOffer']),item('other','docs/three')]
        self.assertEqual(kb.touched(group,{'docs/offer'}),(['ProOffer'],['owned','purchase']))
    def test_retrieval(self):
        a=item('history')
        a.update(title='记录',aliases=['歷史','历史','HistoryCalendarView'])
        for text in ('记录','历史','歷史','historycalendarview','docs/test.md'):
            self.assertEqual(kb.rank([a],text)[0]['id'],'history')
if __name__=='__main__':unittest.main()
