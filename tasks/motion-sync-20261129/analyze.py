import json, math, statistics, sys
from pathlib import Path

def q(a,p):
 a=sorted(a);return a[min(len(a)-1,int((len(a)-1)*p))] if a else None

def distance(a,b):return math.sqrt(sum((x-y)**2 for x,y in zip(a,b)))

def angle(a,b):return math.atan2(math.sin(b-a),math.cos(b-a))
rows=json.load(open(sys.argv[1]));result=[]
for r in rows:
 f=r['frames'];w=[v for v in f if .8<v['wall']<4.2];pairs=list(zip(w,w[1:]));dt=[b['renderTime']-a['renderTime'] for a,b in pairs];yaw=[math.atan2(v['camera'][8],v['camera'][10]) for v in w]
 dy=[angle(a,b) for a,b in zip(yaw,yaw[1:])];moving=[i for i,(a,b) in enumerate(pairs) if abs(math.cos((b['wall']-.5)*math.pi/2))>.35]
 repeated=sum(abs(dy[i])<1e-6 for i in moving)
 gaps=[v for v in dt if v>1.5/60]
 inp=r['inputs'];lat=[v['actual']-v['scheduled'] for v in inp]
 simultaneous=sum(distance(a['ball'],b['ball'])>1e-5 and abs(dy[i])>1e-6 for i,(a,b) in enumerate(pairs))
 d={'simultaneousMovingPairs':simultaneous,'run':r['run'],'mode':r['mode'],'frames':len(f),'measuredFrames':len(w),'dtMedianMs':q(dt,.5)*1000,'dtP95Ms':q(dt,.95)*1000,'dtMaxMs':max(dt)*1000,'gapsOver25ms':len(gaps),'cameraRepeatedMovingPairs':repeated,'movingPairs':len(moving),'ballTravelM':sum(distance(a['ball'],b['ball']) for a,b in zip(f,f[1:])),'ballModelPresentationMaxM':max(distance(v['ball'],v['ballModel']) for v in f),'cameraYawStepP95Degrees':q([abs(v)*180/math.pi for v in dy],.95),'inputLateP95Ms':q(lat,.95)*1000 if lat else None,'simTimeMax':max(v['simTime'] for v in f)}
 result.append(d)
Path(sys.argv[2]).write_text(json.dumps(result,indent=2));print(json.dumps(result,indent=2))
