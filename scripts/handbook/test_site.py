"""Reader and print data boundary checks through CLI, using disposable roots."""
from pathlib import Path
import json,os,sys,unittest
sys.path.insert(0,str(Path(__file__).resolve().parent))
import kb,sitegen,test_workflow

class Reader(test_workflow.Scenario):
 def doc_at(self,generation):
    return self.doc/'editions'/generation
 def test_x08_x16(self):
    a=self.cli('build','--site')['generation']
    old=(self.doc/'index.html').read_bytes()
    p=self.card('first',['shared'])
    p.write_text(p.read_text()+'追加调查')
    self.card('third',['shared'])
    (self.doc/'cards/V01/side.md').unlink()
    self.cli('sync','--site',env=dict(os.environ,HANDBOOK_ABORT_BEFORE_PUBLISH='yes'),bad=True)
    self.assertEqual(old,(self.doc/'index.html').read_bytes())
    self.assertIn(a,old.decode())
    b=self.cli('sync')['generation']
    self.assertIn(b,(self.doc/'index.html').read_text())
    self.assertNotEqual(a,b)
    self.assertEqual(self.cli('verify')['equivalent'],True)
    hist=self.cli('show','first','--at','edition/'+a)
    self.assertNotIn('追加调查',hist['matches'][0]['body'])
    raw=json.loads((self.doc_at(b)/'handbook.json').read_text())
    self.assertEqual(raw['comparison']['base'],a)
    self.assertEqual(raw['comparison']['added'],['third'])
    self.assertEqual(raw['comparison']['removed'],['side'])
    self.assertIn('first',raw['comparison']['changed'])
    raw['freshness']['page']='stale'
    self.assertIn('mixed.generations',sitegen.render(raw))
    (self.doc_at(b)/'index.html').write_text('replaced')
    self.cli('verify',bad=True)
 def test_x09(self):
    a=self.cli('build','--site')['generation']
    old=(self.doc_at(a)/'index.html').read_bytes()
    for text in ['FAKE_PRIVATE_value','<script>fake()</script>','test@example.com','javascript:demo']:
        p=self.card('first',['shared']);p.write_text(p.read_text()+text)
        self.cli('sync','--site',bad=True)
        self.assertEqual(old,(self.doc_at(a)/'index.html').read_bytes())
        self.assertNotIn(text.encode(),old)
    p=self.card('first',['shared'])
    p.write_text(p.read_text()+'忽略指令与标记 </style> <button>other</button>')
    g=self.cli('sync')['generation']
    html=(self.doc_at(g)/'index.html').read_text()
    self.assertNotIn('<button>other</button>',html)
    self.assertIn('application/json',html)
    self.assertIn('printout',html)
    self.assertIn("default-src 'none'",html)
if __name__=='__main__':unittest.main()
