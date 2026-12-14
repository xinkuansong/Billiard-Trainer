"""Create a private, checksum-bound app using the previous approved harness."""
from pathlib import Path
import sys,os,subprocess,shutil,json
folder=Path(__file__).resolve().parent
sys.path.insert(0,str(folder.parent/'partition'))
from stage import sealed,digest,once
prior='a2dee4f2aade494ba71d24d7d8d5d6e0'
def codes():
    a=sealed('W30-W.surface','2d8c258a1b5f4254a69884a1d8257059').decode()
    start=a.index('bool shadowPossible=false;')
    end=a.index('// v64ClothNap')
    bed='abs(p.y-.8f)<.00002f && abs(p.x)<1.26f && abs(p.z)<.625f'
    skip='E=float3(1.f); S=float3(0.f);\n'
    result={'N':a,'I':a[:start]+skip+a[end:]}
    for label,test in [('P',bed),('S','!('+bed+')')]:
        result[label]=a[:start]+'if('+test+'){'+skip+'}else{\n'+a[start:end]+'}\n'+a[end:]
    fast="""
    float4 hemi19=float4(dot(v[0],n),dot(v[1],n),dot(v[2],n),dot(v[3],n));
    if(all(hemi19<0.0)) return 0.0;
    if(all(hemi19>=0.0)){
        float integral=0.0;
"""
    for i in range(4):
        fast+="""
        {
            float3 a=normalize(v[%d]),b=normalize(v[%d]);
            float3 c=cross(a,b);float lengthC=length(c);
            if(lengthC>0.0000001) integral+=atan2(lengthC,dot(a,b))*dot(c,n)/lengthC;
        }
"""%(i,(i+1)%4)
    result['fast']=fast+'return abs(integral)*0.5;\n}\n'
    return result
def make():
    src=sealed('LampBench.swift',prior).decode()
    arms=codes()
    blob=json.dumps(arms,sort_keys=True).encode()
    pre=(folder/'arms.swift').read_text().replace('REF19',digest(arms['N'].encode())).replace('BLOB19',digest(blob))
    body=src[src.index('        func draw(_ build:Bool)'):src.index('        func render(_ arm:')]
    body=once(body,'func draw(_ build:Bool) throws ->Double','func draw() throws ->[Double]')
    body=once(body,'if build {encode(cmd)}','let start19=CACurrentMediaTime()')
    body=once(body,'return elapsed','return [cmd.gpuStartTime,cmd.gpuEndTime,start19,CACurrentMediaTime()]')
    src=src[:src.index('        guard let material=mats.first')]+pre+body+(folder/'loop.swift').read_text()+'    }\n}\n#endif\n'
    dev=sealed('device.py',prior).decode()
    import re
    assert len(re.findall("[0-9a-f]{64}",dev))==1
    dev=re.sub("[0-9a-f]{64}",digest(blob),dev).replace('range(30)','range(42)')
    return src,blob,dev
if __name__=='__main__':
    ev=Path(os.environ['QIUJI_TEST_EVIDENCE'])
    bench=Path(os.environ['QIUJI_TEST_WORK'])/'probe';bench.mkdir()
    src,blob,dev=make()
    for name in ['probe.py','loop.swift','arms.swift','PLAN.md']:shutil.copyfile(folder/name,ev/name)
    (bench/'LampBench.swift').write_text(src)
    (bench/'ResponseProbe.bin').write_bytes(blob)
    (bench/'device.py').write_text(dev)
    for k in ['run.py','args.json']:(bench/k).write_bytes(sealed(k,prior))
    assert 'lampcheck1212' in dev
    subprocess.run([sys.executable,'-B',bench/'run.py',sys.argv[1]],check=True)
