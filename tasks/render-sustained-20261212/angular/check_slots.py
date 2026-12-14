"""Check omitted ball/direction pairs, even when the other balls fully occlude a ray."""
from pathlib import Path
import hashlib
from slots import slots
src=Path(__file__).with_name('confirm.py').read_text()
exec(src[:src.index("m=shaders()")])
def test_slots(code):
    s=inspect('M',code)
    s=once(s,'uint skipped=0u;', 'bool listed=false;uint4 ballCols=uint4(0u);uint skipped=0u;')
    s=once(s,'skipped=(~activeCols)&255u;', 'skipped=(~activeCols)&255u;listed=true;ballCols=byColumn;')
    i=s.index('float3 newE=E')
    part=s[i:]
    part=once(part,'vis*=select(float2(1.f),', '''if(listed){
                uint eligible=(ballCols[ix&3]>>(ix>=4?16u:0u))&65535u;
                if((eligible&(1u<<index))==0u && any((t>0.f)&(t2<r2)&(block>0.f)))miss=true;
               }
               vis*=select(float2(1.f),''')
    return s[:i]+part
m=shaders()['M']
test=dict(U=test_slots(slots(m,False)),J=test_slots(slots(m,True)))
cases=['base','cross','end','open','lift','soft','restore']
body=src[src.index('s=once(swift('):src.index('verify(ev,work)')]
i=body.index('let j=')
j=body.index('        if pose=="lift"')
body=body[:i]+'''let j=pose=="cross" ? 6:(pose=="end" ? 11:4)
        var frameBalls=Array(repeating:V.zero,count:16)
        for id in 0..<10 {
            let start:Float = pose=="open" ? -0.83:-0.735
            let pitch:Float = pose=="open" ? 0.25:0.06
            let spacing:Float = pose=="open" ? 0.19:0.06
            let x=Float(id/5)*pitch+start+Float(j)*0.05
            let z=Float(id%5-2)*spacing
            frameBalls[id]=V(x,z,0.028575,0.85)
        }
'''+body[j:]
exec(body)
reader=(here10/'verify_columns.py').read_text()
exec(reader[reader.index('def verify('):reader.index('if __name__')].replace("set('MPC')","set('UJ')").replace('confirm.json','slots.json'))
verify(ev,work)
