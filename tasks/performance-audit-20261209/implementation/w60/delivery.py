"""Join W60 to actual built-in display swaps with W59 rules. Keep ambiguous, zero and unmatched evidence."""
from callbacks import h,old,modes,ms,stats,read,sha
from pathlib import Path
import json,sys
d=Path(sys.argv[1]).resolve()
r=read(d/'state.json')
obs=read(h/'observed.json')
assert r['status']=='matched' and sha(d/'state.json')==obs['source']
if not (d/'pipeline.json').exists():
    # Join all samples as one trace, using the unique event IDs for the clock alignment.
    path=old.parent/'w51'
    link=(path/'link.py').read_text().replace("w51checks","w60checks")
    link=link.replace("events=sorted(raw['frames'],","events=sorted(raw['frames']+raw['prep'],")
    # Instruments inserts thousands separators in the displayed POI message.
    link=link.replace("int(fmt(m,'message').split(' ')[-1])","int(fmt(m,'message').split(' ')[-1].replace(',', ''))")
    link=link.replace("sample['release']+.28","sample['release']+.50")
    exec(compile(link,str(path/'link.py'),'exec'),{})
    display=(path/'display.py').read_text()
    display=display.replace("exec((Path(__file__).parent/'link.py').read_text().split('frames=[]')[0])","exec(prefix)")
    exec(compile(display,str(path/'display.py'),'exec'),dict(prefix=link.split('frames=[]')[0]))
    path=old.parent/'w54/pipeline.py'
    pipeline=path.read_text().replace("p=read(d/'pan.json')","p=dict(sha=sha(d/'state.json'),pid=q.n)")
    pipeline=pipeline.replace("d/'direct.json'","d/'state.json'")
    pipeline=pipeline.replace("    k=f['idx']", "    k=f['idx'] + sum(1 for t in ds if t['n']<f['n'])")
    pipeline=pipeline.replace("q.e['release']", "q.e['samples'][-1]['release']")
    pipeline=pipeline.replace("    assert abs(rel(targetEnd)-p['rows'][k-1]['end'])<.05","    assert targetEnd and abs(q.stamp(f['gpuEnd'])-targetEnd)<2")
    exec(compile(pipeline,str(path),'exec'),dict(__file__=str(path)))
p=read(d/'pipeline.json')
a=read(d/'display.json')
assert p['source']==a['raw']==obs['source']
chain={q['k']:q for q in p['rows']}
origin=a['frames'][0]['will']
out=dict(source=obs['source'],pipeline=sha(d/'pipeline.json'),display=sha(d/'display.json'),pid=r['pid'])
for name,s in zip(modes,r['samples'],strict=True):
    x=s['inputs']
    z=x[0]['planned']
    zero=ms(origin,z)
    end=ms(s['release'],z)
    seen={};dual={};bad=[];conflict=[];rows=[];missing=[]
    for k,f in enumerate(a['frames'],1):
        if f['n']!=s['n'] or f['will']>s['release']:continue
        y=chain.get(k)
        if not y or y['candidates']!=1:
            bad.append(f['idx']);continue
        assert y['table']==f['cmd']
        if y['appMatch']==False:conflict.append(f['idx'])
        if y['appMatch'] is None:missing.append(f['idx'])
        ids=[v['index']for v in x if v['pose']==f['m'] and v['end']<=f['will']]
        same=f['m']==f['didM'] and f['p']==f['didP'] and f['p'][12:15]==f['m'][12:15]
        j=ids[0] if same and len(ids)==1 else None
        row=dict(frame=f['idx'],input=j,old=f['m']==s['before']['camera'],stable=same,matched=y['appMatch'],passes=y['passes'],late=y['miss'],
                 **{k:round(y[k]+zero,5) for k in ['will','submit','end','compEnd','targetRefresh','swap']})
        rows.append(row)
        if j:
            v=x[j-1]
            for tag,field in [('fromPlan','planned'),('fromCallback','arrival'),('fromComplete','end')]:
                row[tag]=round(row['swap']-ms(v[field],z),4)
            if row['swap']<=end:
                seen.setdefault(j,row)
                if y['appMatch']:dual.setdefault(j,row)
    shown=[e for e in rows if e['swap']<=end]
    gaps=[round(b['swap']-a['swap'],4)for a,b in zip(shown,shown[1:])]
    active=[e for e in shown if e['swap']<=1400]
    a0=out[name]=dict(hosts=s['hosts'],zeroReceipts=missing,conflicts=conflict,unpaired=bad,displayed=len(shown),
           earlyFrames=rows[:4],strictCount=len(seen),strictDual=len(dual),ids=list(seen),dualIDs=list(dual),
           until1400=len(active),heldBeforeEnd=end,finalSeen=len(x)in seen,firstTwo=[seen.get(1),seen.get(2)],
           firstBoth=[dual.get(1),dual.get(2)],over25=[g for g in gaps if g>25],
           lag=stats(v['fromPlan']for v in seen.values()),steady=stats(v['fromCallback']for v in seen.values() if v['will']>300))
    (d/(name+'.json')).write_text(json.dumps(rows,indent=1)+'\n')
    print(name,'unmatched/conflicts',bad,conflict,'zero',missing,'new',len(seen),'long',a0['over25'])
    for q in rows[:4]:print(*(q[k]for k in ['frame','input','old','will','end','compEnd','swap','fromPlan']if k in q))
for name in ('wake','both'):
    oldrows=read(d/'original.json')
    newrows=read(d/(name+'.json'))
    pair=out['original-vs-'+name]={}
    for dual in (False,True):
        def select(rows,condition):
            a={}
            for v in rows:
                if v['input'] and v['swap']<=out[condition]['heldBeforeEnd'] and (not dual or v['matched']):
                    a.setdefault(v['input'],v)
            return a
        b=select(oldrows,'original');c=select(newrows,name)
        keys=sorted((set(b)&set(c))-set(obs[name]['differingInputs'])-set(obs['original']['differingInputs']))
        diff=[round(b[k]['fromPlan']-c[k]['fromPlan'],4)for k in keys]
        answer=dict(shared=keys,gains=diff,originalOnly=sorted(set(b)-set(c)),trialOnly=sorted(set(c)-set(b)),
                  earlier=sum(v>8.33 for v in diff),later=sum(v< -8.33 for v in diff),gain=stats(diff))
        pair['dual' if dual else 'system']=answer
        print(name,'dual',dual,len(keys),answer['earlier'],answer['later'],answer['gain'])
(h/'results.json').write_text(json.dumps(out,indent=1)+'\n')
