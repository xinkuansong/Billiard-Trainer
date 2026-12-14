"""Keep W42's runner, preserve CLI evidence, separate diagnostic arms, and pull data before moving the trace."""
from pathlib import Path
import sys,hashlib,json
prior,stage=map(Path,sys.argv[1:])
s=(prior/'device.py').read_bytes()
assert hashlib.sha256(s).hexdigest()==json.loads((prior.parent/'run.json').read_bytes())['evidence_sha256']['device.py']
s=s.decode()
def once(a,b):
    global s
    assert s.count(a)==1
    s=s.replace(a,b)
once('timeout=170','timeout=255')
once("    if trace.exists():shutil.move(str(trace),ev/trace.name)\n","")
once("    if (ev/'device.xcresult').exists():","    if trace.exists():shutil.move(str(trace),ev/trace.name)\n    if (ev/'device.xcresult').exists():")
once("clone=work/'inspect.xcresult'","clone=work/('inspect-'+ev.parent.name+'.xcresult')")
once("    if not n: print('Waiting for device unlock',flush=True)","    if not n: print('Waiting for device unlock',flush=True)")
once('for n in range(2):','for n in range(40):')
once("    time.sleep(3)","    time.sleep(4)")
(stage/'device.py').write_text(s)
