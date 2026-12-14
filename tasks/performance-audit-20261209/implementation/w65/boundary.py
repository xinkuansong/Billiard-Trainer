"""Extract the actual Swift candidate. No app, simulator, or GPU needed."""
from pathlib import Path
import sys,os,subprocess,hashlib,json
h=Path(__file__).resolve().parent
root=Path(sys.argv[1])
r=Path((root/'rack/run.txt').read_text().strip())
src=r/'work/source/CuePhys/Core/Scene/AngleSceneView.swift'
assert hashlib.sha256(src.read_bytes()).hexdigest()==json.loads((r/'evidence/manifest.json').read_bytes())['angle']
s=src.read_text()
def piece(a,b):
    i=s.index(a)
    return s[i:s.index(b,i)]
skeleton=(h/'boundary.swift.in').read_text()
parts={
 'TOKEN':piece('private final class TableDrawToken:', '// SceneKit may post changes'),
 'IDLE':piece('final class TableIdleSignal:', '// One observer for a single idle'),
 'GATE':(h/'Wake65.swift').read_text(),
 'QUEUE':piece('private final class TableDrawQueue:', '    let renderer:SCNRenderer')+
 '    let queue=DispatchQueue(label:"daily38",qos:.userInteractive)\n'+
 piece('    private struct Request {\n        let issued53','    private func attachments(')
}
assert parts['GATE'] in s
for k,v in parts.items():
    skeleton=skeleton.replace('__'+k+'__',v.replace('CAMetalLayer','Layer65').replace('CAMetalDrawable','Drawable65'))
ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
work=Path(os.environ['QIUJI_TEST_WORK'])
(root/'boundary-run.txt').write_text(str(ev.parent)+'\n')
test=ev/'boundary.swift'
test.write_text(skeleton)
subprocess.run(['xcrun','swiftc','-swift-version','5','-parse-as-library',test,'-o',work/'boundary'],check=True)
subprocess.run([work/'boundary','-bounded65'],check=True,timeout=12)
