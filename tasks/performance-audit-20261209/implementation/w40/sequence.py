"""Correlate only the two existing system samples, without simulating a changed input."""
import json,sys
from pathlib import Path
from collections import Counter
from xml.etree import ElementTree as ET
h=Path(__file__).resolve().parent
def read(p):return json.loads(p.read_text())
def rows(p):
    tree=ET.parse(p)
    refs={v.get('id'):v for v in tree.iter() if v.get('id')}
    def at(v):return refs[v.get('ref')] if 'ref' in v.attrib else v
    for node in tree.iter('node'):
        cols=[v.text for v in node.findall('schema/col/mnemonic')]
        assert cols
        for r in node.findall('row'):
            yield dict(zip(cols,map(at,r))),at
results={}
for arm,dst in zip(['T1','G1'],map(Path,sys.argv[1:])):
    root=h.parent/'w39' if arm=='T1' else h
    j=read(root/'system.json')
    base=sum(j['originBoundsMs'])/2
    sysms=lambda e:round(int(e.text)/1e6-base,6)
    ev=Path((dst/'run.txt').read_text().strip())/'evidence'
    assert j['run']==ev.parent.name
    local=read(ev/'T1/motion.json')['events']
    pick=lambda k:[r for r in local if r['k']==k]
    origin=pick('arrival')[0]['src']
    ms=lambda t:round(1000*(t-origin),6)
    frames=j['frames']
    pulse=[sysms(v['timestamp']) for v,_ in rows(dst/'display-vsyncs-interval.xml') if -18<sysms(v['timestamp'])<140 and v['display-name'].get('fmt')=='Built-In Display 1']
    positive=sorted(set(t for t in pulse if t>0))
    entries=[]
    for f in frames:
        sub,=[v for v in pick('submit')if v['seq']==f['seq']]
        will,=[v for v in pick('will') if sub['start']<=v['t']<=sub['encoded']]
        entries.append(dict(seq=f['seq'],eye=f['eye'],issued=ms(sub['issued']),will=ms(will['t']),swap=f['display'],vsync=positive.index(f['display'])+1))
    inputs=[]
    for r,z in zip(pick('input'),pick('arrival')):
        commit,=[v for v in pick('span') if v['name']=='cameraCommit' and r['start']<=v['t']<=v['end']<=r['end']]
        inputs.append(dict(post=ms(z['src']),enter=ms(z['t']),commit=ms(commit['end'])))
    rec=dict(pulses=positive,frames=entries,inputs=inputs)
    if arm=='G1':
        begin,=pick('begin40')
        rset=read(h/'G1-memory.json')
        planned=read(ev/'T1/residency40.json')['resources']
        exact=sorted(v['bytes'] for v in planned)
        assert exact==sorted(int(r['allocation-size']) for r in rset['setResources'] if r['label']=='Wake40.bound')
        wire=[dict(bytes=int(at(r['event-label'].find('size-in-bytes')).text),t=sysms(r['start']),duration=int(r['duration'].text)/1e6)
              for r,at in rows(dst/'metal-driver-event-intervals.xml') if r['event-type'].text=='Wire Memory' and r['process'].get('fmt','').endswith('('+str(j['pid'])+')') and
              0<sysms(r['start'])<frames[0]['driver'][0]]
        rec['earlyWire']=wire
        rec['request']=[ms(begin['t']),ms(begin['end'])]
        rec['sameByteGroup']=sorted(r['bytes'] for r in wire if r['t']<frames[0]['appCommit'])==exact
    else:
        a,b=frames[0]['driver']
        thread,=[v['thread'].get('fmt') for v,_ in rows(dst/'metal-driver-intervals.xml') if sysms(v['start'])==a and v['event-label'].get('fmt','').startswith('Wake39-')]
        samples=[(sysms(v['time']),v['thread-state'].text,v['stack'].tag) for v,_ in rows(Path(sys.argv[3])/'time-profile.xml') if a<=sysms(v['time'])<=b and v['thread'].get('fmt')==thread]
        rec['cpu']=samples
    results[arm]=rec
    print(arm,entries,inputs[:3],rec.get('earlyWire'),rec.get('sameByteGroup'),Counter(r[-1]for r in rec.get('cpu',[])))
(h/'sequence.json').write_text(json.dumps(results,indent=2,ensure_ascii=False)+'\n')
