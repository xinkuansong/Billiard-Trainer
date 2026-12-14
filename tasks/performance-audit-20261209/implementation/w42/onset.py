"""Highlight thread-state boundaries around the first two draws in the System Trace only."""
from pathlib import Path
from xml.etree import ElementTree as et
import json,sys,hashlib
from collections import Counter
h=Path(__file__).resolve().parent
p=Path(sys.argv[1])
q=json.loads((h/'alignment.json').read_bytes())
d=json.loads((h/'blocked.json').read_bytes())
assert d['run']==q['run']==Path((p/'run.txt').read_text().strip()).name
ev=Path((p/'run.txt').read_text().strip())/'evidence'
e=json.loads((ev/'T1/motion.json').read_bytes())['events']
rows=lambda k:[r for r in e if r['k']==k]
z=rows('pan41')[0]['t']
ms=lambda t:round((t-z)*1e3,6)
a,b=d['gaps'][0]['a'],d['gaps'][0]['b']
y=rows('input')[:5]
onset=[]
for r in y:
    pan,=[t for t in rows('pan41') if t['pan']==r['pan']]
    cm,=[t for t in rows('span')if t['name']=='cameraCommit' and pan['t']<=t['t']<=t['end']<=r['t']]
    onset.append(dict(pan=pan['pan'],enter=ms(pan['t']),commit=ms(cm['end']),stamp=ms(pan['stamp'])))
assert hashlib.sha256((p/'time-profile.xml').read_bytes()).hexdigest()==d['sha']['time-profile']
tree=et.parse(p/'time-profile.xml')
idx={v.get('id'):v for v in tree.iter()if v.get('id')}
def at(v):return idx[v.get('ref')]if v.get('ref')else v
profile=[]
for row in tree.iter('row'):
    t=round(int(at(row[0]).text)/1e6-sum(q['origin'])/2,6)
    if not a<=t<b or at(row[1]).get('fmt')!=q['thread']:continue
    stack=[at(f).get('name','?')for f in at(row[-1])]
    app=[s for s in stack if any(k in s for k in ['FreePlayView.','AngleSceneView.','DailyTemplateHeader','PositionPlayViewModel.','MobileTableRendering.','BTShotInstrumentColumn','AimCloseup','PoolBallFace','AngleTrainingScene.','CameraRig.'])]
    profile.append(dict(t=t,flush=any('GraphHost.flushTransactions' in v for v in stack),ca=any('CA::Transaction::commit()' in v for v in stack),app=app[:3],leaf=stack[:2]))
assert len(profile)==d['gaps'][0]['cpu']['samples']
iq=[i for i in d['blocked'] if i['imageQueue']]
assert len(set(x['stack']for x in iq))==1
assert all(x['switch'] and x['resume']and sum(y['a']<=x['start']<x['end']<=y['inner']for y in d['roots'])==1 for x in iq)
assert abs(sum(d['all']['states'].values())-q['release'])<.00001
pk=d['peak']
end=rows('after')[0]
tail=rows('input')[-1]
answer=dict(run=q['run'],onset=onset,firstRefresh=[ms(x['t'])for x in rows('tick41')[:4]],gap1=d['gaps'][0],gap1Samples=profile,peak=pk,
    queueStack=d['stacks'][iq[0]['stack']],peakSleeps=[round(x['end']-x['start'],6)for x in iq if pk['a']<=x['start']<x['end']<=pk['b']],
    totalSleeps=len(iq),totalMs=d['all']['queueMs'],withSleep=sum(bool(r['sleeps']) for r in d['roots']),roots=len(d['roots']),
    surfaces=Counter(r['write']['surface']for r in d['roots']),solveDeliveryMs=sum(i['ms'] for i in d['solveWait']),solveOverlapMs=sum(i['queueMs'] for i in d['solveWait']),
    aim=tail['aim'],settled=end['direction'],diff=[[i,x,y] for i,(x,y)in enumerate(zip(tail['pose'],end['pose'],strict=True)) if x!=y])
(h/'onset.json').write_text(json.dumps(answer,indent=1,ensure_ascii=False)+'\n')
print(onset)
print('first CPU blocks',[round(x['t'],1)for x in profile if x['flush']])
print('labels',[(round(s['t'],1),s['app'][0][:90])for s in profile if s['app']])
print('gap1 roots',[(x['a'],x['b'])for x in d['roots'] if a<x['a']<b])
