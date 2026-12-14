from pathlib import Path
import sys
here11=Path(__file__).resolve().parent
sys.path.insert(0,str(here11.parent/'angular'))
from host10 import *
from changes import homogeneous,columns_only,shared_mask
from slots import slots

def sealed(job,key):
    path=Path('output/local-test-runs')/job
    data=(path/'evidence'/key).read_bytes()
    assert sha(data)==json.loads((path/'run.json').read_bytes())['evidence_sha256'][key]
    return data.decode()
motion10=sealed('a54be5f281b74a75a0301201f0073fc0','motion_source.py')
M=sealed('a54be5f281b74a75a0301201f0073fc0','M.metal')
J=sealed('a358bed46d1b4dd79bb27b7d8811ecc4','J.metal')
assert M==shaders()['M'] and J==slots(M,True)
def local(name):
    shutil.copyfile(here11/name,ev/('f11-'+name))
    return (here11/name).read_text()
for file in here11.iterdir():
    if file.suffix in ('.py','.swift','.metal') or file.name=='PLAN.md':local(file.name)
def variants():
    return dict(W=parent,L=parent,M=M,J=J,A=parent,B=homogeneous(parent),C=columns_only(J),R=shared_mask(J))
def stream(name):
    a=np.array(json.loads(local(name+'.json'))['balls'],'<f4')
    assert a.shape==(24,16,4) and np.isfinite(a).all()
    (ev/'frames.bin').write_bytes(a.tobytes())
    return sha(a.tobytes())
def trial(name,test,firstLow=True,selector='route.swift',seed=1101):
    assert set(test).isdisjoint('KVDGTNZ'), 'reserved host identifier'
    expected=stream(name)
    s=swift(test)
    s=once(s,'let capturedBalls = try buffer("balls")',local(selector)+'\nlet capturedBalls = try buffer("balls")')
    s=once(s,'let pipe=pipes[current=="discard" ? "W":current]!', 'let pipe=pipes[current=="A" ? route(camera[1],balls):current]!')
    if name in ('late','straight'):
        s=once(s,'route(camera[1],balls):current]', 'route(camera[1],balls):(current=="P" ? route(camera[1],balls,false):current)]')
    src=motion10
    src=src[:src.index('            var stream=')]+'''            let data=allFrames.subdata(in:frame*256..<(frame+1)*256)
            picks.append(route(hook.matrices[4].inverse,data))
            states.append(data)
'''+src[src.index('        }\n        try need(Set(views'):]
    src=once(src,'var states=[Data]()','''var states=[Data]()
        var picks=[String]()
        let allFrames=try Data(contentsOf:output.appendingPathComponent("frames.bin"))''')
    order='State("edge",0).camera:cameraWorld' if firstLow else 'cameraWorld:State("edge",0).camera'
    if name in ('turn','late','straight'):
        order='State("edge",0).camera:State("edge",0).camera'
    src=once(src,'simd_float4x4(q),State("edge",0).camera','simd_float4x4(q),frame<12 ? '+order)
    if name not in ('turn','late','straight'):src=once(src,'count==12,"stale view"','count==24,"stale view"')
    src=once(src,'"drift":drift,','"picks":picks,"drift":drift,')
    labels=''.join(k for k in test if k!='W')
    src=src.replace('"MTL"',json.dumps(labels)).replace("'MTL'",repr(labels)).replace('401214',str(seed)).replace('a[:3]', 'a[:2]').replace('a[3:]','a[2:]')
    assert src.count(labels)==2 and len(labels)>=3
    src=src.replace("exec(driverSource[","exec(driverSource.replace('range(120)','range(360)')[")
    src=src.replace("assert np.array_equal(a[:,3],b[:,3])","coverage=int(np.count_nonzero(a[:,3]!=b[:,3]))").replace("dict(peak=float(err.max())","dict(coverage=coverage,peak=float(err.max())")
    (ev/'source11.py').write_text(src)
    env=dict(globals(),s=s)
    exec(src,env)
    assert env['run']['balls']==expected
