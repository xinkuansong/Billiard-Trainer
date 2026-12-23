import sys,json,os,unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
import test_workflow

class Trial(test_workflow.Scenario):
 def submit(self,command,e,**kwargs):
    path=self.root/'event.json'
    path.write_text(json.dumps(e))
    return self.cli(command,'--event',str(path),**kwargs)
 def event(self,base):
    return dict(id='change.01',task='SVC-1',author='operator',base=base,scope='WORK',
                objects=['shared'],reason='测试独立服务变更',type='service')
 def test_x04(self):
    g=self.cli('build')['generation']
    (self.raw/'shared.swift').write_text('false')
    r=self.cli('sync')
    self.assertEqual(r['pending'],['first','nested','second','shared'])
    claim=self.cli('show','first')['matches'][0]['claims'][0]
    receipt=dict(claim=claim['id'],sources=claim['sources'],scope='WORK',reviewer='audit',
                 decision='accept',input=claim['input'],base=r['generation'],id='R1')
    for change in [dict(base=g),dict(sources=['random']),dict(input='wrong')]:
        self.submit('review',dict(receipt,**change),bad=True)
    ok=self.submit('review',receipt)
    self.assertEqual(ok['pending'],['nested','second','shared'])
    self.assertEqual(self.cli('sync')['pending'],ok['pending'])
    self.assertEqual(self.submit('review',receipt)['status'],'replay')
    self.assertEqual(self.cli('show','first')['matches'][0]['claims'][0]['review_state'],'已复核')
 def test_x05_x15(self):
    self.cli('build')
    new=self.raw/'extra.swift'
    new.write_text('let unique = true')
    self.assertEqual(self.cli('sync')['changes']['new_files'],['CuePhys/extra.swift'])
    new=new.rename(new.with_name('other.swift'))
    self.assertEqual(self.cli('sync')['changes']['possible_renames'],{'CuePhys/other.swift':['CuePhys/extra.swift']})
    new.unlink()
    self.assertEqual(self.cli('sync')['changes']['deleted_files'],['CuePhys/other.swift'])
    (self.raw/'shared.swift').write_text('false')
    r=self.cli('sync')
    self.assertEqual(r['changes']['cards'],[])
    self.assertEqual(r['changes']['sources'],['CuePhys/shared.swift'])
    e=self.event(r['generation'])
    r=self.submit('sync',e)
    self.assertEqual(r['indirect'],['first','nested','second'])
    p=self.card('first',['shared'])
    p.write_text(p.read_text().replace('"schema": 2','"schema": 2, "visibility":"private"'))
    self.cli('sync',bad=True)
 def test_x06(self):
    import hashlib
    expected=hashlib.sha256(b'line\n').hexdigest()
    (self.task/'SOURCES.tsv').write_text('anchor\tpath\tlines\tline_sha256\tlocator\nRULE\tCuePhys/shared.swift\t1\t'+expected+'\tkey\n')
    p=self.card('shared',[])
    p.write_text(p.read_text().replace('CuePhys/shared.swift','@RULE'))
    f=self.raw/'shared.swift'
    for txt,mode,ref in [('line\n','stable','1'),('fix\nline\n','moved','2'),('test\nline\nline\n','ambiguous','1')]:
        f.write_text(txt)
        r=self.cli('sync')
        x=self.cli('show','shared')['matches'][0]
        self.assertEqual(x['evidence']['CuePhys/shared.swift#L'+ref]['mode'],mode)
        if mode!='stable':self.assertIn('shared',r['pending'])
 def test_x13_graph(self):
    self.card('shared',['nested'])
    self.cli('build')
    self.card('third',['shared'])
    self.card('first',[])
    (self.doc/'cards/V01/second.md').unlink()
    (self.raw/'shared.swift').write_text('false')
    change=self.cli('sync')
    self.assertEqual(change['retired'],['second'])
    self.assertEqual(change['active'],['first','nested','shared','third'])
    self.assertEqual(self.cli('impact','shared')['indirect'],['third'])
 def test_x08_x14_x16(self):
    g=self.cli('build')['generation']
    self.assertEqual(self.cli('sync')['status'],'unchanged')
    (self.raw/'shared.swift').write_text('new')
    self.cli('sync',bad=True,env=dict(os.environ,HANDBOOK_ABORT_BEFORE_PUBLISH='yes'))
    self.assertEqual(self.cli('list')['generation'],g)
    r=self.cli('sync')
    self.assertEqual(self.cli('verify')['equivalent'],True)
    (self.doc/'CURRENT.json').unlink()
    self.assertIn('shared',self.cli('find','shared')['pending'])
    restored=self.cli('reconcile')
    self.assertEqual(r['pending'],restored['pending'])
    self.assertEqual(r['generation'],restored['generation'])
    folder=self.doc/'editions'/r['generation']
    p=folder/'handbook.json'
    old=p.read_bytes()
    p.write_bytes(old+b' ')
    self.cli('find','first','--at','edition/'+r['generation'],bad=True)
    p.write_bytes(old)
    audit=self.task/'audit'/json.loads(old)['audit']/'state.json'
    audit.unlink()
    self.assertIn('audit.unavailable',self.cli('show','first')['missing'])
    self.cli('sync',bad=True)
 def test_x18(self):
    g=self.cli('sync')['generation']
    e=self.event(g)
    self.assertEqual(self.submit('sync',dict(e,type='decision'))['status'],'updated')
    self.assertEqual(self.submit('sync',dict(e,type='decision'))['status'],'replay')
    self.submit('sync',e,bad=True)
    self.submit('sync',dict(e,id='late'),bad=True)
    (self.raw/'side.swift').write_text('drift')
    def snapshot():return {p:p.read_bytes() for p in self.root.rglob('*') if p.is_file()}
    before=snapshot()
    self.cli('inspect');self.cli('sync','--preview')
    self.assertEqual(before,snapshot())
    self.assertEqual(self.cli('reconcile')['direct'],['side'])
    (self.task/'PAUSED').touch()
    before=snapshot()
    for c in ('build','sync','reconcile'):self.cli(c,bad=True)
    self.assertEqual(before,snapshot())
if __name__=='__main__':unittest.main()
