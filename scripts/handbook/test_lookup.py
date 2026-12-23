import json,sys,unittest,subprocess
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
import test_workflow

class Recovery(test_workflow.Scenario):
 def test_x03_move(self):
    g=self.cli('build')['generation']
    p=self.card('shared',[])
    p.write_text(p.read_text().replace('"title": "shared"','"title": "新版名称"'))
    (self.doc/'CURRENT.json').unlink()
    for text in ['原名shared','新版名称']:
        r=self.cli('find',text)
        self.assertEqual(r['matches'][0]['title'],'新版名称')
        self.assertIn('index.unavailable',r['missing'])
    self.assertEqual(self.cli('find','missing-777')['matches'],[])
    self.assertEqual(self.cli('show','shared','--at','edition/'+g)['matches'][0]['title'],'shared')
 def test_offline_target(self):
    self.card('host',['engineering.account'])
    record=self.cli('show','host')
    self.assertIn('unavailable-link:engineering.account',record['missing'])
    self.assertEqual(record['matches'][0]['unavailable_links'],['engineering.account'])
    self.card('host',['misspelled.same_provider'])
    self.cli('show','host',bad=True)
 def test_x17(self):
    for obj in ['first','second']:
        p=self.card(obj,['shared'])
        p.write_text(p.read_text().replace('"title": "'+obj+'"','"title": "同名条目"'))
    self.assertEqual(self.cli('find','同名条目')['total'],2)
    cmd=[sys.executable,'-IB',str(Path(__file__).with_name('kb.py')),'find','同名条目','--root',str(self.root),'--providers','engineering','--json']
    r=json.loads(subprocess.check_output(cmd))
    self.assertTrue(r['missing'])
    self.assertNotIn('已核',str(r['matches']))
    (self.task/'QUESTIONS.tsv').write_text('trap123')
    p=self.card('trap',[])
    p.write_text(p.read_text().replace('CuePhys/trap.swift','tasks/product-handbook/QUESTIONS.tsv'))
    self.cli('find','trap123',bad=True)
if __name__=='__main__':unittest.main()
