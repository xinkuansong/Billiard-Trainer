"""Compare the second sampled camera and separate the input, issue and compositor timestamps."""
import json,sys,hashlib
from pathlib import Path
h=Path(__file__).resolve().parent
root=Path(sys.argv[1])
rows=[]
for mode,ev in [('control',root),('isolated',root/'isolated/evidence')]:
    load=lambda k:json.loads((h/mode/(k+'.json')).read_bytes())
    b=load('blocked')
    r=load('reads')
    m=load('metrics')
    w=load('window')
    source=(ev/'T1/motion.json').read_bytes()
    assert r['sha']==m['motion']==w['motion']==hashlib.sha256(source).hexdigest()
    e=json.loads(source)['events']
    def of(k):return [v for v in e if v['k']==k]
    origin=of('pan41')[0]['t']
    ms=lambda t:round(1000*(t-origin),6)
    f=r['frames'][1]
    sub,=[s for s in of('submit')if s['seq']==f['seq']]
    cam,=[s for s in of('will')if sub['start']<=s['t']<=sub['encoded']]
    assert b['eyes'][1]['will']==ms(cam['t']) and b['eyes'][1]['eye']==f['eye']==[2]
    i=of('input')[1]
    pan,=[v for v in of('pan41')if v['pan']==i['pan']]
    assert i['pose'][12:15]==cam['pose'][12:15]
    assert len(cam['pose'])==len(i['pose'])==16
    assert f['issue']<f['write']<f['firstRead']<f['nextWrite']
    # Only repeated values observed in the same property stream. No assumption about initial state.
    changes=sorted((ms(x['t']),x['name'])for x in of('ui44')if x['name']in ('busy','ready') and origin<=x['t']<of('release')[0]['t'])
    edges={curr[0]for prev,curr in zip(changes,changes[1:])if curr[1]==prev[1]=='busy'}
    left=0
    repeated=[]
    for page in w['pages']:
        t=page['t']
        if page['busy']==page['total']>0 and sum(left<=x<t for x in edges)==page['total']:
            repeated.append(t)
        left=t
    reads=[q['firstRead'] for q in r['frames']]
    assert all(reads)
    r6=lambda x:round(x,6)
    rows.append(dict(mode=mode,sha=r['sha'],seq=f['seq'],direction=i['aim'],delta=i['delta'],
        committedPose=i['pose'],sampledPose=cam['pose'],sample=ms(pan['stamp']),callback=ms(pan['t']),
        request=f['issue'],sampled=ms(cam['t']),surfaceWrite=f['write'],read=f['firstRead'],
        sampleToRead=r6(f['firstRead']-ms(pan['stamp'])),writeToRead=r6(f['firstRead']-f['write']),
        firstReadTimes=reads,firstReadGaps=[r6(y-x)for x,y in zip(reads,reads[1:])],
        appPresented=f['on'],firstGap=b['gaps'][0],onlyRepeatedBusy=repeated,
        countOnlyRepeatedBusy=len(repeated),countRepeatedBusyEarly=sum(t<90 for t in repeated)))
same={k:rows[0][k]==rows[1][k]for k in ['direction','committedPose','sampledPose','delta']}
(h/'second.json').write_text(json.dumps(dict(same=same,details=rows),indent=1)+'\n')
print(same)
for d in rows:print({k:v for k,v in d.items()if k not in ['committedPose','sampledPose','firstGap','onlyRepeatedBusy']})
