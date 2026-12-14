"""Use W39 chains & W40 XML handling. Native gesture count is observed, never fixed to the scripted six."""
import json,sys,subprocess
from pathlib import Path
home=Path(__file__).resolve().parent
stage=Path(sys.argv[1])
ev=Path((stage/'run.txt').read_text().strip())/'evidence'
out=home/stage.name
out.mkdir(exist_ok=True)
prev=home.parent/'w39'
data=json.loads((ev/'T1/motion.json').read_text())['events']
def events(k):return [e for e in data if e['k']==k]
assert [r['state'] for r in events('pan41')]==[1]+[2]*(len(events('pan41'))-2)+[3]
assert len(events('pan41'))==len(events('return41')) and len(events('down41'))==len(events('release'))==1
setup=[x for x in events('span') if x['name']=='nudgeP01TableFreeAim' and x['end']<events('arm')[0]['t']]
assert len(setup)==2 and len(events('arm'))==1 and not any(r['t']<events('pan41')[0]['t'] for r in events('input'))
if '--join-only' not in sys.argv:
    source=prev/'onset.py'
    code=source.read_text().replace("home=Path(__file__).resolve().parent","home=output_dir")
    code=code.replace("origin=rows('arrival')[0]['src']","origin=rows('pan41')[0]['t']")
    code=code.replace("len(rows('input'))==6","len(rows('input'))>=3 and len(rows('input'))+2==len([x for x in rows('span') if x['name']=='nudgeP01TableFreeAim'])")
    assert 'arrival' not in code and '>=3' in code
    exec(compile(code,str(source),'exec'),dict(__file__=str(source),output_dir=out))
if '--app-only' not in sys.argv:
    names=json.loads((prev/'system.json').read_text())['schemas']+['time-profile']
    subprocess.run([sys.executable,'-B',str(prev/'export.py'),str(stage),*names],check=True)
    reader=home.parent/'w40'/'read.py'
    code=reader.read_text().split("if '--join-only'")[0]
    code=code.replace("h=Path(__file__).resolve().parent","h=output_dir").replace("prev=h.parent/'w39'","prev=reference")
    exec(compile(code+"\nrun('system.py')\n",str(reader),'exec'),dict(__file__=str(reader),output_dir=out,reference=prev))
