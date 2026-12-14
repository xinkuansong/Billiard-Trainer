from pathlib import Path
import sys
home12=Path(__file__).resolve().parent
sys.path.insert(0,str(home12.parent/'adaptive'))
from h11 import *
R=shared_mask(J)
assert sealed('c86c1904780a4ae3b7eeca96938e1235','R.metal')==R
def keep(name):
    shutil.copyfile(home12/name,ev/('f12-'+name))
    return (home12/name).read_text()
for f in home12.iterdir():
    if f.suffix in ('.py','.swift','.metal') or f.name=='PLAN.md':keep(f.name)

def snapshot(test,states,patch=None):
    # (low camera, yaw index, [16,4] ball array). Append an exact restore.
    labels=list(states)+['restore']
    rows=list(states.values())+[next(iter(states.values()))]
    frames=np.array([a for _,_,a in rows],'<f4')
    assert frames.shape==(len(rows),16,4)
    (ev/'frames.bin').write_bytes(frames.tobytes())
    s=once(swift(test),'mode=="validate" ? ["base"]:["high","rack","fp"]',json.dumps(labels))
    s=once(s,'let balls=ballsAt(pose=="rack" ? 8:0).withUnsafeBytes{Data($0)}','''let frame='''+json.dumps(labels)+'''.firstIndex(of:pose)!
        let low='''+json.dumps([bool(a) for a,_,_ in rows])+'''[frame]
        let turn='''+json.dumps([int(b) for _,b,_ in rows])+'''[frame]
        let frames=try Data(contentsOf:output.appendingPathComponent("frames.bin"))
        let balls=frames.subdata(in:frame*256..<(frame+1)*256)
        let frameBalls=balls.withUnsafeBytes{Array($0.bindMemory(to:V.self))}''')
    s=once(s,'"active":ballsAt(pose=="rack" ? 8:0).filter','"active":frameBalls.filter')
    i=s.index('if pose=="fp" {s.eye.simdTransform=')
    s=s[:i]+'''let q=simd_quatf(angle:(Float(turn)-5.5)*0.033,axis:SIMD3<Float>(0,1,0))
        s.eye.simdTransform=simd_mul(simd_float4x4(q),low ? State("edge",0).camera:cameraWorld)
        '''+s[s.index('SCNTransaction.flush()',i):]
    if patch:s=patch(s)
    validate(s,list(test))
    def hashes(pose):return json.loads((ev/(pose+'-validate.json')).read_bytes())['images']
    print('restore hash match',hashes('restore')==hashes(labels[0]))
    return labels

def play(name,test,seed,patch=None,compare=False):
    # Reuse the frozen low movement harness, camera ordering and duplicate control.
    src=(here11/'h11.py').read_text()
    src=src[src.index('def stream('):]
    src=src.replace("('turn','late','straight')","('turn','late','straight',"+repr(name)+")")
    if compare:src=src.replace("if name in ('late','straight'):", "if True:")
    if compare and 'A' not in test:
        src=src.replace('picks.append(route(hook.matrices[4].inverse,data))','picks.append(route(hook.matrices[4].inverse,data,true))')
    if patch:src=src.replace('    src=motion10','    s=patch(s)\n    src=motion10')
    env=dict(globals(),local=keep,patch=patch)
    exec(src,env)
    env['trial'](name,test,selector=('sight.swift' if name=='sight' else 'choice.swift'),seed=seed)
