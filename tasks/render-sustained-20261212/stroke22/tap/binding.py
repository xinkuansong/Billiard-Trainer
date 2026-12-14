"""Reduce a failed SceneKit fragment output to the declaration and binding."""
from pathlib import Path
import os,subprocess as sp,shutil,json,hashlib
here=Path(__file__).resolve().parent
work,ev=[Path(os.environ['QIUJI_TEST_'+k]) for k in ('WORK','EVIDENCE')]
orig=Path('output/local-test-runs/818e5cc273de4d0b9bac84ee2f7a5b8f')
data=(orig/'evidence/probe.swift').read_bytes()
assert hashlib.sha256(data).hexdigest()==json.loads((orig/'run.json').read_bytes())['evidence_sha256']['probe.swift']
s=data.decode()
s=s[:s.index('m.shaderModifiers=')]+r'''let arg="#pragma arguments\n"
let coord=String(store.prefix(through:store.firstIndex(of:"{")!))
let readout=" _output.color=float4(.75,.5,.25,1.f)+scratchTap.read(uint2(xyTap)); }"
let plain="texture2d<float> scratchTap;\n"
let code:String
switch tag {
case "read":code=arg+plain+body+"\n"+coord+readout
case "compact":code=arg+"texture2d<float,access::write> scratchTap;\n"+body+"\n"+store
case "typedRead":code=arg+"texture2d<float,access::read> scratchTap;\n"+body+"\n"+coord+readout
case "typedReadWrite":code=arg+"texture2d<float,access::read_write> scratchTap;\n"+body+"\n"+coord+readout
case "alias":code="#pragma declaration\ntypedef texture2d<float, access::write> TapType;\n"+arg+"TapType scratchTap;\n"+body+"\n"+store
default:fatalError()
}
m.shaderModifiers=[.fragment:code]
'''+s[s.index('if tag != "control"'):]
s+='\nprint("sample",Array(frame[8320..<8324]),"background",Array(frame[0..<4]))\n'
(ev/'probe.swift').write_text(s)
shutil.copyfile(here/'binding.py',ev/'binding.py')
sp.run(['xcrun','swiftc','-suppress-warnings','-module-cache-path',str(work/'cache'),str(ev/'probe.swift'),'-o',str(work/'test')],check=True)
for tag in ['read','typedRead','compact','typedReadWrite','alias']:
    p=sp.run([work/'test',tag],timeout=30,env=dict(os.environ,MTL_DEBUG_LAYER='1'),stdout=sp.PIPE,stderr=sp.STDOUT)
    (ev/(tag+'.log')).write_bytes(p.stdout)
    print(tag,p.returncode,p.stdout.decode(errors='replace')[-275:],flush=True)
