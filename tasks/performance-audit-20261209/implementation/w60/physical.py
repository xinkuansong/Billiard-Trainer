"""One hardware pan only for a viable branch. Same W59 driver, application ID and wake hook updated."""
from pathlib import Path
import sys,subprocess,json
here=Path(__file__).resolve().parent
old=here.parent/'w59'
t=Path(sys.argv[1]).resolve()
branch=sys.argv[3]
assert branch in ('baseline','cached') and (here/'observed.json').exists()
d=t/branch
driver=(old/'collect.py').read_text().replace('W59','W60').replace('w59','w60')
driver=driver.replace("shutil.copy2(__file__,ev/'collect.py')","(ev/'collect.py').write_text(driver)")
exec(compile(driver,str(old/'collect.py'),'exec'),dict(__file__=str(here/'physical.py'),driver=driver))
with (d/'export.log').open('w')as log:
    subprocess.run([sys.executable,'-B',old/'export.py',d],check=True,stdout=log,stderr=subprocess.STDOUT)
sys.argv=[sys.argv[0],str(d/'timing')]
body=(old/'join.py').read_text().replace('w59checks','w60checks')
with (d/'join.log').open('w')as log:
    subprocess.run([sys.executable,'-B','-c',"__file__="+repr(str(old/'join.py'))+"\n"+body,sys.argv[1]],check=True,stdout=log,stderr=subprocess.STDOUT)
