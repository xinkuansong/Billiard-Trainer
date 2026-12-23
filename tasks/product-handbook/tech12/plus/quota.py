from pathlib import Path
import json,hashlib
root=Path('output/free-quota-v3-20261203/after-r2')
ev=root/'evidence'
load=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
record=load(root/'job.json')
assert record['state']=='succeeded'
m=load(ev/'evidence-sha256.json')
for n in ['tests.log','test-summary.json','test-details.json','snapshot-manifest.json']:
 assert m[n]==sha(ev/n)
s=load(ev/'test-summary.json')
print(record['job_id'],{k:s[k] for k in ['passedTests','failedTests','skippedTests']})
prior=load(ev/'snapshot-manifest.json')['files']
now=load(Path('output/product-handbook/tech12/plus/current-files.json'))
for path in sorted(now):
 if path.endswith(('MultiBallPracticeUITests.swift','TrainingQuotaLedger.swift','MultiBallPracticeController.swift','TrainingProject.swift','FreePlayView.swift','TrainingUsageLimiter.swift','MultiBallPracticeTests.swift')):
  print('unchanged' if prior.get(path)==now[path] else 'changed',path)
for i,line in enumerate((ev/'tests.log').read_text().splitlines(),1):
 if 176<=i<=847 and ('Tap "multiBall.next"' in line or 'Test Case ' in line or 'Added attachment named' in line or 'Terminate ' in line or 'Launch com.' in line):
  print(i,line.strip()[:114])
