from pathlib import Path
import os,subprocess,json,hashlib
root=Path(__file__).resolve().parents[3]
work=Path(os.environ['QIUJI_TEST_WORK']); evidence=Path(os.environ['QIUJI_TEST_EVIDENCE']); source=work/'source'
source.mkdir()
for name in ['CuePhys','CuePhysTests','CuePhysUITests','CuePhysLiveActivity','Config','Packages','scripts','project.yml','.gitattributes']:
 subprocess.run(['/bin/cp','-cR',str(root/name),str(source/name)],check=True)
manifest={str(p.relative_to(root)):hashlib.sha256(p.read_bytes()).hexdigest() for p in (root/'CuePhys').rglob('*.swift')}
(evidence/'source-before.json').write_text(json.dumps(manifest,indent=2))
(root/'tasks/user-notices-v77/run.json').write_text(json.dumps({'work':str(work),'evidence':str(evidence),'source':str(source)},indent=2))
print(work)
