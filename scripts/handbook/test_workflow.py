"""Cross-generation checks through the offline user entry point."""
import json, hashlib, unittest, subprocess, sys, tempfile, os
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from contract import digest

class Scenario(unittest.TestCase):
 def setUp(self):
    tmp=tempfile.TemporaryDirectory()
    self.addCleanup(tmp.cleanup)
    self.root=Path(tmp.name)
    self.doc=self.root/'docs/handbook'
    self.task=self.root/'tasks/product-handbook'
    self.task.mkdir(parents=True)
    (self.task/'SOURCES.tsv').write_text('anchor\tpath\tlines\tline_sha256\n')
    (self.doc/'cards/V01').mkdir(parents=True)
    self.raw=self.root/'CuePhys'
    self.raw.mkdir()
    for name,deps in [('shared',[]),('first',['shared']),('second',['shared']),('nested',['first']),('side',[])]:
        self.card(name,deps)
    self.card('side',['shared'],'see_also')
 def card(self,name,deps,kind='depends_on'):
    f=self.raw/(name+'.swift')
    if not f.exists():f.write_text('let feature = true\n')
    s='CuePhys/'+name+'.swift'
    row=dict(id=name,schema=2,volume='V01',title=name,aliases=['原名'+name,'Alias'+name],state='待核',
        summary='测试开关',sources=[s],related=deps,relations=[{'type':kind,'evidence':s,'to':x} for x in deps],
        claims=[dict(key='flag',value='开关',sources=[s])])
    p=self.doc/'cards/V01'/(name+'.md')
    p.write_text('# '+name+'\n\n'+'~~~json\n'+json.dumps(row)+'\n~~~\n\n行为\n')
    p.write_text(p.read_text().replace('~~~',chr(96)*3))
    return p
 def cli(self,*args,bad=False,env=None):
    cmd=[sys.executable,'-IB',str(Path(__file__).with_name('kb.py')),*args,'--root',str(self.root),'--providers','','--json']
    proc=subprocess.run(cmd,env=env,capture_output=True,text=True)
    if bad:
        self.assertNotEqual(proc.returncode,0,args);self.assertNotIn('FAKE_PRIVATE_',proc.stdout+proc.stderr)
        return
    self.assertEqual(proc.returncode,0,(args,proc.stderr,proc.stdout[:300]))
    return json.loads(proc.stdout)
 def test_x13_lookup(self):
    for k in ['shared','Aliasshared','CuePhys/shared.swift']:
        r=self.cli('impact',k)
        self.assertEqual(r['direct'],['shared'])
        self.assertEqual(r['indirect'],['first','nested','second'])
    self.card('shared',['nested'])
    self.assertEqual(self.cli('impact','shared')['indirect'],['first','nested','second'])
    for q in ['原名shared','Ａｌｉａｓshared','CuePhys/shared.swift']:
        self.assertEqual(self.cli('find',q)['matches'][0]['id'],'shared')
 def test_x14_missing(self):
    r=self.cli('show','shared')
    self.assertIn('index.unavailable',r['missing'])
    self.assertEqual(r['matches'][0]['state'],'过期')
    self.assertFalse((self.doc/'CURRENT.json').exists())
 def test_x09_paths(self):
    p=self.card('bad',[])
    orig=p.read_text()
    for change in ['FAKE_PRIVATE_marker','<script>alert(1)</script>','javascript:evil']:
        p.write_text(orig+change);self.cli('find','bad',bad=True)
    for dest in ['../other','tasks/product-handbook/ACCEPTANCE-v2.md','docs/handbook/editions/SECRET.md','scripts/handbook/test.py']:
        p.write_text(orig.replace('CuePhys/bad.swift',dest));self.cli('list',bad=True)
    p.write_text(orig)
    f=self.raw/'bad.swift';f.unlink();f.symlink_to(self.raw/'first.swift')
    self.cli('list',bad=True)
if __name__=='__main__':unittest.main()
