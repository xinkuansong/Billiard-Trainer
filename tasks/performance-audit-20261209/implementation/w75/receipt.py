"""Print a handoff from the one managed result, without rewriting or rerunning the R23 analysis."""
import json,sys,hashlib,re
from pathlib import Path
if not __debug__:raise RuntimeError('assertions required')
out=Path('output/performance-daily-wave75-20261214')
read=lambda p:json.loads(p.read_bytes())
digest=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
managed=Path(re.search(r'^Local test run: (.+)$',(out/'managed.log').read_text(),re.MULTILINE)[1])
assert managed.parent==Path.cwd()/'output/local-test-runs'
run=read(managed/'run.json')
e=managed/'evidence'
p=read(out/'preflight.json')
print('run',run['id'],run['state'],run.get('exit_code'),'space',read(out/'resource.json'))
assert run['task']=='render-r23-single'
for name in ['before.json','identity0.json','inputs23.json','ResponseProbe.bin','summary23.json','pre.txt','after.txt','Lamps/done.json']:
    if (e/name).is_file():assert digest(e/name)==run['evidence_sha256'][name]
if (e/'before.json').exists():
    assert p['beforeSHA']==digest(e/'before.json')==read(e/'identity0.json')['base']
    print('source',p['beforeSHA'],len(read(e/'before.json')))
if (e/'install.txt').exists():
    print('inventory match',(e/'pre.txt').read_bytes()==(e/'after.txt').read_bytes()==(out/'pre.txt').read_bytes())
if not (e/'summary23.json').is_file():raise SystemExit('no result. See managed.log and retained evidence')
assert read(e/'inputs23.json')==p['prepared']
r=read(e/'summary23.json'); folder=e/'Lamps'
if not (folder/'done.json').exists():folder=e/'Lamps-recovery'
print('pid',r['pid'],r['checks'],r['screenOnly'])
scene=read(folder/'scene21.json')
state=read(folder/'result.json')['samples']
print('hardware',{k:scene[k] for k in ['gpu','w','h','samples','brightness','battery','format','hdr','thermal']},
      'thermals',sorted({row['thermal']for row in state}|{read(f)['thermal']for f in folder.glob('*.json') if 'thermal'in read(f)}))
print('first',r['first'])
t=r['timing']
print('whole',{k:t['B'][k]for k in ['median','p95','orderPct','pairedPct','roundPct','byFrameMedianMs']},'control',t['N']['absPct'],'wall',t['wallMedianMs'])
for name,q in r['phases'].items():print(name,q['pass'],q['B'],'control',q['N']['drift'])
for k,f in r['images'].items():print(k,*[f[n]for n in ['pass','changed','peak','alpha','magenta','outside','temporalPeak']])
