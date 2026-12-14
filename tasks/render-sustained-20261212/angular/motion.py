"""Paired alternating low view and 16-ball motion, with duplicate W control."""
from host10 import *
from special import separate,fastColumns
import os
v=shaders()
test=dict(W=parent,M=v['M'],P=fastColumns(v['M']),X=separate(parent),Q=v['Q'],L=parent)
s=swift(test)
src=(here9/'moves.py').read_text()
src=src[src.index("s=once(s,'mode=="):]
src=src.replace('Array(0..<12)+Array((0..<12).reversed())','Array(0..<12)+Array((0..<12).reversed())+Array(12..<24)+Array((12..<24).reversed())')
src=src.replace('for j in 0..<12 {','for frame in 0..<24 {\n            let j=frame%12')
src=src.replace('State("edge",0).camera','(frame<12 ? State("edge",0).camera:cameraWorld)')
src=src.replace('State("roll",j)','State(frame<12 ? "rail":"moving",j)')
src=src.replace('count==12','count==24').replace('tick%24','tick%48').replace('for i in 0..<12','for i in 0..<24').replace('tick=i','tick=(i<12 ? i:i+12)')
src=src.replace('t.batch(72)','t.batch(96)').replace('t.batch(24)','t.batch(48)')
src=src.replace('hashes[key]=hashes[key+"0"]','hashes[key]=hashes[key+"12"]')
src=src.replace('for i in range(12):','for i in range(24):').replace("for k in 'HR':","for k in 'MPXQL':").replace('if i else None','if i%12 else None')
a=src.index("order=['W'")
b=src.index('exec(driverSource[',a)
# Always retain instability, including the baseline.
prior=(here9/'sweep_control.py').read_text()
patch=prior[prior.index("s=once(s,'var tick"):prior.index("''' +code[a:]")]
src=src[:a]+patch+'''
order=[];rng=random.Random(401214)
for j in range(6):
    a=list("MPXQL");rng.shuffle(a)
    z=['W','W']+a[:3]+['W']+a[3:]+['W']
    order.extend([z,z[::-1]])
(ev/'orders.json').write_text(json.dumps(order))
'''+src[b:]
src+='\n'+prior[prior.index('drifts=[]'):].replace("k+'0.rgba'","k+'12.rgba'")
(ev/'motion_source.py').write_text(src)
exec(src)
