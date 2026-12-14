"""Match the new trace to its own gesture and command spans, never to W41's clock."""
from pathlib import Path
from xml.etree import ElementTree as et
import json,sys,hashlib,re,collections
home=Path(__file__).resolve().parent
dst=Path(sys.argv[1])
ev=Path((dst/'run.txt').read_text().strip())/'evidence'
read=lambda p:json.loads(p.read_bytes())
def sha(p):
    with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def tables(name):
    tree=et.parse(dst/(name+'.xml'))
    index={v.get('id'):v for v in tree.iter() if v.get('id')}
    cols=[c.text for c in tree.findall('./node/schema/col/mnemonic')]
    def at(x):return index[x.get('ref')] if x.get('ref') else x
    for node in tree.iter('node'):
        yield [dict(zip(cols,map(at,r)))for r in node.findall('row')]
def fmt(r,k):return r[k].get('fmt',r[k].text or '')
status=read(ev/'T1/done.json')
pid=status['pid']
events=read(ev/'T1/motion.json')['events']
def rows(k):return [p for p in events if p['k']==k]
pans=rows('pan41')
assert status['status']=='complete' and pans[0]['state']==1 and pans[-1]['state']==3 and not rows('failed')
z=pans[0]['t']
def ms(t):return round((t-z)*1000,6)
release=ms(rows('release')[0]['t'])
tracks=[]
for data in tables('os-signpost'):
    track=[(int(r['time'].text),fmt(r,'message'),fmt(r,'thread')) for r in data if r['name'].text=='WakeFrame' and fmt(r,'process').endswith('('+str(pid)+')')]
    if track:tracks.append(track)
assert tracks and all(t==tracks[0] for t in tracks)
marks=rows('mark')
assert len(tracks[0])==len(marks)==len(rows('issued'))
bounds=[]
for m,(t,msg,thread) in zip(marks,tracks[0]):
    assert msg=='seq '+str(m['seq'])
    bounds.append([t/1e6-ms(m[k]) for k in ('end','t')])
lo,hi=max(x[0]for x in bounds),min(x[1]for x in bounds)
assert 0<=hi-lo<.01
base=(lo+hi)/2
def tm(r):return round(int(r['start'].text)/1e6-base,6)
def stop(r):return round(tm(r)+int(r['duration'].text)/1e6,6)
print('pid',pid,'main',tracks[0][0][2],'marks',len(marks),'origin',base,'release',release)
items=[]
for data in tables('metal-application-intervals'):
    items.extend(r for r in data if fmt(r,'thread')==tracks[0][0][2] and 0<=tm(r)<release)
roots=[]
for r in items:
    if not fmt(r,'event-label').startswith('RBLayer ('):continue
    inner,=[v for v in items if fmt(v,'event-label').startswith('root-layer (') and v['cmdbuffer-id'].text==r['cmdbuffer-id'].text]
    roots.append(dict(start=tm(r),end=stop(r),cmd=fmt(r,'cmdbuffer-id'),inner=tm(inner),innerEnd=stop(inner)))
assert roots and len(set(x['cmd']for x in roots))==len(roots)
requests=[dict(seq=r['seq'],at=ms(r['t'])) for r in rows('issued')if 0<ms(r['t'])<release]
solves=[dict(gen=r['gen'],end=ms(r['end']),receive=ms(r['received']))for r in rows('solve')if 0<ms(r['end'])<release]
print('roots',len(roots),sorted(roots,key=lambda x:x['start']-x['end'])[:3])
print('requests',requests[:5])
print('delivery',solves[:3])
result=dict(run=ev.parent.name,pid=pid,thread=tracks[0][0][2],origin=[lo,hi],marks=len(marks),release=release,inputs=len(rows('input')),requests=requests,
    roots=roots,solves=solves,sha={n:sha(dst/(n+'.xml'))for n in ['os-signpost','metal-application-intervals']},motionSha=sha(ev/'T1/motion.json'))
(home/'alignment.json').write_text(json.dumps(result,indent=1,ensure_ascii=False)+'\n')
