"""Managed, signed W76 build only. Has no installation or automatic launch path."""
from pathlib import Path
import os,sys,json,shutil,subprocess,hashlib,plistlib
if not __debug__:raise RuntimeError('assertions required')
root=Path.cwd()
obs=Path(__file__).resolve().parent
h=obs.parent
sys.path[:0]=[str(root/'scripts'),str(h.parent/'w73')]
from restore import resolve
import mac_mini_queue as q
read=lambda p:json.loads(p.read_bytes())
def save(p,x):p.write_text(json.dumps(x,indent=1,sort_keys=True)+'\n')
fixed=read(h/'frozen.json')
assert all(q.digest(Path(k))==v for k,v in (fixed['inputs']|read(h/'tools.json')).items())
patch=Path('tasks/render-sustained-20261212/sun23/integration/native.patch')
assert q.digest(patch)==fixed['overlaySHA']
bid=fixed['diagnostic']
assert bid=='com.youbilliards.r23native'
prior=root/'output/local-test-runs/67bd817f619d433c9db97b7d20332e1e/evidence/before.json'
now=read(prior)
replacements,raw,drift=resolve(root,now)
assert all(q.digest(Path(k))==v for k,v in read(obs/'identity.json').items())
extra=read(h/'origin/offline.json')
assert extra['inputs']==fixed['target'] and extra['probe']==fixed['overlaySHA']
assert extra['extra']==q.digest(h/'origin/extra.patch')=='81255ed41a12ef855b2c5e7320f0f788ace4bcf52734ff3763ca92ed26e58f3d'
if sys.argv[1:]==['--sources']:
    print('source check',len(now),len(replacements))
    sys.exit()
out,uid=Path(sys.argv[1]).resolve(),sys.argv[2]
assert out==root/'output/performance-daily-wave76-observed-20261214' and not(out/'run.txt').exists()
assert read(out/'preflight.json')['device']==uid
ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
work=Path(os.environ['QIUJI_TEST_WORK']).resolve()
src=work/'source'
assert work.parent==ev.parent and work.name=='work' and ev.name=='evidence'
assert shutil.disk_usage(out).free>=9*1024**3
(out/'run.txt').write_text(str(ev.parent)+'\n')
save(ev/'exactSources.json',replacements)
save(ev/'drift.json',drift)
for d in [obs,h/'origin']:
    for p in d.iterdir():
        if p.is_file():shutil.copyfile(p,ev/(d.name+'-'+p.name))
shutil.copyfile(prior,ev/'before.json')
for k,row in now.items():
    f=src/k
    f.parent.mkdir(parents=True,exist_ok=True)
    if k in raw:f.write_bytes(raw[k])
    else:q.copy_file(root/replacements.get(k,k),f)
    f.chmod(0o755 if row['executable']else 0o644)
assert q.working_files(src,q.ROOTS)==now
for f in h.iterdir():
    if f.is_file():shutil.copyfile(f,ev/f.name)
shutil.copyfile(h.parent/'w73/source.py',ev/'source.py')
shutil.copyfile(h.parent/'w55/device.py',ev/'base55.py')
shutil.copyfile(patch,ev/'probe.patch')
shutil.copyfile(patch.with_name('verified.json'),ev/'verified.json')
save(ev/'args.json',fixed['args'])
subprocess.run(['patch','-s','-p1','-f','-F','0','-i',str(ev/'probe.patch')],cwd=src,check=True)
assert all(q.digest(src/k)==v for k,v in fixed['target'].items())
subprocess.run(['patch','-s','-p1','-f','-F','0','-i',str(ev/'origin-extra.patch')],cwd=src,check=True)
assert all(q.digest(src/k)==v for k,v in extra['output'].items())
local=(ev/'base55.py').read_text()
tool=local[local.index('    proj=src/'):local.index('def run(which):')].replace('球迹 W55 对照','球迹 W76 原生')
exec('if True:\n'+tool)
assert 'CueLanguageUITests.swift' not in (ev/'build.log').read_text()
verify(work/'DerivedData/Build/Products/Debug-iphoneos/CuePhys.app')
