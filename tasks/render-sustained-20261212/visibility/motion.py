"""Separate from timing. Mutate snapshot, poison omitted nodes, compare to direct light."""
from harness import *
def compare(x):
    direct=fetch('P.metal')
    exact=direct[direct.index('// Lanes correspond'):direct.index('// v64ClothNap:')]
    exact=once(exact,'if(diagnosticGlobalQuality)', 'if(shadowPossible)')
    exact=once(exact,'float2 raw=n.x','anyBlock=anyBlock || any(vis<1.f);\n      float2 raw=n.x')
    return x[:x.index('// v64ClothNap:')]+'''
if(!shadowPossible) return float4(0,0,0,2);
float3 testS=S,testE=E;
bool anyBlock=false;
{
'''+exact+'''
    return float4(min(60000.f,abs(testS.x-S.x)*1.e5f),
                  min(60000.f,abs(testE.x-E.x)*1.e5f),
                  float(anyBlock && !diagnosticGlobalQuality),2);
}
}'''
test={k:w for k in ('W','Z','G','D')}
test.update(I=compare(arms['A']),Jx=compare(arms['L']),Bad=w)
cases=['base','moving0','moving5','moving11','cluster0','rail0','rail6','rail11','lift0','fade5','fade11','empty0','fp','low','restore']
s=once(program(test),'mode=="validate" ? ["base"]:["high","rack","fp"]',json.dumps(cases))
s=once(s,'case "empty":break','case "empty","base","fp","low","restore":break')
s=once(s,'let balls=ballsAt(pose=="rack" ? 8:0).withUnsafeBytes{Data($0)}','''let state=State(String(pose.prefix(while:{!$0.isNumber})),Int(pose.filter{$0.isNumber}) ?? 0)
        let balls=state.values.withUnsafeBytes{Data($0)}
        var counts=[String:Int]()''')
s=once(s,'(pose=="high" ? State("high",0).camera:cameraWorld)','(pose=="high" ? State("high",0).camera:state.camera)')
s=once(s,'if cpu {compact(balls,eye,ptr)}','''if cpu {compact(balls,eye,ptr)}
    if cpu || gpu || current=="Z" || current=="Bad" {
        let q=cb.makeComputeCommandEncoder()!
        q.setComputePipelineState(poison)
        var mark=eye
        mark.w=(cpu || pose.hasSuffix("0")) ? -1:1
        q.setBytes(&mark,length:16,index:0)
        q.setTexture(grid,index:0)
        q.dispatchThreads(MTLSize(width:65,height:33,depth:1),threadsPerThreadgroup:square)
        q.endEncoding()
    }''')
s=once(s,'c.dispatchThreads(full,','c.dispatchThreads(current=="Bad" ? MTLSize(width:65,height:33,depth:1):full,')
s=once(s,'hashes[key]=sha(pix)','''hashes[key]=sha(pix)
            if key=="G" || key=="D" {
                counts[key]=Int(ptr[0])
                let ids=Array(UnsafeBufferPointer(start:ptr+1,count:Int(ptr[0])))
                precondition(Set(ids).count==ids.count && ids.allSatisfy{$0<2145})
                counts[key+"Sum"]=ids.reduce(0){$0+Int($1)}
            }''')
s=once(s,'"active":ballsAt(pose=="rack" ? 8:0).filter','"counts":counts,"active":state.values.filter')
validate(s,list(test))
out={}
for pose in cases:
    item=json.loads((ev/(pose+'-validate.json')).read_bytes())
    im=item['images']
    stats=out[pose]={k:item[k] for k in ('counts','active','balls','images')}
    stats['same']=[k for k in ('Z','G','D','Bad') if im[k]==im['W']]
    for k in ['I','Jx']:
        spec,diff,miss,cov=readImage(pose,k)
        valid=cov==2
        stats[k]=dict(pixels=int(valid.sum()),shadowMiss=int((miss>0).sum()))
        for name,x in [('spec',spec),('diffuse',diff)]:
            assert (x>=0).all()
            stats[k][name]=dict(peak=float(x[valid].max()/1e5),over=int((x[valid]>10).sum()),
                peakIncludingEdges=float(x.max()/1e5))
    (ev/'motion.json').write_text(json.dumps(out,indent=2))
    print(pose,stats['same'],stats['counts'],stats['I']['shadowMiss'],stats['Jx']['spec'])
assert out['base']['images']==out['restore']['images']
