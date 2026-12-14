from make import *
import ast
def stream():
    key='R60-A/capture.json'
    data=json.loads(sealed(key,'3eac4caa039a47db86734cf27e343c26'))['frames'][18:78]
    assert all(b['frame']==a['frame']+1 for a,b in zip(data,data[1:]))
    p=np.array([[r['cue'],r['object']] for r in data])
    assert np.all(abs(p[:,:,1]-.828575)<1e-6)
    frames=np.zeros((60,16,4),'<f4')
    frames[:,15,:2]=p[:,0,[0,2]]
    frames[:,14,:2]=p[:,1,[0,2]]
    frames[:,13,:2]=[-.59,-.16]
    frames[:,13:,2:]=[.028575,.85]
    assert np.min(np.linalg.norm(frames[:,13:14,:2]-frames[:,14:,:2],axis=2))>.05715
    assert len(np.unique(frames,axis=0))==60
    dev=json.loads((here.parent/'response/device.json').read_bytes())
    poses=np.array([ast.literal_eval(dev[k]['cfg']['camera'][14:-1]) for k in ['first','third']],'<f4')
    assert poses.shape==(2,4,4)
    return frames.tobytes(),poses.tobytes()
def program():
    s=driver()
    s=once(s,'    func frame() throws -> FrameTime {','    var base17:Target?\n    func frame() throws -> FrameTime {')
    s=once(s,'        command.label=frameLabel','''        if let b=base17 {
            let q=MTLRenderPassDescriptor()
            q.colorAttachments[0].texture=b.msaa; q.colorAttachments[0].resolveTexture=b.color
            q.colorAttachments[0].loadAction = .clear; q.colorAttachments[0].storeAction = .multisampleResolve
            q.colorAttachments[0].clearColor=MTLClearColorMake(0,0,0,1)
            q.depthAttachment.texture=b.depth;q.depthAttachment.loadAction = .clear;q.depthAttachment.storeAction = .dontCare;q.depthAttachment.clearDepth=1
            b.renderer.render(atTime:1,viewport:CGRect(x:0,y:0,width:w,height:h),commandBuffer:command,passDescriptor:q)
        }
        command.label=frameLabel''')
    s=s[:s.index('    let setup17=')]+'    let sheet=producer.target.color\n'+s[s.index('    var scenes=[String:Fixture]()'):]
    s=s[:s.index('    var hashes=[String:String]()',s.index('func experiment()'))]+(here/'play.swift').read_text()+s[s.index('do {try experiment()}'):]
    s=once(s,'    let other="S"\n    let names=["W","F","D",other]','    let names=["W","D"]')
    s=once(s,'        f.scene.eye.simdTransform=eye','')
    return once(s,'    let eye=eye17','')
if __name__=='__main__':
    ev=Path(os.environ['QIUJI_TEST_EVIDENCE']);work=Path(os.environ['QIUJI_TEST_WORK'])
    for f in ['make.py','init.swift','play.py','play.swift','stats17.py','PLAN.md']:shutil.copyfile(here/f,ev/f)
    pkg=Path('output/render-lowdim-20261113/native-scene-guardcombo-package-r2')
    assert digest((pkg/'assets/table.usdz').read_bytes())==json.loads((here.parent/'lamps/materials.json').read_bytes())['model']
    for f in ['camera.bin','balls.bin','fold.bin','plane.bin','response.bin','joint14.bin']:(ev/f).write_bytes(sealed(f,table))
    for f,x in zip(['slots.bin','poses.bin'],stream()):(ev/f).write_bytes(x)
    (ev/'main.swift').write_text(program())
    build(ev,work)
    for route in sys.argv[1:] or ['W30','B3']:
        for k in ['W','D','pre']:
            f=route+'-'+k+'.surface'
            (ev/f).write_bytes(sealed(f,'1090f253256e42e2848d07e3ad838eb2'))
        for stage in ['check','time']:
            if stage=='time':wait(ev,route)
            with (ev/(route+stage+'.log')).open('w') as log:
                subprocess.run([work/'main',pkg,ev,'2360','180',stage,work,route],stdout=log,stderr=log,check=True,env=dict(os.environ,MTL_DEBUG_LAYER=str(int(stage=='check'))))
            if stage=='check':
                from stats17 import stats17
                stats17(ev,work,route)
            print(route,stage,flush=True)
