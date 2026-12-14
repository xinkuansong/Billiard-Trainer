"""Relate active page updates, compositor reads and display deadlines in the newly measured cells."""
from pathlib import Path
from collections import Counter
import sys,json
from steady import stat,ms,read,sha
h=Path(__file__).resolve().parent
t=Path('output/performance-daily-wave61-20261214')
p=h.parent/'w55/surface.py'
src=p.read_text().split('\nout={}')[0].replace("d/'direct.json'","d.parent/'state.json'").replace("'gesture/'+path.name","'timing/'+path.name")
env=dict(__file__=str(p))
exec(compile(src,str(p),'exec'),env)
for name in sys.argv[1:]:
    d=t/name
    r=read(d/'state.json')
    q=read(h/(name+'.json'))
    base=read(d/'timing/display.json')['frames'][0]['will']
    b=[ms(x-base)for x in r['body61']]
    detail=env['inspect'](d/'timing')
    frames={z['k']:z for z in detail['rows']}
    pipeline={z['k']:z for z in read(d/'timing/pipeline.json')['rows']}
    rows=[]
    for z in q['frames']:
        i=z['k']
        a=frames[i]
        rec=pipeline[i]
        assert a['passes']==z['passes'] and a['miss']==z['slip']
        writers=[v.get('writer') for v in a['planes']]
        prior=[v.get('writer') for v in frames[i-1]['planes']]if i-1 in frames else []
        row=dict(k=i,passes=z['passes'],long=z['gap']>25,slip=z['slip'],age=z['age'],gap=z['gap'],layers=a['planes'],
                 bodyBeforeRead=[x for x in b if pipeline[i-1]['sampled']<=x<rec['sampled']] if i-1 in pipeline else [],
                 recentBody=[x for x in b if 0<=rec['sampled']-x<=50],
                 newWrite=bool(set(writers)-set(prior)-{None}),sampleAfterTable=rec['sampled']-rec['end'],
                 targetAfterTable=rec['targetRefresh']-rec['end'],margin=rec['targetRefresh']-rec['compComplete'],
                 tableSampleMargin=rec['targetRefresh']-rec['sampled'],deadline=rec['goal']-rec['compComplete'],
                 **{k:rec[k]for k in ('will','end','sampled','compComplete','targetRefresh','swap')})
        rows.append(row)
    groups=[]
    for passes in sorted(set(z['passes'] for z in rows)):
        for long in (False,True):
            arr=[z for z in rows if z['passes']==passes and z['long']==long]
            if not arr:continue
            s=dict(passes=passes,long=long,n=len(arr),slip=sum(z['slip']>0 for z in arr),newWrite=sum(z['newWrite'] for z in arr),
                   recentBody=sum(bool(z['recentBody']) for z in arr),completedLate=sum(z['margin']<0 for z in arr),
                   sampledLate=sum(z['tableSampleMargin']<0 for z in arr),lateAgainstGoal=sum(z['deadline']<0 for z in arr),
                   tableLate=sum(z['targetAfterTable']<0 for z in arr),
                   **{k:stat(z[k] for z in arr)for k in ('sampleAfterTable','targetAfterTable','margin','tableSampleMargin','deadline')})
            print(name,*[v for v in s.values()if not isinstance(v,dict)],'medians',*[v['med']for v in s.values()if isinstance(v,dict)])
            groups.append(s)
    print(name,'missing writers',sum('writer'not in v for z in rows for v in z['layers']), 'layer widths',Counter(tuple(v['size'][0]for v in a['layers'])for a in rows))
    out=dict(src=detail['source'],pid=detail['pid'],groups=groups,body=b,rows=rows)
    (h/(name+'-planes.json')).write_text(json.dumps(out,indent=1)+'\n')
