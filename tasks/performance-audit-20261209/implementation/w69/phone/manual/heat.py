"""Offline causal limits for the two same-phone manual sessions. No rerun, no heat or power extrapolation."""
from pathlib import Path
import sys, json, statistics
d=Path(sys.argv[1]);o=Path('output');e=o/'local-test-runs'
def load(p):return json.loads(p.read_bytes())
def evidence(run):return e/run/'evidence'
base=evidence('4d1d40a86764491cab4cecf64f8e8b20')
prev=evidence('15def2abdd8c42d79e70bcacd78ae8b5')
new=evidence('a42bd8826a2941e1883f06e21c6ebaf0')
a=load(o/'performance-w69-phone-20261214/landscape/device/manual/state.json')
b=load(d.parent/'new-table/state.json')
oldSrc=load(base/'before.json');newSrc=load(new/'before.json')
assert oldSrc==newSrc
oldSrc.update(load(prev/'delta.json'));newSrc.update(load(new/'delta.json'))
assert oldSrc.keys()==newSrc.keys()
diffs=sorted(k for k in oldSrc if oldSrc[k]!=newSrc[k])
assert [Path(k).name for k in diffs]==['AngleSceneView.swift','CameraRig.swift','PositionPlayViewModel.swift']
start,end=a['samples'][0],b['samples'][0]
assert all(a[k]==b[k] for k in a if k not in ('pid','arm','entryState','guardState','samples','stamp','tick'))
assert all(start[k]==end[k] for k in start if k not in ('t','nodes','level'))
assert all(start['nodes'][k][12:15]==end['nodes'][k][12:15] for k in start['nodes'])
h=load(d/'latest.json')
chunks=next((d/'chunks').rglob('000000.json')).parent
files=[chunks/('%06d.json'%i) for i in range(h['seq']+1)]
ev=[x for f in files for x in load(f)['events']]
actions=load(d/'actions.json');s=load(d/'readings.json')
st=load(d/'summary.json');ww=st['windows']; t0=actions[1]['t'];t1=actions[-1]['t']
thermal=next(x['t']for x in s if x['thermal']==1)
power=next(x['t']for x in s if x['level']<.8)
times=sorted(set(x['t']for x in ev if x['kind']=='shown' and x['t']>0))
def n(a,b):return sum(a<=t<b for t in times)
def total(a,b,types):
    spans=[(max(a,w['start']),min(b,w['end']))for w in ww if w['phase']in types and w['end']>a and w['start']<b]
    return sum(y-x for x,y in spans),sum(n(x,y)for x,y in spans)
def part(a,b):
    shots,frames=total(a,b,['stroke','rolling'])
    rolls,balls=total(a,b,['rolling'])
    return dict(seconds=b-a,positive=n(a,b),perSecond=n(a,b)/(b-a),shotsSeconds=shots,share=shots/(b-a),
                shotFrames=frames,shotsFPS=frames/shots,rollingSeconds=rolls,rollingFPS=balls/rolls)
def status(t):
    w=next(w for w in ww if w['phase']in ('stroke','rolling')and w['start']<=t<w['end'])
    return dict(seconds=t-t0,stage=w['phase'],shot=w['shot'])
stroke=[w for w in ww if w['phase']=='stroke']
changes=dict(sameFilesBaseline=len(oldSrc),changed=diffs,thermal=[start['thermal'],end['thermal']],initialLevels=[start['level'],end['level']],
    sameNative=a['native'],resolution=a['size'],hdr=a['hdr'],msaa4=a['msaa'],sha=a['ready69']['shas'],brightness=start['brightness'],
    differentNodeTransforms=[k for k in start['nodes']if start['nodes'][k]!=end['nodes'][k]],centersSame=True,poseSame=True,
    beforeHeat=part(t0,thermal),afterHeat=part(thermal,t1),active=part(t0,t1),heatStep=status(thermal),batteryStep=status(power),
    idleFirst=dict(seconds=t0-s[0]['t'],positive=n(s[0]['t'],t0)),
    afterOneSecond=dict(seconds=s[-1]['t']-t1-1,positive=n(t1+1,s[-1]['t'])),
    firstAbove75ms=sum(w['firstMs']>=75 for w in stroke),medianFirstMs=statistics.median(w['firstMs'] for w in stroke),
    committedBlocks=len(files),dataBytes=sum(f.stat().st_size for f in files),presentedCallbacks=sum(x['kind']=='shown'for x in ev),
    powerWithoutDisplay=sum(w['phase']=='power'and w['frames']==0 for w in ww))
print(json.dumps(changes,indent=1))
(d/'heat.json').write_text(json.dumps(changes,indent=1)+'\n')
