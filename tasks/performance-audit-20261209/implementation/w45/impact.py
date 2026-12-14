"""Distinguish model-driven body evaluation opportunities from actual UI commands.
Group each root between the end of the previous command and the current command.
These are temporal buckets, not dependency edges or a synthetic replay.
"""
from pathlib import Path
from collections import Counter,defaultdict
import json,sys
h=Path(__file__).resolve().parent
role=sys.argv[1]
load=lambda k:json.loads((h/role/(k+'.json')).read_bytes())
b=load('blocked')
w=load('window')
q=load('intervals')
m=load('metrics')
assert w['pid']==b['pid']==m['pid'] and w['motion']==m['motion']
r6=lambda x:round(x,6)
def totals(parts):
    return dict(commands=len(parts),body=sum(row['pages']for row in parts),
        snapshots=sum(row['writes']for row in parts),notified=sum(row['notified']for row in parts),
        asleep=sum(bool(row['queue'])for row in parts),queue=r6(sum(row['queue']for row in parts)))
bucket=defaultdict(list)
rows=[]
prev=0
for part in q['partitions']:
    a=part['start']
    pages=[p for p in w['pages']if prev<=p['t']<a]
    writes=[s for s in w['writes']if prev<=s['at']<a]
    counts=part['preceding']
    assert counts.get('page',0)==len(pages)
    only=sum(p['total']==p['published']>0 for p in pages)
    kind=('no page' if not pages else 'only snapshot groups' if only==len(pages)
          else 'mixed snapshot and other groups' if only else 'other groups')
    s=dict(start=a,end=part['end'],queue=part['queue'],pages=len(pages),
           pageTimes=[p['t']for p in pages],only=only,writes=len(writes),notified=sum(r['published']for r in writes),
           aim=counts.get('aim',0),busy=counts.get('busy',0),total=counts.get('publish',0),kind=kind)
    bucket[kind].append(s)
    rows.append(s)
    prev=part['end']
assert abs(totals(rows)['queue']-b['all']['queueMs'])<1e-5
def snap(rows):
    return dict(count=len(rows),sent=sum(s['published']for s in rows),different=sum(s['changed']for s in rows),
        wallMs=r6(sum(s['stop']-s['at']for s in rows)),maxWall=r6(max((s['stop']-s['at']for s in rows),default=0)))
t1=w['pages'][2]['t']
result=dict(role=role,pid=b['pid'],motion=w['motion'],byThirdPage=snap([s for s in w['writes']if s['at']<t1]),
    early=snap(w['firstSnapshots']),full=snap(w['writes']),byBucket={k:totals(v)for k,v in bucket.items()},allRoots=totals(rows),
    otherPages=w['pageGroups']['allPages']-totals(rows)['body'],roots=rows)
print({k:v for k,v in result.items()if k!='roots'})
(h/role/'impact.json').write_text(json.dumps(result,indent=1)+'\n')
