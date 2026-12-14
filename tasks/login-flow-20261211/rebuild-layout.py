import json,subprocess,hashlib
from pathlib import Path
root=Path(__file__).resolve().parents[2];run=root/'output/local-test-runs/4b16d1e3eccb4b3db3714b8a497e878e';ev=run/'evidence';src=run/'work/source'
rel='CuePhys/Features/Profile/Views/LoginView.swift'
(src/rel).write_bytes((root/rel).read_bytes())
(ev/'layout-revision.json').write_text(json.dumps({rel:hashlib.sha256((src/rel).read_bytes()).hexdigest()},indent=2))
cmd=json.loads((ev/'build-command.json').read_text())
cmd=[v.replace('/build.log','/layout-build.log').replace('/build.xml','/layout-build.xml') for v in cmd]
with (ev/'layout-build-driver.log').open('w') as out:
 result=subprocess.run(cmd,cwd=src,stdout=out,stderr=subprocess.STDOUT)
raise SystemExit(result.returncode)
