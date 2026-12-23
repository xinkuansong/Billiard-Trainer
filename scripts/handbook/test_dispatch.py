"""X11, real dispatch CLI against an isolated copy of the plan and queue."""
import shutil,unittest,tempfile,sys,subprocess,hashlib,json
from pathlib import Path
class TestDispatch(unittest.TestCase):
 def test_x11(self):
    tool=Path(__file__).with_name('dispatch.py').resolve()
    root=tool.parents[2]/'tasks/product-handbook'
    with tempfile.TemporaryDirectory() as tmp:
        p=Path(tmp)
        for f in ['PLAN-v2.md','QUEUE.tsv','runs/B01/1/RESULT.md','runs/S04/1/SAMPLES.md']:
            (p/f).parent.mkdir(exist_ok=True,parents=True);shutil.copy(root/f,p/f)
        (p/'CURRENT.md').write_text("未启动")
        q=p/'QUEUE-v2.tsv'
        def cli(*args,error=None):
            old=q.read_bytes() if q.exists() else b''
            r=subprocess.run([sys.executable,'-IB',str(tool),*args,'--root',tmp,'--expect',hashlib.sha256(old).hexdigest()],capture_output=True,text=True)
            if not error:self.assertEqual(r.returncode,0,r.stderr)
            else:
                self.assertNotEqual(r.returncode,0)
                self.assertIn(error,r.stderr)
                self.assertEqual(q.read_bytes() if q.exists() else b'',old)
            return r.stdout
        (p/'PAUSED').touch()
        s=json.loads(cli('preview'));self.assertTrue(s['paused'])
        self.assertIn('SAMPLES',s['legacy']['S04'])
        cli('resume',error='paused');self.assertFalse(q.exists())
        (p/'PAUSED').unlink()
        cli('resume');a=q.read_bytes();cli('resume');self.assertEqual(a,q.read_bytes())
        cli('claim','B01','--gen','2');cli('accept','B01','--gen','1',error='late generation')
        (p/'runs/B01/2').mkdir();(p/'runs/B01/2/RESULT.md').write_text("核对")
        cli('accept','B01','--gen','2')
        cli('claim','B01','--gen','2',error='already assigned')
        cli('claim','B02','--gen','2','--objects','a,b')
        cli('claim','I02','--gen','2','--objects','b,c',error='object overlap')
        cli('claim','I02','--gen','2','--output','runs/B02/2/sub',error='output overlap')
        cli('claim','S04','--gen','2',error='dependency')
        self.assertEqual(len(q.read_text().splitlines()),37)
if __name__=='__main__':unittest.main()
