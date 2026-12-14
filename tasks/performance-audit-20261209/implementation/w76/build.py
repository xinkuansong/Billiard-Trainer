"""Managed, signed W76 build only. Has no installation or automatic launch path."""
from pathlib import Path
import os,sys,json,shutil,subprocess,hashlib,plistlib
if not __debug__:raise RuntimeError('assertions required')
root=Path.cwd()
h=Path(__file__).resolve().parent
sys.path[:0]=[str(root/'scripts'),str(h.parent/'w73')]
from source import inputs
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
replacements=inputs(root,now)
if sys.argv[1:]==['--sources']:
    print('source check',len(now),len(replacements))
    sys.exit()
out,uid=Path(sys.argv[1]).resolve(),sys.argv[2]
assert out==root/'output/performance-daily-wave76-20261214' and not(out/'run.txt').exists()
assert read(out/'preflight.json')['device']==uid
ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
work=Path(os.environ['QIUJI_TEST_WORK']).resolve()
src=work/'source'
assert work.parent==ev.parent and work.name=='work' and ev.name=='evidence'
assert shutil.disk_usage(out).free>=9*1024**3
(out/'run.txt').write_text(str(ev.parent)+'\n')
save(ev/'exactSources.json',replacements)
shutil.copyfile(prior,ev/'before.json')
for k,row in now.items():
    f=src/k
    f.parent.mkdir(parents=True,exist_ok=True)
    q.copy_file(root/replacements.get(k,k),f)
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
local=(ev/'base55.py').read_text()
tool=local[local.index('    proj=src/'):local.index('def run(which):')].replace('球迹 W55 对照','球迹 W76 原生')
exec('if True:\n'+tool)
assert 'CueLanguageUITests.swift' not in (ev/'build.log').read_text()
verify(work/'DerivedData/Build/Products/Debug-iphoneos/CuePhys.app')
