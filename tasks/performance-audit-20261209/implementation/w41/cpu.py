"""Group on-CPU samples by stack. Categories can overlap. Never attribute an unsampled gap to a leaf."""
import sys
from pathlib import Path
from collections import Counter
from xml.etree import ElementTree as ET
from history import read,digest,json
out=Path(__file__).resolve().parent/'native'
r=read(out/'window.json')
c=read(out/'chain.json')
o=read(out/'order.json')
p=Path(sys.argv[1])/'time-profile.xml'
assert digest(p)==r['main']['sha'] and r['run']==c['run']==o['run']
tree=ET.parse(p)
ids={v.get('id'):v for v in tree.iter() if v.get('id')}
def at(v):return ids[v.get('ref')] if v.get('ref') else v
peak=max(r['native']['layer'],key=lambda a:a['ms'])
counts=Counter()
adjacent=[]
names=['GraphHost.flushTransactions','BTShotInstrumentColumn','DailyTemplateHeader','FreePlayView.','RB::','GraphicsContext','AimCloseup','updateUIView','powerBar','dailyPaletteBall','CA::Transaction','legalTargetKeys','AngleSceneView.']
stacks=Counter()
probe=Counter()
inside=[]
for row in tree.iter('row'):
    t=round(int(at(row[0]).text)/1e6-sum(c['originBoundsMs'])/2,6)
    if not 0<t<o['release']:continue
    thread=at(row[1]).get('fmt','')
    if not (thread.startswith('Main Thread') and thread.endswith('pid: '+str(c['pid'])+')')):continue
    stack=[at(v).get('name','?')for v in at(row[-1])]
    if peak['start']-1<t<peak['end']+1:adjacent.append(dict(t=t,stack=stack))
    for k in names:counts[k]+=any(k in n for n in stack)
    counts['all']+=1
    if any(x['start']<t<x['end'] and x['ms']>1 for x in r['native']['layer']):inside.append(t)
    if any('MobileTableRendering.isEnabled' in n for n in stack) and any('environment.getter' in n for n in stack):
        probe['all']+=1
        probe['firstUntilSecond']+=t<o['inputs'][1]['enter']
        probe['duringReflection']+=any('refreshRoomReflectionProbe' in n for n in stack)
        probe['duringCloth']+=any('applyClothColor' in n for n in stack)
    if any('refreshRoomReflectionProbe' in n for n in stack):probe['allReflection']+=1
    if any('updateUIView' in n for n in stack):
        app=next((n for n in stack if any(k in n for k in ('AngleSceneView','RoomPreferences','CameraRig','AngleTrainingScene','FreePlayView','Coordinator.'))),'other')
        stacks[app]+=1
print(counts,stacks.most_common(6))
(out/'main.json').write_text(json.dumps(dict(run=c['run'],sha256=digest(p),interval=[0,o['release']],counts=counts,debugGate=probe,insideEncodes=inside,updateUIView=stacks,adjacent=adjacent),indent=2,ensure_ascii=False)+'\n')
