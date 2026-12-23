import json,unittest,sys,subprocess
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from contract import approved,digest
source="CuePhys/Resources/Drills/positioning/drill_c042.json#L15"
detail="CuePhys/Features/DrillLibrary/Views/DrillDetailView.swift#L76-L79"
def sample(k="course",**kw):
    fields=dict(id=k,volume="V04",title="课程",summary="样本",state="待核",sources=[source],claims=[
        dict(key='field',sources=[source],value='单课免费',conditions='isPremium=false',exceptions=['计划独立']),
        dict(key='extension',sources=[detail],value='同名专项也免费',conditions='仅有详情页条件')])
    return {**fields,**kw}
class Contract(unittest.TestCase):
 def cli(self,items,ok=False):
    r=subprocess.run([sys.executable,'-IB',str(Path(__file__).with_name('contract.py'))],input=json.dumps(items),text=True,capture_output=True)
    self.assertEqual(r.returncode==0,ok,r.stderr)
 def test_x01(self):
    self.cli([sample()],True)
    self.cli([sample(),sample()])
    self.cli([sample(schema=45)])
    self.cli([sample(sources=['../foo'])])
    self.cli([sample(visibility='restricted')])
    self.cli([sample(related=['ghost'])])
    self.cli([sample(k,relations=[dict(to=z,type='supersedes',evidence=source)]) for k,z in [('a','b'),('b','a')]])
 def test_x12(self):
    facts=sample()['claims']
    for c in facts:c.update(id='course/'+c['key'],input=digest(c))
    c=facts[0]
    r=dict(claim=c['id'],scope='WORK',reviewer='independent',input=c['input'],decision='accept',sources=[source])
    self.assertTrue(approved(c,r))
    self.assertFalse(approved(facts[1],r))
    self.assertFalse(approved(c,{**r,'input':'other'}))
    self.assertFalse(approved(c,{**r,'decision':'reject'}))
    self.assertFalse(approved(c,{**r,'scope':'old'}))
if __name__=='__main__':unittest.main()
