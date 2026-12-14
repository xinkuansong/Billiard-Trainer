"""Locate first and second table fragment work relative to other measured activities.
Intervals are Metal trace spans. Never sum overlapping work or infer device clock states.
"""
import sys,json
from pathlib import Path
h=Path(__file__).resolve().parent
sys.path.insert(0,str(h.parent/'w52'))
from trace52 import read,sha,xml,group,val,fmt
t=Path(sys.argv[1])
folder=h/'gate' if t.name=='gate' else h
d=t/'timing'
a=read(folder/'timing.json')
i=read(d/'identity.json')
assert a['identity']==sha(d/'identity.json')
p=d/'metal-gpu-intervals.xml'
assert sha(p)==i[p.name]
g=group(xml(p),'cmdbuffer-id')
result=[]
for r in a['runs']:
    def rel(ns):return round((ns-r['origin'])/1e6,5)
    def intervals(k):
        return sorted((val(x,'start'),val(x,'start')+val(x,'duration')) for x in g[k]if fmt(x,'channel-name')=='Fragment')
    def union(z):
        end=-1
        total=0
        for lo,hi in z:
            total+=max(0,hi-max(end,lo))
            end=max(hi,end)
        return total
    rows=[]
    for f in r['rows'][:3]:
        if not f.get('table'):break
        spans=intervals(f['table'])
        start=rel(spans[0][0])
        stop=rel(spans[-1][1])
        work=union(spans)/1e6
        if 'tableFragMS' in f:assert abs(work-f['tableFragMS'])<.00001
        e=dict(k=f['k'],will=f['will'],submit=f['submit'],fragmentStart=start,fragmentEnd=stop,fragmentUnion=round(work,5),
                fromSubmit=round(start-f['submit'],5),target=f.get('targetRefresh'),swap=f.get('swap'),
                tableEnd=f['end'],compEnd=f.get('compEnd'),compComplete=f.get('compComplete'),miss=f.get('miss'))
        if rows:
            last=rows[-1]['fragmentEnd']
            e['afterPreviousFragment']=round(start-last,5)
            e['submittedBeforePreviousEnd']=round(last-f['submit'],5)
        if e['target'] is not None:
            e['targetMinusTableEnd']=round(e['target']-f['end'],5)
            e['targetMinusCompositeEnd']=round(e['target']-f['compEnd'],5)
        rows.append(e)
        print(r['mode'],*[e.get(k)for k in ['k','submit','fragmentStart','fragmentEnd','fragmentUnion','afterPreviousFragment','target','targetMinusTableEnd','targetMinusCompositeEnd','swap']])
    result.append(dict(mode=r['mode'],rows=rows))
(folder/'chain.json').write_text(json.dumps(dict(source=sha(folder/'timing.json'),gpu=sha(p),runs=result),indent=1)+'\n')
