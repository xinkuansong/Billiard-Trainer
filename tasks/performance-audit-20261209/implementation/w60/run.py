"""Use W59's isolated signing checks, network capture and receipt extraction for one W60 native session."""
from pathlib import Path
import sys,json,subprocess,shutil
h0=Path(__file__).resolve().parent
old=h0.parent/'w59'
home0=Path(sys.argv[1]).resolve()
root0=Path((home0/'run.txt').read_text().strip())
assert json.loads((root0/'run.json').read_bytes())['hold'] and 'TEST BUILD SUCCEEDED' in (root0/'evidence/build.log').read_text()
target=home0/'matched'
target.mkdir()
body=(old/'capture.py').read_text()
body=body.replace("h=Path(__file__).resolve().parent","h=Path(__file__).resolve().parent.parent/'w59'")
body=body.replace("(ev/'build.log')","(proof/'build.log')").replace("w59checks","w60checks")
body=body.replace("assert before==(home/'cached/after.txt').read_text()","assert bid not in before")
body=body.replace("args=json.loads((proof/'args.json').read_bytes())","args=json.loads((proof/'args.json').read_bytes())+['-w60Fixed']")
body=body.replace("'30s'","'36s'")
(target/'record.py').write_text(body)
exec(compile(body,str(old/'capture.py'),'exec'),{'__file__':str(h0/'run.py')})
with (target/'export.log').open('w')as log:
    for schemas in ([],['display-surface-queue','metal-gpu-intervals','metal-command-buffer-completed']):
        subprocess.run([sys.executable,'-B',old.parent/'w51/export.py',target,*schemas],stdout=log,stderr=subprocess.STDOUT,check=True)
