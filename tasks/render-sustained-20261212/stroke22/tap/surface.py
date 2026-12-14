"""Positive control using the surface hook and explicit normals."""
from pathlib import Path
import os,subprocess as sp,json,hashlib,shutil
here=Path(__file__).resolve().parent
work,ev=[Path(os.environ['QIUJI_TEST_'+k]) for k in ('WORK','EVIDENCE')]
orig=Path('output/local-test-runs/b33d3805aade4f7d8081cab377a60ae5')
data=(orig/'evidence/probe.swift').read_bytes()
assert hashlib.sha256(data).hexdigest()==json.loads((orig/'run.json').read_bytes())['evidence_sha256']['probe.swift']
s=data.decode().replace('SCNVector3(0,1,0)])]','SCNVector3(0,1,0)]),SCNGeometrySource(normals:Array(repeating:SCNVector3(0,0,1),count:3))]')
s=s.replace('m.lightingModel = .constant','m.lightingModel = .physicallyBased')
s=s.replace('m.shaderModifiers=[.fragment:code]',r'''
let fragment="#pragma body\n_output.color=_surface.emission;"
let shader=code.replacingOccurrences(of:"_output.color",with:"_surface.emission").replacingOccurrences(of:"#pragma body",with:"#pragma declaration\n#pragma body")
m.shaderModifiers=[.surface:shader,.fragment:fragment]''')
s=s.replace('case "read":',r'''case "plain":code=arg+plain+body+"\n_output.color+=scratchTap.read(uint2(0));"
case "read":''')
s=s.replace('case "alias":',r'''case "spaced":code=arg+"texture2d<float, access::write> scratchTap;\n"+body+"\n"+store
case "alias":''')
(ev/'probe.swift').write_text(s)
shutil.copyfile(here/'surface.py',ev/'surface.py')
sp.run(['xcrun','swiftc','-suppress-warnings','-module-cache-path',str(work/'cache'),str(ev/'probe.swift'),'-o',str(work/'test')],check=True)
for tag in ['plain','read','typedRead','compact','spaced','typedReadWrite']:
    p=sp.run([work/'test',tag],timeout=25,env=dict(os.environ,MTL_DEBUG_LAYER='1'),stdout=sp.PIPE,stderr=sp.STDOUT)
    (ev/(tag+'.log')).write_bytes(p.stdout)
    print(tag,p.returncode,p.stdout.decode(errors='replace')[-175:],flush=True)
