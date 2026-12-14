"""Independent double-precision audit of recorded corner-3 contact normals.

CAD centres/ranges below are from buildCornerJawGeometries. Verify producer
hashes before applying this audit to another source revision or geometry.
"""
from pathlib import Path
import hashlib, json, math

root=Path(__file__).resolve().parents[2]
source=root/'output/frozen-direct-strike-20261103'
out=root/'output/frozen-normal-audit-20261103'
out.mkdir(exist_ok=True)
manifest=json.loads((source/'source-manifest.json').read_text())
files=['TableGeometry.swift','CollisionDetector.swift','EngineNumerics.swift',
       'CollisionResolver.swift','Han2005CushionModel.swift','BTPhysicsConstants.swift']
matches={name:hashlib.sha256((root/'QiuJi/Core/Physics'/name).read_bytes()).hexdigest()
         ==manifest['QiuJi/Core/Physics/'+name] for name in files}
assert all(matches.values()), matches
arcs={50:((1.1671106,.740),(270,315)),51:((1.375,.5321106),(135,180))}
contacts=[]
rows=json.loads((source/'direct.json').read_text())['rows']
for row in rows:
    if row['angleDegrees']!=0: continue
    for event in row['events']:
        if event.get('cushion') not in arcs: continue
        center,bounds=arcs[event['cushion']]
        frame=min(row['frames'],key=lambda f:abs(f['t']-event['t']))
        assert abs(frame['t']-event['t'])<1e-6
        delta=[frame['p'][i]-center[i] for i in range(2)]
        distance=math.hypot(*delta)
        normal=[x/distance for x in delta]
        angle=math.degrees(math.atan2(delta[1],delta[0]))%360
        before=[f for f in row['frames'] if f['t']<event['t']][-1]
        dot=lambda v:sum(x*y for x,y in zip(v,normal))
        contacts.append(dict(speed=row['cueSpeed'],time=event['t'],arc=event['cushion'],
            position=frame['p'],normal=normal,recordedNormal=event['normal'],
            normalError=math.hypot(*(normal[i]-event['normal'][i] for i in range(2))),
            separationMM=(distance-(.105+.028575))*1000,
            endpointMarginDeg=min(angle-bounds[0],bounds[1]-angle),
            precedingFrameVn=dot(before['v']),outgoingVn=dot(frame['v'])))
assert len(contacts)==49
assert all(c['normalError']<1e-6 and c['endpointMarginDeg']>0
           and c['precedingFrameVn']<0 and c['outgoingVn']>0 for c in contacts)
# The recorder follows makeBallCushionKiss, which adds the existing 1 µm spacer.
assert all(abs(c['separationMM']-.001)<.0002 for c in contacts)
summary=dict(contacts=len(contacts),sourceMatches=matches,
    maxNormalError=max(c['normalError'] for c in contacts),
    minEndpointMarginDeg=min(c['endpointMarginDeg'] for c in contacts),
    separationMM=[min(c['separationMM'] for c in contacts),max(c['separationMM'] for c in contacts)],
    maxPrecedingFrameVn=max(c['precedingFrameVn'] for c in contacts),
    minOutgoingVn=min(c['outgoingVn'] for c in contacts),
    inputSHA256=hashlib.sha256((source/'direct.json').read_bytes()).hexdigest())
(out/'contacts.json').write_text(json.dumps(contacts,indent=2))
(out/'summary.json').write_text(json.dumps(summary,indent=2))
print(json.dumps(summary,indent=2))
