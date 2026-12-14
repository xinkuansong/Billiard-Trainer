"""Trace actual delivered UIPan callbacks through aim, camera commit, render sampling and screen swap."""
import json,sys,hashlib
from pathlib import Path
from collections import Counter
from xml.etree import ElementTree as ET
from history import cpu,read,digest
home=Path(__file__).resolve().parent
stage=Path(sys.argv[1])
out=home/stage.name
ev=Path((stage/'run.txt').read_text().strip())/'evidence'
prior=Path(sys.argv[2])
d=read(ev/'T1/motion.json')['events']
def events(k):return [x for x in d if x['k']==k]
def one(rows):
    x,=rows
    return x
def span(n,a,b):
    return [r for r in events('span') if r['name']==n and a<=r['t']<=r['end']<=b and r['main']]
pans=events('pan41')
end=events('return41')
inputs=events('input')
z=pans[0]['t']
def ms(v):return round(1e3*(v-z),6)
f=read(out/'T1.json')
assert f['run']==ev.parent.name and f['sha256']['T1/motion.json']==digest(ev/'T1/motion.json')
assert not events('failed') and not events('arrival')
before,after=[one(events(n)) for n in ('before','after')]
orig,new=[read(p/'before.json')for p in (prior,ev)]
changed=[k for k in orig.keys()|new.keys() if k.startswith(('CuePhys/','CuePhys.xcodeproj/','Packages/')) and orig.get(k)!=new.get(k)]
same=[p for p in ['args.json','Surface.swift','projection.swift','T1/rig.json'] if (read(ev/p)==read(prior/p) if p=='T1/rig.json' else (ev/p).read_bytes()==(prior/p).read_bytes())]
q=read(ev/'T1/config.json')
assert not changed and len(same)==4
assert before['paused'] and not before['playing'] and after['paused'] and not after['playing']
assert all(r['first'] and r['candidate'] and r['free'] and r['pointOfView'] and r['viewport'] and r['inWindow'] and r['surface38']
           and r['visible'] and r['stick'] and r['balls']==5 and r['detail']=='full' for r in [before,after])
assert after['complete'] and after['finalMatch'] and not after['pending']
assert after['direction']==[inputs[-1]['aim'][k]for k in [0,2]]
diff=[dict(element=k,input=l,settled=r) for k,(l,r)in enumerate(zip(inputs[-1]['pose'],after['pose'])) if l!=r]
assert len(inputs[-1]['pose'])==len(after['pose'])==16
assert all((r['w'],r['h'],r['format'],r['samples'])==(2360,1640,81,4) and not r['main'] for r in events('get'))
assert all(x['fps']==60 and x['playing'] and x['enabled'] and x['delta']!=0 for x in inputs)
assert len(pans)==len(end) and [r['i']for r in inputs]==list(range(len(inputs)))
inputRows=[]
for i,r in enumerate(inputs,1):
    a=one(x for x in pans if x['pan']==r['pan'])
    b=one(x for x in end if x['pan']==r['pan'])
    assert a['t']<=r['t']<=b['t']
    n=one(span('nudgeP01TableFreeAim',a['t'],b['t']))
    c=one(span('cameraCommit',n['t'],r['t']))
    p=one(span('requestLiveTrajectoryPreview',n['t'],r['t']))
    inputRows.append(dict(i=i,pan=a['pan'],stamp=ms(a['stamp']) if a['stamp']>0 else None,enter=ms(a['t']),
        begin=ms(n['t']),preview=ms(p['t']),commit=ms(c['end']),aimRecorded=ms(r['t']),returned=ms(b['t']),delta=r['delta']))
sysdata=read(out/'system.json') if (out/'system.json').exists() else None
print('counts',len(inputs),len(pans),f['counts'])
print('onset',inputRows[:3])
pulses=[]
if sysdata:
    assert sysdata['pid']==f['status']['pid'] and sysdata['run']==f['run']
    origin=sum(sysdata['originBoundsMs'])/2
    tree=ET.parse(stage/'display-vsyncs-interval.xml')
    ids={v.get('id'):v for v in tree.iter() if v.get('id')}
    def at(v):return ids[v.get('ref')] if v.get('ref') else v
    cols=[x.text for x in tree.findall('./node/schema/col/mnemonic')]
    for row in tree.iter('row'):
        r=dict(zip(cols,map(at,row)))
        t=round(int(r['timestamp'].text)/1e6-origin,6)
        if 0<t<250 and r['display-name'].get('fmt')=='Built-In Display 1':pulses.append(t)
    pulses=sorted(set(pulses))
    cost=cpu(stage/'time-profile.xml',origin,sysdata['pid'],inputRows[0]['returned'],inputRows[1]['enter'])
    print('main',cost['interval'],cost['counts'])
else:cost=None
ordered=[]
for idx,x in enumerate(f['frames']):
    seq=x['seq']
    sub=one(s for s in events('submit')if s['seq']==seq)
    w=one(s for s in events('will') if sub['start']<=s['t']<=sub['encoded'])
    matches=[i for i,r in enumerate(inputs,1)if r['pose']==w['pose']]
    row=dict(seq=seq,issue=x['issue'],drawable=x['ready'],will=ms(w['t']),eye=x['eye'],exact=matches,gpu=x['gpu'],on=x['shown'])
    for name in ('enter','commit','stamp'):
        row[name+'AtIssue']=max((r['i'] for r in inputRows if r[name]!=None and r[name]<=x['issue']),default=0)
        row[name+'AtSample']=max((r['i'] for r in inputRows if r[name]!=None and r[name]<=row['will']),default=0)
    if sysdata and idx<len(sysdata['frames']):
        frame=sysdata['frames'][idx]
        assert seq==frame['seq']
        row.update(swap=frame['display'],pulse=pulses.index(frame['display'])+1)
    ordered.append(row)
print('frames',ordered[:4])
result=dict(lastPoseDiff=diff,poseCheck='FAIL' if diff else 'PASS',run=f['run'],sha=f['sha256']['T1/motion.json'],sourceChanged=changed,same=same,config=q,before=before,after=after,
    start=ms(one(events('down41'))['t']),touch=ms(one(events('down41'))['stamp']),release=ms(one(events('release'))['t']),
    counts=Counter(x['k'] for x in d),frames=ordered,inputs=inputRows,pulses=pulses,main=cost,
    pan=[dict(pan=r['pan'],t=ms(r['t']),stamp=ms(r['stamp']) if r['stamp']>0 else None,state=r['state']) for r in pans])
(out/'order.json').write_text(json.dumps(result,indent=2,ensure_ascii=False)+'\n')
# Keep the strict rejection after preserving independently usable timing evidence.
assert after['pose']==inputs[-1]['pose'] and after['direction']==[inputs[-1]['aim'][k]for k in [0,2]]
