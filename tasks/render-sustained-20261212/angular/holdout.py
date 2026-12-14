"""Same ten moving balls and same low camera, shifted along the bed. T pays for selection."""
from pathlib import Path
body=Path(__file__).with_name('motion.py').read_text()
body=body.replace("P=fastColumns(v['M']),X=separate(parent),Q=v['Q'],L=parent","T=parent,L=parent").replace("MPXQL","MTL")
body=body.replace('a=src.index("order=', '''src=src.replace('(frame<12 ? State("edge",0).camera:cameraWorld)','State("edge",0).camera')
src=src.replace('states.append(State(frame<12 ? "rail":"moving",j).values.withUnsafeBytes{Data($0)})',"""var stream=Array(repeating:V.zero,count:16)
            for id in 0..<10 {
                let start:Float = frame<12 ? -0.98:0.50
                let x=Float(id/5)*0.25+start+Float(j)*0.009
                let z=Float(id%5)*0.19-0.38+Float(j)*0.005
                stream[id]=V(x,z,0.028575,0.85)
            }
            let data=stream.withUnsafeBytes{Data($0)}
            try need(preferColumns(hook.matrices[4].inverse,data)==(frame<12),"selection")
            states.append(data)""")
src=src.replace('count==24,"stale view"', 'count==12,"stale view"')
s=once(s,'let capturedBalls = try buffer("balls")',(here10/'select.swift').read_text()+'let capturedBalls = try buffer("balls")')
s=once(s,'let pipe=pipes[current=="discard" ? "W":current]!', 'let pipe=pipes[current=="T" ? (preferColumns(camera[1],balls) ? "M":"W"):current]!')
s=s.replace('if cpu || gpu || current=="T" {','if cpu || gpu {')
a=src.index("order=''')
if globals().get('incidence',False):
    body=body.replace("M=v['M'],T=parent,L=parent","U=slots(v['M'],False),J=slots(v['M'],True),L=parent")
    body=body.replace("MTL","UJL")
    body=body[:body.index("s=once(s,'let pipe=")]+body[body.index('a=src.index("order=',body.index("s=once(s,'let pipe=")):]
exec(body)
