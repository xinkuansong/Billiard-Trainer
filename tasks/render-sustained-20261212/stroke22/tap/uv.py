"""Require a positive same-slot read control. Supply mesh UV like TaiNi."""
from pathlib import Path
import os,subprocess as sp,json,hashlib,shutil
here=Path(__file__).resolve().parent
work,ev=[Path(os.environ['QIUJI_TEST_'+k]) for k in ('WORK','EVIDENCE')]
orig=Path('output/local-test-runs/91c82a4a3c89436289b0a21c37d5fc6d')
data=(orig/'evidence/probe.swift').read_bytes()
assert hashlib.sha256(data).hexdigest()==json.loads((orig/'run.json').read_bytes())['evidence_sha256']['probe.swift']
s=data.decode().replace('count:3))]', 'count:3)),SCNGeometrySource(textureCoordinates:[CGPoint(x:0,y:0),CGPoint(x:1,y:0),CGPoint(x:0.5,y:1)])]')
s=s.replace('let cmd=q.makeCommandBuffer()', 'for _ in 0..<2 {\nlet cmd=q.makeCommandBuffer()')+'\n}\n'
s=s.replace('case "plain":', 'case "control":code=body\ncase "plain":')
s=s.replace('m.shaderModifiers=[.surface:shader,.fragment:fragment]', '''if CommandLine.arguments.count==2 {
    m.shaderModifiers=[.surface:shader,.fragment:fragment]
} else {m.shaderModifiers=[.fragment:code]}''')
(ev/'probe.swift').write_text(s)
shutil.copyfile(here/'uv.py',ev/'uv.py')
sp.run(['xcrun','swiftc','-suppress-warnings','-module-cache-path',str(work/'cache'),str(ev/'probe.swift'),'-o',str(work/'test')],check=True)
for args in ([],['fragment']):
    for tag in ['control','read','compact','spaced','typedRead']:
        p=sp.run([work/'test',tag]+args,timeout=25,env=dict(os.environ,MTL_DEBUG_LAYER='1'),stdout=sp.PIPE,stderr=sp.STDOUT)
        (ev/('-'.join([tag]+args)+'.log')).write_bytes(p.stdout)
        print(tag,args,p.returncode,p.stdout.decode(errors='replace')[-140:],flush=True)
