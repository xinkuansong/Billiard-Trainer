"""Check which UI backing surface was in the last compositor input before each long encoding.
This is a correlation against composed output, not a release fence or a sampled wait stack.
"""
from xml.etree import ElementTree as ET
from pathlib import Path
from history import read,digest,json
import sys,re
from collections import Counter
p=Path(sys.argv[1])
out=Path(__file__).resolve().parent/'native'
w=read(out/'window.json')
c=read(out/'chain.json')
base=sum(c['originBoundsMs'])/2
roots=w['native']['layer']
pool={r['surface']for r in roots}
def table(name):
    file=p/(name+'.xml')
    assert digest(file)==w['native']['sha'][name]
    tree=ET.parse(file)
    ids={v.get('id'):v for v in tree.iter() if v.get('id')}
    fields=[x.text for x in tree.findall('./node/schema/col/mnemonic')]
    for row in tree.iter('row'):
        r=dict(zip(fields,[ids[v.get('ref')] if v.get('ref') else v for v in row]))
        t=round(int(row_value(r))/1e6-base,6)
        if -500<t<1550:yield t,r
def row_value(r):return next(iter(r.values())).text
def n(r,k):return int(r[k].text)
def fmt(r,k):return r[k].get('fmt',r[k].text)
def cmd(r):return n(r,'cmdbuffer-id'),n(r,'gpu-submission-id')
io={}
for t,r in table('metal-io-surface-access'):
    io.setdefault(cmd(r),[]).append(r)
swaps=sorted((t,n(r,'surface-id'),n(r,'swap-id'))for t,r in table('display-surface-swap') if fmt(r,'display-name')=='Built-In Display')
comp=[]
for t,r in table('metal-gpu-intervals'):
    if fmt(r,'channel-name')!='Fragment':continue
    m=re.match(r'Read Surface: ([0-9 ]+) -> Write Surface: ([0-9]+) ',fmt(r,'event-label'))
    if not m:continue
    dest=int(m[2])
    if not any(d==dest for _,d,_ in swaps):continue
    src=pool.intersection(map(int,m[1].split()))
    if not src:continue
    sid,=src
    seg,=[n(q,'segment-id') for q in io[cmd(r)] if n(q,'surface-id')==sid and n(q,'access-type')==0]
    assert any(n(q,'surface-id')==dest and n(q,'access-type')==1 and n(q,'segment-id')==seg for q in io[cmd(r)])
    comp.append(dict(start=t,end=round(t+n(r,'duration')/1e6,6),cmd=hex(cmd(r)[0]),segment=seg,src=sid,dest=dest))
# Keep adjacent-swap matches separate. With queued frames a pass can precede another
# destination's swap. Also examine the interval since this particular destination
# was last swapped, rejecting ambiguous or overwritten candidates.
timeline=[]
for (prev,_,_),(t,dest,key) in zip(swaps,swaps[1:]):
    baseline=max((s for s,d,_ in swaps if s<t and d==dest),default=prev)
    hits=[x for x in comp if x['dest']==dest and baseline<=x['start']<x['end']<=t]
    timeline.append(dict(at=t,swap=key,dest=dest,adjacent=[x for x in hits if x["start"]>=prev],layer=hits[0]['src'] if len(hits)==1 else None,passes=hits))
matches=[]
for r in roots:
    prior=max((x for x in timeline if x['at']<=r['start']),key=lambda x:x['at'])
    following=[x for x in timeline if r['start']<x['at']<=r['end']]
    matches.append(dict(cmd=r['cmd'],surface=r['surface'],before=prior['layer'],swapBefore=prior['at'],ms=r['ms'],
                        during=[[x['layer'],x['at']]for x in following]))
print('pool',pool,'successive rotation',sum(a['surface']==b['surface']for a,b in zip(roots,roots[3:])),len(roots)-3)
print('sequence',[(x['at'],x['layer'])for x in timeline if -53<x['at']<205])
print(Counter(('long' if m['ms']>1 else 'short',m['surface']==m['before'],len(m['during']),bool(m['during'] and m['during'][-1][0]!=m['surface'])) for m in matches))
print('nulls',sum(x['layer']==None for x in timeline),[x for x in matches if x['ms']>1 and (x['surface']!=x['before'] or not x['during'])][:4])
(out/'reuse.json').write_text(json.dumps(dict(run=c['run'],pool=sorted(pool),timeline=timeline,encoding=matches),indent=1)+'\n')
