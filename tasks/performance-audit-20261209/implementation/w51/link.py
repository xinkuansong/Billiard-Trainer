"""Join the same process's SceneKit poses, drawable calls, Metal submissions and system swaps.
Read-only on the original records. A missing or ambiguous link stays missing.
"""
from pathlib import Path
import json,math,hashlib,sys,collections,statistics,re
from xml.etree import ElementTree as ET
dst=Path(sys.argv[1])
source=dst/'state.json'
raw=json.loads(source.read_bytes())
pid=raw['pid']
def rows(name):
    tree=ET.parse(dst/(name+'.xml'))
    cache={e.get('id'):e for e in tree.iter() if e.get('id')}
    def ref(e):return cache[e.get('ref')] if e.get('ref') else e
    cols=[e.text for e in tree.find('.//schema').findall('col/mnemonic')]
    for node in tree.iter('node'):
        for r in node.findall('row'):yield dict(zip(cols,map(ref,r)))
def fmt(r,k):return r[k].get('fmt',r[k].text or '')
def val(r,k):return int(r[k].text) if r[k].text else None
def own(r):return fmt(r,'process').endswith('('+str(pid)+')')
events=sorted(raw['frames'],key=lambda r:r['id'])
def kind(f):return [r for r in events if r['event']==f]
shown={r['id']:r['time'] for r in kind('shown')}
marks=[r for r in rows('os-signpost') if own(r) and fmt(r,'subsystem')=='com.youbilliards.w51checks' and fmt(r,'message').startswith('id ') and fmt(r,'emit-location').startswith('FollowFrames51.observe')]
# POI also appears in the general signpost track. Only collapse exact same-process twins.
marks=list({(val(m,'time'),fmt(m,'thread'),fmt(m,'message')):m for m in marks}.values())
assert len({fmt(m,'message') for m in marks})==len(marks)
threads={}
spans=[]
for m in marks:
    i=int(fmt(m,'message').split(' ')[-1])
    threads[i]=fmt(m,'thread')
    e=next(r for r in events if r['id']==i)
    spans.append((val(m,'time')*1e-9-e['time'],val(m,'time')*1e-9-e['start']))
lo=max(x[0] for x in spans)
hi=min(x[1] for x in spans)
base=(lo+hi)*0.5
print('alignment',pid,len(marks),len(kind('will'))+len(kind('did')),round((hi-lo)*1e6,4),file=sys.stderr)
assert 0<=hi-lo<0.00005 and len(marks)==len(kind('will'))+len(kind('did'))
def t(r,k='start'):return val(r,k)*1e-9-base
def end(r):return t(r)+val(r,'duration')*1e-9
def index(name,key,where=lambda r:True):
    d=collections.defaultdict(list)
    for r in rows(name):
        if where(r):d[val(r,key)].append(r)
    return d
writes=index('metal-io-surface-access','cmdbuffer-id',lambda r:val(r,'access-type')==1 and val(r,'pid')==pid)
presents=index('ca-client-present-request','cmdbuffer-id')
chains=index('metal-object-dependency-chain-display','root-id')
displays=index('displayed-surfaces-interval','connection-UUID')
swaps=index('display-surface-swap','timestamp')
vsync=set(val(r,'timestamp') for r in rows('display-vsyncs-interval'))
buffers=[]
for c in rows('metal-application-command-buffer-submissions'):
    if not own(c):continue
    cmd=val(c,'cmdbuffer-id')
    for w in writes.get(cmd,[]):
        surf=val(w,'surface-id')
        req=[r for r in presents.get(cmd,[]) if val(r,'surface-id')==surf]
        if len(req)!=1:continue
        seg=val(w,'segment-id')
        seen=[]
        for d in chains.get(seg,[]):
            for dis in displays.get(val(d,'block-id'),[]):
                timestamp=val(dis,'start')
                if val(d,'in-time')!=timestamp:continue
                match=[q for q in swaps.get(timestamp,[]) if val(q,'surface-id')==val(dis,'surface-id')]
                if len(match)==1 and timestamp in vsync:seen.append(t(dis))
        buffers.append(dict(cmd=cmd,thread=fmt(c,"thread"),surface=surf,segment=seg,w=val(w,'width'),h=val(w,'height'),start=t(c),commit=end(c),req=t(req[0],'timestamp'),swaps=sorted(set(seen))))
print('buffers',len(buffers),'sizes',collections.Counter((c['w'],c['h']) for c in buffers).most_common(6),file=sys.stderr)
frames=[]
for sample in raw['samples']:
    n=sample['n']
    pick=lambda k:[r for r in kind(k) if r['n']==n]
    gets,will,did=pick('get'),pick('will'),pick('did')
    print('sample',n,'counts',len(gets),len(will),len(did),'order',[r['event'] for r in events if r['n']==n and r['event']!='shown'][:9],file=sys.stderr)
    for i,w in enumerate(will):
        prev=will[i-1]['time'] if i else sample['inputs'][0]['planned']-.04
        nxt=will[i+1]['start'] if i+1<len(will) else sample['release']+.28
        d=[f for f in did if w['time']<=f['start']<nxt]
        gs=[g for g in gets if (prev<=g['start']<=g['time']<=w['start'] if raw['direct'] else w['start']<=g['start']<=g['time']<=nxt)]
        frame=dict(n=n,idx=i+1,will=w['time'],m=w['m'],p=w['p'],didCount=len(d),getCount=len(gs))
        frames.append(frame)
        if len(d)!=1 or len(gs)!=1:continue
        g=gs[0]
        receipt=shown.get(g['id'])
        frame.update(get=g['start'],ready=g['time'],did=d[0]['time'],didM=d[0]['m'],didP=d[0]['p'],receipt=receipt,drawable=g['drawable'])
        candidates=[c for c in buffers if sorted((c['w'],c['h']))==sorted((g['width'],g['height'])) and c['thread']==threads[w['id']]==threads[d[0]['id']] and max(g['time'],d[0]['start'])<=c['commit']<nxt]
        frame['possible']=len(candidates)
        if len(candidates)==1:
            b=candidates[0];frame.update(b)
            if len(b['swaps'])==1:frame['system']=b['swaps'][0]
    f=[z for z in frames if z['n']==n]
    print('joins',collections.Counter((z.get('possible'),len(z.get('swaps',[]))) for z in f),'receipt mismatches',sum(1 for z in f if z.get('system') and z.get('receipt') and abs(z['system']-z['receipt'])>.00002),file=sys.stderr)
    print('first 3, ms',[[round((z[k]-sample['inputs'][0]['sent'])*1000,3) if z.get(k) else None for k in ('get','will','did','commit','receipt','system')] for z in f[:3]],file=sys.stderr)
assert len(set(z['cmd'] for z in frames if 'cmd' in z))==sum('cmd' in z for z in frames)
results=dict(raw=hashlib.sha256(source.read_bytes()).hexdigest(),pid=pid,offset=base,offsetWidth=hi-lo,frames=frames)
(dst/'joined.json').write_text(json.dumps(results))
