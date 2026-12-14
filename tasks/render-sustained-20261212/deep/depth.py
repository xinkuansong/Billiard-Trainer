"""Reproduce the below-table witness with two marker colors at several depths."""
from pathlib import Path
import os,shutil
folder=Path(__file__).resolve().parent
out=Path(os.environ['QIUJI_TEST_EVIDENCE'])
shutil.copyfile(__file__,out/'depth.py')
code=(folder/'handoff.swift').read_text()
code=code.replace('    var marker:Float','    var alt:Float=0\n    var marker:Float')
code=code.replace('testF() {return float4(1,0,1,1);}', 'testF(constant float& alt [[buffer(0)]]) {return float4(1-alt,alt,1,1);}')
code=code.replace('            enc.drawPrimitives','            var col=alt\n            enc.setFragmentBytes(&col,length:4,index:0)\n            enc.drawPrimitives')
code=code[:code.index('    for (key,i)')] + '''    let key="yaw", i=0
    let state=State(key,i)
    show(f,balls,state)
    probe.renderingOrder=1
    s.scene.rootNode.addChildNode(probe)
    _=try t.batch(3)
    func take() throws -> Data {
        SCNTransaction.flush()
        _=try t.frame()
        try need(s.eye.simdTransform==state.camera,"pose")
        return try t.read()
    }
    let orig=try take()
    for level:Float in [0.801,0.7999,0.799,0.798,0.79,0.75] {
        hook.marker=level
        hook.alt=0
        let first=try take()
        hook.alt=1
        let second=try take()
        hook.marker=0
        let restored=try take()
        try need(restored==orig,"restore")
        let delta=residual(orig,first)
        var sample=[[Int]]()
        if delta.count<300 {
            for j in stride(from:0,to:delta.count,by:3) {
                let id=Int(delta[j])
                sample.append([id%width,id/width]+[orig,first,second].flatMap{Array($0[id*4..<(id*4+4)]).map{Int($0)}})
            }
        }
        rows.append(["height":level,"first":difference(orig,first),"color":difference(first,second),"pixels":sample])
    }
    try write(["frames":rows,"sha":sha(orig),"input":state.digest,"calls":hook.entries.count],"audit.json")
    withExtendedLifetime(hook){}
}
'''
(out/'sweep.swift').write_text(code)
base=(folder/'host.py').read_text().replace("(ev/'handoff.swift').read_text()","(ev/'sweep.swift').read_text()")
exec(compile(base,str(folder/'host.py'),'exec'))
