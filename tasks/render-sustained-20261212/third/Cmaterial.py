"""Keep original native reference plus independent roughness interventions and extra eyes."""
from pathlib import Path
root=Path(__file__).resolve().parent
code=(root/'C.py').read_text()
exec(code[:code.index("for name in ['main','draw']")])
shutil.copyfile(root/'Cmaterial.py',ev/'Cmaterial.py')
s=once(s,'s.eye.simdTransform=cameraWorld\n    let m=s.mats[0]', '''let pose=ProcessInfo.processInfo.environment["POSE"]!
    s.eye.simdTransform=pose=="low" ? State("edge",0).camera : (pose=="turn" ? State("yaw",9).camera:cameraWorld)
    let m=s.mats[0]
    if pose=="flat" {m.roughness.contents=Float(0.8)}
    if pose=="common" {
        let desc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:2048,height:2048,mipmapped:true)
        desc.usage = .shaderRead;desc.storageMode = .shared
        let tex=device.makeTexture(descriptor:desc)!
        for j in 0..<tex.mipmapLevelCount {
            let w=2048>>j
            let data=try Data(contentsOf:path.appendingPathComponent("139-"+String(j)))
            data.withUnsafeBytes{tex.replace(region:MTLRegionMake2D(0,0,w,w),mipmapLevel:j,withBytes:$0.baseAddress!,bytesPerRow:w*4)}
        }
        m.roughness.contents=tex
    }''')
s=s.replace(',("native","_output.color.rgb")','')
(ev/'main.swift').write_text(s)
sw=once(sw,'for pass:UInt32 in 0...3','for pass:UInt32 in 2...2')
sw=once(sw,'var route=pass','''var route=ProcessInfo.processInfo.environment["POSE"]=="flat" ? UInt32(4):pass''')
sw=once(sw,'var cue=balls.withUnsafeBytes','''let live=transforms.withUnsafeBytes{Array($0.bindMemory(to:simd_float4x4.self))}
 camera[1]=live[4].inverse
 var cue=balls.withUnsafeBytes''')
sw=once(sw,'e.setVertexBytes(&route,length:4,index:6)','e.setVertexBytes(&route,length:4,index:6);e.setFragmentBytes(&route,length:4,index:3)')
(ev/'draw.swift').write_text(sw)
src=once(src,'if(path==2)','if(path==2 || path==4)')
src=once(src,'bool front [[front_facing]],','bool front [[front_facing]],constant uint& test [[buffer(3)]],')
src=once(src,' nt.y=-nt.y;',' if(test==4)rough=.8f;\n nt.y=-nt.y;')
exec(code[code.index('def pix'):code.index("keys=['linear'")])
for name in ['main','draw']:
    run(['xcrun','swiftc','-O','-module-cache-path',work/'mod',ev/(name+'.swift'),'-o',work/name],'build.log')
out={}
for case in ['common','flat','turn','low']:
    os.environ['POSE']=case
    run([work/'main',pkg,ev,'2360','120','validate',work],'validate.log')
    offset=re.search(r'\+= (float3\([^)]+\))',(work/'lift').read_text())[1]
    (ev/'forward.metal').write_text(once(src,'LIFT',offset))
    run([work/'draw',ev,work],'validate.log')
    x=pix('coverage2')[:,:,0];y=pix('coverage-ref')[:,:,0]
    full=(x==1)&(y==1)
    result=dict(coverage=int((x!=y).sum()),common=int(full.sum()))
    for key in ['rough','normal','linear']:
        diff=abs(pix(key+'2')-pix(key+'-ref')).max(2)
        error=diff[full]
        result[key]=dict(q=np.quantile(error,[.5,.99,1]).tolist(),over05=int((error>.05).sum()),over01=int((error>.01).sum()),old=diff[xy[:,1],xy[:,0]].tolist())
    out[case]=result
    print(case,result['coverage'],result['linear'],flush=True)
    (ev/'result.json').write_text(json.dumps(out,indent=2,allow_nan=False)+'\n')
log=(ev/'validate.log').read_text().lower()
assert log.count('validation enabled')==8 and 'error:' not in log
