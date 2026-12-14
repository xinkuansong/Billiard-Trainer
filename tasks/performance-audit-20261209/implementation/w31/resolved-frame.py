from pathlib import Path
import hashlib,os,shutil,json,subprocess
src=Path(__file__).resolve().parent
work=Path(os.environ['QIUJI_TEST_WORK'])
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
old=Path('output/local-test-runs/6e02c55380a548789810fa3953262356/evidence')
dig=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
for k,h in json.loads((old/'verified.json').read_text()).items():
 p=Path(k) if '/' in k else old/k
 if p.name in ('W30-fixed.surface','W30-marker.surface'):continue
 assert dig(p)==h,k
for f in ['W30-base.surface','camera.bin','balls.bin']:shutil.copyfile(old/f,ev/f)
s=(old/'native.swift').read_text()
s=s[:s.index('var reports =')]+(src/'ResolvedFrame.swift').read_text()+s[s.index('final class AngleTrainingScene'):]
(ev/'main.swift').write_text(s)
subprocess.run(['swiftc','-O',str(ev/'main.swift'),'-o',str(work/'resolve')],check=True)
subprocess.run([str(work/'resolve'),'output/render-lowdim-20261113/native-scene-guardcombo-package-r2',str(ev),'2360','60'],check=True,timeout=65)
