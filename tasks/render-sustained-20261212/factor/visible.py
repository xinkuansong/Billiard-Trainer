"""Same MSAA pass with geometry-only occluders. Not a production host."""
from lib9 import *
ctx={}
exec((here9/'depth.py').read_text().split('world = np.c_')[0],ctx)
mx=max(int(x.max()) for x in ctx['triangles'].values())+1
assert mx<=len(ctx['pos'])
data={400:ctx['block'](b'MTLBuffer-400-0')[:mx*12]}
for k,t in ctx['triangles'].items():
    if k!=404:data[k]=t.tobytes()
for k,x in data.items():(work/('proxy-'+str(k))).write_bytes(x)
(ev/'proxy.json').write_text(json.dumps({k:sha(x) for k,x in data.items()}))
variants=variants9()
test={k:once(variants.get(k,y8),'return float4(rgb,1);','return float4(rgb,2);') for k in ['W','V','K','H','R','B','F','A']}
s=program(test)
s=once(s,'let raw=try read("camera")',(here9/'blockers.swift').read_text()+'\nlet raw=try read("camera")')
a='let pipe=pipes[current=="discard" ? "W":current]!'
s=once(s,a,'''func silhouettes(){
                e.setRenderPipelineState(blockers)
                e.setDepthStencilState(ds)
                e.setFrontFacing(.counterClockwise)
                e.setVertexBuffer(locations,offset:0,index:0)
                live.withUnsafeBytes{e.setVertexBytes($0.baseAddress!,length:320,index:5)}
                for (id,ib) in indices {
                    if current=="V" && id != 407 {continue}
                    e.setCullMode((id==407 || id==409 || id==410) ? .back:.none)
                    e.drawIndexedPrimitives(type:.triangle,indexCount:ib.length/4,indexType:.uint32,indexBuffer:ib,indexBufferOffset:0)
                }
            }
            if current != "K" {silhouettes()}
            '''+a)
a='e.drawIndexedPrimitives(type:.triangle,indexCount:58830,indexType:.uint32,indexBuffer:buffers[4],indexBufferOffset:0)'
s=once(s,a,a+'\n            if current=="K" {silhouettes()}')
s=once(s,'for k in variants {current=k;t.external=draw;_=try t.batch(12)}','for k in variants {current=k;t.external=draw;_=try t.batch(44)}')
time9(test,s,['low','fp','base','rack'],391214,depth=True)
