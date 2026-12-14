"""Generate a sealed standalone motion probe; no window operations on the default path."""
from design21 import *
import shutil,os,re
once=ref.once
def generate(mode):
    files=ref.generate()
    for key,v in files.items():assert v==verified(key)
    template,frames=fixtures()
    a=frames[mode][0]
    template.update(mode=mode,bits=a['bits'],camera=a['camera'],pixels=a['pixels'],
                    slots={'full':a['values']},frames=frames[mode],shaders=programs())
    assert read(here/'math21.json')['shaderHashes']=={k:sha(v.encode()) for k,v in programs().items()}
    blob=json.dumps(template,sort_keys=True,separators=(',',':'),allow_nan=False).encode()
    old=sha(files['ResponseProbe.bin'])
    swift=files['LampBench.swift'].decode().split('        var points=[String:[Double]]()')[0]
    swift=once(swift,'        struct Input20: Decodable {','''        struct Frame21: Decodable {
            let id:Int, camera:[UInt32], bits:[String:[UInt32]], pixels:[String:[Double]], values:[[Float]]
        }
        struct Input20: Decodable {
            let mode:String, frames:[Frame21]''')
    swift=once(swift,'        let poses=x.keys','        var expected21=x.slots["full"]!\n        var poses=x.keys')
    swift=once(swift,'zip(ballNodes,x.slots[layout]!)','zip(ballNodes,expected21)')
    swift=once(swift,old,sha(blob))+(here/'motion21.swift.in').read_text()
    assert 'oracle(' not in swift and 'S=float3' not in swift
    dev=once(files['device.py'].decode(),old,sha(blob))
    dev=once(dev,"ev/'reduce20.py'","ev/'reduce21.py'")
    files.update({'LampBench.swift':swift.encode(),'ResponseProbe.bin':blob,'device.py':dev.encode()})
    compile(dev,'device.py','exec')
    return files

def main():
    import reduce21
    reduce21.selftest()
    syntax()
    outputs={}
    for mode in ('roll','turn'):
        files=generate(mode)
        outputs[mode]=ref.validate(files)
    if len(sys.argv)==1:
        (here/'prepared21.json').write_text(json.dumps(outputs,indent=2)+'\n')
        print(outputs)
        return
    assert len(sys.argv)==4 and sys.argv[1]=='--window' and sys.argv[2] in outputs
    assert re.fullmatch('[0-9a-fA-F-]{20,48}',sys.argv[3])
    assert read(here/'prepared21.json')==outputs
    work=Path(os.environ['QIUJI_TEST_WORK']).resolve()
    ev=Path(os.environ['QIUJI_TEST_EVIDENCE']).resolve()
    assert work.parent==ev.parent and work.name=='work' and ev.name=='evidence'
    bench=work/'probe'
    bench.mkdir()
    files=generate(sys.argv[2])
    for name,data in files.items():(bench/name).write_bytes(data)
    for f in ['prepare21.py','reduce21.py','design21.py','direct21.metal','motion21.swift.in',
              'check21.py','math21.json','prepared21.json','README.md']:
        shutil.copyfile(here/f,ev/f)
    (ev/'inputs21.json').write_text(json.dumps(outputs[sys.argv[2]],indent=2))
    (ev/'ResponseProbe.bin').write_bytes(files['ResponseProbe.bin'])
    subprocess.run([sys.executable,'-B',bench/'run.py',sys.argv[3]],check=True)
if __name__=='__main__':main()
