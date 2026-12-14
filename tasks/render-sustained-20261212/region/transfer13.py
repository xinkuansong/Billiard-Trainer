"""Offline audit of transfer and frame pacing, using existing A16 and Mac evidence."""
from pathlib import Path
import json,hashlib,statistics as st
base=Path(__file__).resolve().parent
sources={}
def get(key):
    data=(base.parent/(key+'.json')).read_bytes()
    sources[key]=hashlib.sha256(data).hexdigest()
    return json.loads(data)
mac=get('response/combined')['results']
run=get('response/live/report')
area=get('response/coverage')
variants={key:get(key+'/device') for key in ['response','grid','integral']}
def compact(v):
    d={k:v[k] for k in ['gain','noise','passed','ms']}
    d['p95Above60HzMs']=v['ms']['B']['p95']-1000/60
    d['threshold']=max(5.,2*v['noise'])
    return d
av={k:{h:compact(v[h]) for h in ('first','third')} for k,v in variants.items()}
mac={k:v['gpu']['AJ']['gain'] for k,v in mac.items() if 'AJ' in v.get('gpu',{})}
rows={}
for pose in ('third','first'):
    groups=rows[pose]=[]
    for i in [1,2]:
        a,b=[run['runs'][k+str(i)][pose] for k in 'AB']
        assert a['enabled']==b['enabled']==run['pairs'][pose][i-1]['pose']==72
        def diff(k):return b[k]-a[k]
        extra=diff('activeMs')
        cpu=diff('sumCPU')
        wall=72*(b['apiMs']['mean']-a['apiMs']['mean'])
        delay=diff('totalDelayMs')
        assert abs(extra-wall-delay)<1
        group=dict(pair=i,extraMs=extra,mainQueueDelayMs=delay,cpuWithinCallMs=cpu,
                   otherWithinCallMs=wall-cpu,unassignedMs=extra-wall-delay,
                   mainQueueFraction=delay/extra,rates=[{k:v[k] for k in ['activeMs','draws','newPoseDraws','samePoseDraws','cameraRate','observedHz','presented']} for v in [a,b]],
                   extraPresented=diff('presented'),extraSame=diff('samePoseDraws'),extraChanged=diff('newPoseDraws'))
        groups.append(group)
        print(pose,i,*(round(group[k],2) for k in ['extraMs','mainQueueDelayMs','cpuWithinCallMs','otherWithinCallMs','extraPresented','extraSame','extraChanged']),[round(v['cameraRate'],2) for v in (a,b)])
# Sensitivity calculation only. Deliberately do not convert green pixels to GPU cycles.
frac={k:[area[k][t]['fraction'] for t in ('30','50','70','90')] for k in rows}
ratio=[x/y for x,y in zip(frac['first'],frac['third'])]
signal=av['response']['first']['gain']/av['response']['third']['gain']
print('area ratio',ratio,'gain ratio',signal)
(base/'transfer13.json').write_text(json.dumps(dict(sources=sources,macMotionGainPercent=mac,a16=av,areaFraction=frac,firstToThirdAreaRatio=ratio,firstToThirdGainRatio=signal,live=rows),indent=1,allow_nan=False)+'\n')
# Mac and A16 use exactly the same sources and coefficient bytes in this one experiment.
import numpy as np
def verified(job,name):
    root=Path('output/local-test-runs')/job
    data=(root/'evidence'/name).read_bytes()
    manifest=json.loads((root/'run.json').read_bytes())['evidence_sha256']
    assert hashlib.sha256(data).hexdigest()==manifest[name]
    return data
mjob=get('response/combined')['run']
pad=variants['response']
recipe=json.loads(verified(pad['run'],'payload.json'))
for k,v in recipe['inputs'].items():
    assert hashlib.sha256(verified(mjob,k)).hexdigest()==v
assert hashlib.sha256(b''.join(verified(mjob,k) for k in ['response.bin','plane.bin','W30-joint.surface'])).hexdigest()==recipe['blob']
for k in ['third','first']:
    shader=pad[k]['shader']
    assert [shader[a] for a in ['A','B','data']]==[recipe['inputs']['W30-base.surface'],recipe['inputs']['W30-joint.surface'],recipe['blob']]
green={}
for key in mac:
    bgra=verified(mjob,key+'-a.bgra8')
    assert hashlib.sha256(bgra).hexdigest()==json.loads(verified(mjob,key+'.json'))['frames'][0 if key=='W30-spread' else 11]['a']
    p=np.frombuffer(bgra,np.uint8).reshape(1640,2360,4)
    g=p[:,:,1].astype('i2')-np.maximum(p[:,:,0],p[:,:,2])
    green[key]=[float((g>=t).mean()) for t in [30,50,70,90]]
print('Mac original green proxy',green)
file=base/'transfer13.json'
out=json.loads(file.read_bytes())
out.update(macOriginalFrame=green,macRun=mjob,a16Run=pad['run'],verifiedProgram=recipe)
file.write_text(json.dumps(out,indent=1,allow_nan=False)+'\n')
