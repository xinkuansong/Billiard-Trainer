"""Offline W40 driver analysis. Match allocations by exact bytes for *candidates* only."""
import sys,collections,json,hashlib,xml.etree.ElementTree as ET
from pathlib import Path
h=Path(__file__).resolve().parent
variant=sys.argv[1]
w=Path(sys.argv[2])
x=Path(sys.argv[3]) if len(sys.argv)>3 else w
base=h.parent/'w39' if variant=='T1' else h
sysdata=json.loads((base/'system.json').read_text())
origin=sum(sysdata['originBoundsMs'])/2
pid=sysdata['pid']
assert Path((w/'run.txt').read_text().strip()).name==sysdata['run']
def table(schema):
    p=w/(schema+'.xml')
    if not p.exists():p=x/p.name
    tree=ET.parse(p)
    cache={e.get('id'):e for e in tree.iter() if e.get('id') is not None}
    def at(e):return cache[e.get('ref')] if 'ref' in e.attrib else e
    for n in tree.iter('node'):
        cols=[e.text for e in n.findall('./schema/col/mnemonic')]
        if not cols:continue
        for row in n.findall('row'):
            r=dict(zip(cols,[at(z) for z in row]))
            data={k:v.text for k,v in r.items()}
            data['ts']=round(int(r[cols[0]].text)/1e6-origin,6)
            if 'duration' in r:data['stop']=round(data['ts']+int(r['duration'].text or 0)/1e6,6)
            for key in ['process','thread','event-label','label']:
                if key in r:data[key]=r[key].get('fmt',r[key].text)
            if schema=='metal-driver-event-intervals' and data['event-type']=='Wire Memory':
                data['wire']=int(at(r['event-label'].find('size-in-bytes')).text)
            yield data
def own(schema):
    return [r for r in table(schema) if (r['process'] or '').endswith('('+str(pid)+')')]
alloc=own('metal-resource-allocations')
labels={r['object-id']:r['label']for r in table('metal-object-label') if r['pid']==str(pid)}
memory=own('metal-current-allocated-size')
wired=list(table('metal-wired-sysmem-level-interval'))
events=own('metal-driver-event-intervals')
cmds=own('metal-driver-intervals')
rsets=own('metal-residency-set-interval')
allocs=own('metal-residency-set-resource-event')
def mib(n):return round(n/1048576,6)
def level(rows,field,t):
    r,=[r for r in rows if r['ts']<=t<r['stop']]
    return mib(int(r[field]))
def summary(group):
    return dict(count=len(group),sumMiB=mib(sum(r['wire'] for r in group)),ms=round(sum(int(r['duration']) for r in group)/1e6,6))
def wire(a,b,thread=None):
    vs=sorted([r for r in events if r['event-type']=='Wire Memory' and r['ts']>=a and r['stop']<=b and (not thread or r['thread']==thread)],key=lambda r:r['ts'])
    if thread:assert all(u['stop']<=v['ts'] for u,v in zip(vs,vs[1:]))
    return vs
def allocations(a,b):
    changes=collections.Counter((r['event-type'],r['resource-type'],int(r['resource-size'] or 0)) for r in alloc if a<=r['ts']<b)
    return [dict(kind=k,resource=t,bytes=size,count=count) for (k,t,size),count in changes.items()]
live={}
for r in sorted(alloc,key=lambda e:e['ts']):
    if r['ts']>=0:break
    if r['event-type']=='Allocation':live[r['resource-id']]=r
    elif r['event-type']=='Deallocation':live.pop(r['resource-id'],None)
bySize=collections.defaultdict(list)
for r in live.values():bySize[int(r['resource-size'] or 0)].append(r)
res=dict(run=sysdata['run'],pid=pid,liveAtWake=len(live),alloc120=allocations(0,120),wire120=summary(wire(0,120)),
         frames=[],levels=[],sizes=[],residency=[r for r in rsets if r['ts']>-2000],setResources=[r for r in allocs if r['ts']>-2000])
for i,f in enumerate(sysdata['frames']):
    name='Wake39-'+str(f['seq'])
    cmd,=[r for r in cmds if r['event-label'].startswith(name+' (')]
    a,b=cmd['ts'],cmd['stop']
    assert [a,b]==f['driver']
    hits=wire(a,b,cmd['thread'])
    result=summary(hits)
    assert (result['count'],result['ms'])==(f['wireCount'],f['wireMs'])
    res['frames'].append(dict(seq=f['seq'],start=a,stop=b,**result))
    if i==0:
        res['allocBeforeFirstCommit']=allocations(0,f['appCommit'])
        res['wireBeforeDriver']=summary(wire(0,a))
        res['wireIds']=collections.Counter(r['resource-id'] for r in hits)
        groups=collections.defaultdict(list)
        for r in hits:groups[r['wire']].append(r)
        for size,vs in sorted(groups.items(),key=lambda p:-summary(p[1])['ms']):
            possible=bySize[size]
            ids=[r['resource-id'] for r in possible]
            res['sizes'].append(dict(bytes=size,**summary(vs),possible=collections.Counter(r['resource-type'] for r in possible),
                  shapes=sorted(set(r['event-label'].partition(' (')[2] for r in possible if r['resource-type']=='Texture')),
                  names=[labels[v] for v in ids if v in labels],candidateIDs=ids if len(ids)<=12 else []))
for t in [-1500,-500,0,res['frames'][0]['start'],res['frames'][0]['stop'],120,500,1000]:
    res['levels'].append(dict(t=t,app=level(memory,'current-allocated-size',t),device=level(wired,'bytes',t)))
print(variant,res['frames'],res['allocBeforeFirstCommit'],res['alloc120'],res['wire120'])
print(res['levels'])
for row in res['sizes'][:8]:print(row['bytes'],row['count'],row['ms'],row['possible'],row['shapes'])
(h/(variant+'-memory.json')).write_text(json.dumps(res,ensure_ascii=False,indent=2)+'\n')
