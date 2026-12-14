"""Matched native callback comparison. Never use the previous direct renderer data for timing."""
import sys,json,statistics
from pathlib import Path
from gesture import read,sha,ms,stats
h=Path(__file__).resolve().parent
d=Path(sys.argv[1]).resolve()
r=read(d/'state.json')
assert r['status']=='matched' and [s['hosts']for s in r['samples']]==[15,0]
if not (d/'pipeline.json').exists():
    # The real-gesture adapter needs its source in the parent directory. Here the
    # fixed-callback record is already in the same directory as its trace exports.
    source=(h/'join.py').read_text().replace("d.parent/'state.json'","d/'state.json'")
    source=source.replace("raw['received']-.10","sample['inputs'][0]['planned']-.04")
    source=source.replace("a=edit(a,\"sample['inputs'][0]['planned']-.04\",\"sample['inputs'][0]['planned']-.04\")","")
    source=source.replace("exec(compile(s,str(f)",'''s=s.replace("    k=f['idx']", "    k=f['idx'] + sum(1 for t in ds if t['n']<f['n'])")
s=s.replace("q.e['release']", "q.e['samples'][-1]['release']")
exec(compile(s,str(f)''')
    exec(compile(source,str(h/'join.py'),'exec'),{'__file__':str(h/'join.py')})
p=read(d/'pipeline.json')
a=read(d/'display.json')
assert sha(d/'state.json')==a['raw']==p['source']
out=dict(pid=r['pid'],source=a['raw'],display=sha(d/'display.json'),pipeline=sha(d/'pipeline.json'),env=r['environment'],end=r['end'])
assert r['native'] and not r['direct'] and r['msaa'] and r['rate']==60
def diff(a,b):return sorted(k for k in set(a)|set(b) if a.get(k)!=b.get(k))
b,c=r['samples']
out['fields']={k:diff(b[k],c[k])for k in ['before','pressed','after']}
out['mismatches']={}
for x,y in zip(b['inputs'],c['inputs'],strict=True):
    keys=[k for k in diff(x,y) if k not in ['planned','sent','arrival','begin','end']]
    if keys:out['mismatches'][x['index']]=keys
chain={z['k']:z for z in p['rows']}
origin=a['frames'][0]['will']
pairs={}
for name,segment in zip(['cached','baseline'],[b,c],strict=True):
    ix=segment['inputs']
    assert len(ix)==51 and segment['accepted']==r['deltas']
    start=ix[0]['planned']
    z=ms(start,origin)
    window=ms(segment['release'],start)
    seen={};dual={};sw=[];active=[];notJoined=[];conflicts=[];zeros=[]
    for i,f in enumerate(a['frames'],1):
        if f['n']!=segment['n'] or f['will']>segment['release']:continue
        q=chain.get(i)
        if not q or q['candidates']!=1:notJoined.append(f['idx']);continue
        assert q['table']==f['cmd']
        if q['appMatch']==False:conflicts.append(f['idx'])
        if q['appMatch']==None:zeros.append(f['idx'])
        elapsed=round(q['swap']-z,4)
        ids=[j+1 for j,e in enumerate(ix)if e['pose']==f['m'] and e['end']<=f['will']]
        stable=f['m']==f['didM']and f['p']==f['didP']and f['m'][12:15]==f['p'][12:15]
        if elapsed>window:continue
        sw.append(elapsed)
        if elapsed<=1400:active.append(elapsed)
        if len(ids)!=1 or not stable:continue
        k=ids[0]
        row=dict(frame=f['idx'],input=k,shown=elapsed,fromPlan=round(elapsed-ms(ix[k-1]['planned'],start),4),
                 after=round(elapsed-ms(ix[k-1]['end'],start),4),age=q['age'],matched=q['appMatch'])
        seen.setdefault(k,row)
        if q['appMatch']:dual.setdefault(k,row)
    times=[round(y-x,4)for x,y in zip(sw,sw[1:])]
    out[name]=dict(accepted=len(ix),env=segment['env'],rest=segment['rest'],hosts=segment['hosts'],
                   current=segment['after'].get('current'),complete=segment['after'].get('complete'),
                   unreconciled=notJoined,conflicts=conflicts,zeroReceipt=zeros,frames=len(sw),during1400=len(active),
                   visible=len(seen),dual=len(dual),long=[t for t in times if t>25],first=list(seen.values())[:4],
                   firstDual=list(dual.values())[:2],ids=list(seen),dualIDs=list(dual),
                   producer=stats(ms(x['sent'],x['planned'])for x in ix),
                   mainQueue=stats(ms(x['arrival'],x['sent'])for x in ix),callback=stats(ms(x['end'],x['arrival'])for x in ix))
    pairs[name]=seen,dual
for j,key in enumerate(['system','dual']):
    old,new=pairs['baseline'][j],pairs['cached'][j]
    both=sorted(k for k in set(old)&set(new) if k not in out['mismatches'] and b['inputs'][k-1]['aim']==c['inputs'][k-1]['aim'])
    rows=[dict(input=k,old=old[k],new=new[k],gain=round(old[k]['fromPlan']-new[k]['fromPlan'],4))for k in both]
    out[key]=dict(shared=both,baselineOnly=sorted(set(old)-set(new)),cachedOnly=sorted(set(new)-set(old)),
                  gain=stats(z['gain']for z in rows),earlier=sum(z['gain']>8.33 for z in rows),later=sum(z['gain']< -8.33 for z in rows),
                  oldLag=stats(z['old']['fromPlan']for z in rows),newLag=stats(z['new']['fromPlan']for z in rows))
    (d/(key+'-shared.json')).write_text(json.dumps(rows,indent=1)+'\n')
(h/'controlled.json').write_text(json.dumps(out,indent=1)+'\n')
print(out['fields'],out['mismatches'],out['dual'])
