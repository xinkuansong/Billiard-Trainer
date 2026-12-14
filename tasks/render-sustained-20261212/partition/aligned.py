"""Preserve the actual geometry modifier on the isolated writer. Measure hits outside timing."""
import mobile
from stage import *
def programs():
    p=shader('W30')
    mark=once(p['D'],'float4 cached17=0;','bool hit18=false;float4 cached17=0;')
    mark=once(mark,'abs(cached17.y);','abs(cached17.y);hit18=true;')
    p['mark']=mark+'\nif(hit18){_surface.emission.rgb=shadowPossible?float3(1.f,0.f,1.f):float3(1.f,0.f,0.f);}\n'
    return p
def aligned():
    s,p=original()
    payload=json.dumps(programs(),sort_keys=True).encode()
    s=once(s,digest(p),digest(payload))
    s=once(s,'        sheetMat.setValue(balls,forKey:"contactUniforms")','''        var writerMods=sheetMat.shaderModifiers ?? [:]
        writerMods[.geometry]=material.shaderModifiers?[.geometry]
        sheetMat.shaderModifiers=writerMods
        sheetMat.setValue(balls,forKey:"contactUniforms")''')
    tag='        save(label,["samples":samples,"images":checks])'
    return once(s,tag,tag+'\n'+(here/'hits.swift').read_text()),payload
original=mobile.code
if __name__=='__main__':
    mobile.code=aligned
    bench=mobile.materialize()
    ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
    for f in ['aligned.py','hits.swift']:shutil.copyfile(here/f,ev/f)
    f=bench/'device.py'
    f.write_text(once(f.read_text(),'for i in range(22):','for i in range(30):'))
    subprocess.run([sys.executable,'-B',bench/'run.py',sys.argv[1]],check=True)
