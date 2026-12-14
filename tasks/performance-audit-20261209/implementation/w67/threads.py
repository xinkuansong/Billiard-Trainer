"""Resolve actual render worker switches and blocked backtraces at identical ticks, not nearby CPU samples."""
import json,sys,hashlib,collections
from pathlib import Path
from xml.etree import ElementTree as et
h=Path(__file__).resolve().parent
p=Path(sys.argv[1])
timeline=json.loads((h/'timeline.json').read_bytes())
origin=timeline['origin']
workers={q['thread'] for q in timeline['rows']}
def ms(ns):return (ns-origin)/1e6
sha={}
def table(n):
    f=p/(n+'.xml')
    with f.open('rb') as fp:sha[n]=hashlib.file_digest(fp,'sha256').hexdigest()
    tree=et.parse(f)
    index={v.get('id'):v for v in tree.iter() if v.get('id')}
    def at(v):return index[v.get('ref')] if v.get('ref') else v
    cols=[c.text for c in tree.find('.//schema').findall('col/mnemonic')]
    ti=cols.index('thread')
    for r in tree.iter('row'):
        w=at(r[ti]).get('fmt')
        if w not in workers:continue
        t=int(at(r[0]).text)
        if ms(t)>timeline['stop']+1200:continue
        yield (w,t),dict(zip(cols,map(at,r))),at
ev=collections.defaultdict(set)
for key,r,_ in table('context-switch'):ev[key].add(r['event'].get('fmt'))
bt={}
for k,r,at in table('context-switch-sample'):
    if r['thread-state'].get('fmt')!='Blocked' or not len(r['backtrace']):continue
    names=[at(v).get('name','?')for v in r['backtrace']]
    assert bt.get(k,names)==names
    bt[k]=names
stacks=[]
data={w:[] for w in workers}
for (w,t),r,_ in table('thread-state'):
    end=t+int(r['duration'].text)
    if ms(end)<0:continue
    state=r['state'].get('fmt')
    rec=dict(a=ms(t),b=ms(end),state=state)
    if state=='Blocked':
        stack=bt.get((w,t),[])
        if stack not in stacks:stacks.append(stack)
        rec.update(stack=stacks.index(stack),blocked='Blocked'in ev[w,t],resumed='Runnable'in ev[w,end],
                   wake=r['made-runnable-by-thread'].get('fmt'))
    data[w].append(rec)
for w,rows in data.items():
    rows.sort(key=lambda x:x['a'])
    assert all(x['b']<=y['a'] for x,y in zip(rows,rows[1:]))
    print(w,len(rows),collections.Counter(r['state']for r in rows))
cost=collections.Counter()
for rows in data.values():
    for r in rows:
        if r['state']=='Blocked':cost[r['stack']]+=max(0,min(r['b'],950)-max(200,r['a']))
for code,n in cost.most_common(8):print(code,round(n,2),stacks[code][:9])
(h/'threads.json').write_text(json.dumps(dict(source=sha,origin=origin,states=data,stacks=stacks),ensure_ascii=False,separators=(',',':'))+'\n')
