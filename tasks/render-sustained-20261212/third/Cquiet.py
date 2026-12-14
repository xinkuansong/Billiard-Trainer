"""Only remeasure noisy timing. Require identical source, previously validated output, and quiet host."""
from pathlib import Path
import time,sys
root=Path(__file__).resolve().parent
code=(root/'Ctime.py').read_text()
exec(code[:code.index('for stage in')])
shutil.copyfile(root/'Cquiet.py',ev/'Cquiet.py')
prior=Path('output/local-test-runs/2abf29c5926d49dda7a91b733d30e4a4')
for f in ['main.swift','forward.metal']:
    assert (ev/f).read_text()==frozen(f)
def activity():
    rows=subprocess.check_output(['ps','-A','-o','pcpu=,comm='],text=True).splitlines()
    vals=[(float(x.split()[0]),x.split(None,1)[1]) for x in rows]
    return [sum(v for v,_ in vals),sum('swift-frontend' in p and v>10 for v,p in vals)]
history=[]
for _ in range(50):
    history.append(activity())
    (ev/'activity.json').write_text(json.dumps(history))
    if len(history)>=3 and all(not n and total<400 for total,n in history[-3:]):break
    time.sleep(3)
else:
    print('No quiet window, skip timing')
    sys.exit(0)
exec(code[code.index('for stage in'):].replace("('validate','time')","('time',)"))
history.append(activity())
(ev/'activity.json').write_text(json.dumps(history))
assert json.loads((ev/'time-images.json').read_text())==json.loads(frozen('time-images.json'))
