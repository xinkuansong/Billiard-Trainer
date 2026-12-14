"""Low sweep with per-frame camera and moving balls. Keep the seven depth draws."""
from pathlib import Path
src=Path(__file__).with_name('visible.py').read_text().split("time9(test,s,")[0]
exec(src.replace("['W','V','K','H','R','B','F','A']","['W','H','R']"))
s=once(s,'mode=="validate" ? ["base"]:["high","rack","fp"]','["sweep"]')
i=s.index('        let balls=ballsAt(pose')
j=s.index('            desc.depthAttachment.clearDepth=0',i)
s=s[:i]+'''        var current="W"
        var tick=0
        let pathIndices=Array(0..<12)+Array((0..<12).reversed())
        var views=[[simd_float4x4]]()
        var states=[Data]()
        if probe.parent==nil{owner.addChildNode(probe)}
        s.camera.fieldOfView=CGFloat(vertical)
        t.external=nil
        for j in 0..<12 {
            let q=simd_quatf(angle:(Float(j)-5.5)*0.033,axis:SIMD3<Float>(0,1,0))
            s.eye.simdTransform=simd_mul(simd_float4x4(q),State("edge",0).camera)
            SCNTransaction.flush()
            _=try t.batch(2)
            try need(hook.matrices.count==5,"live")
            views.append(hook.matrices)
            states.append(State("roll",j).values.withUnsafeBytes{Data($0)})
        }
        try need(Set(views.map{$0.withUnsafeBytes{sha(Data($0))}}).count==12,"stale view")
        try need(Set(states.map{sha($0)}).count==12,"stale balls")
        probe.removeFromParentNode()
        SCNTransaction.flush()
        let originalCamera=raw.withUnsafeBytes{Array($0.bindMemory(to:simd_float4x4.self))}
        func draw(_ cb:MTLCommandBuffer,_ desc:MTLRenderPassDescriptor) {
            let idx=pathIndices[tick%24]
            tick+=1
            let live=views[idx],balls=states[idx]
            var camera=originalCamera
            camera[1]=live[4].inverse
'''+s[j:]
i=s.index('        // Check each output outside')
j=s.index('            current="W";_=try t.batch(30)',i)
s=s[:i]+'''        t.external=draw
        if !validate {
            for key in variants {current=key;tick=0;_=try t.batch(72)}
        }
        for key in variants {
            current=key
            for i in 0..<12 {
                tick=i
                _=try t.batch(1)
                let pix=try t.read()
                hashes[key+String(i)]=sha(pix)
                try pix.write(to:path.appendingPathComponent(key+String(i)+".rgba"))
            }
            hashes[key]=hashes[key+"0"]
        }
        let inputHash=sha(states.reduce(Data(),+))
        if !validate {
'''+s[j:]
s=once(s,'_=try t.batch(3)\n                    let frames=try t.batch(10)','tick=0;_=try t.batch(24)\n                    let frames=try t.batch(24)')
s=once(s,'read(pose+"-"+key+".rgba")','read(key+"0.rgba")')
s=once(s,'"active":ballsAt(pose=="rack" ? 8:0).filter{$0.w>0}.count','"views":views.map{$0.withUnsafeBytes{sha(Data($0))}}')
order=['W','W','H','W','R','W']
(ev/'orders.json').write_text(json.dumps([order,order[::-1]]*6))
exec(driverSource[driverSource.index("(ev/'main.swift').write_text"):driverSource.index("    for pose in (['base']")])
run=json.loads((ev/'sweep-time.json').read_bytes())
out={};last={}
for i in range(12):
    def data(k):
        key=k+str(i)
        b=(work/(key+'.rgba')).read_bytes()
        assert sha(b)==run['images'][key]
        x=np.frombuffer(b,'<f2').reshape(-1,4).astype('f')
        assert np.isfinite(x).all()
        return x
    a=data('W')
    row=out[i]={}
    for k in 'HR':
        b=data(k)
        assert np.array_equal(a[:,3],b[:,3])
        delta=b[:,:3]-a[:,:3]
        err=np.abs(delta).max(1)
        row[k]=dict(peak=float(err.max()),changed=int((err>0).sum()),temp=float(abs(last[k]-delta).max()) if i else None)
        last[k]=delta
(ev/'images.json').write_text(json.dumps(out))
