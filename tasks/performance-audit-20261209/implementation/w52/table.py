"""Count unique post-start input indices in the same prespecified 450 ms per burst."""
from trace52 import *
older=read(prior/'result.json')
data={'native':older['native'],'direct':older['direct'],'trial':read(base/'result.json')['direct'],
      'handoff':read(base/'windows.json'),'equal':read(base/'windows-c.json')}
table={}
for k,r in data.items():
    rows=r['samples']
    cols=[s.get('knownIndices',s.get('visibleIndices'))for s in rows]
    shown=[s.get('fromSent',s.get('shown'))for s in rows]
    distinct=[sorted({i for i in x if i is not None and i>=3}) for x in cols]
    ms=read(base/(k+'.json'))['summary']
    long=sum(s.get('longGaps',s.get('long'))for s in rows)
    n=sum(len(row)-1 for row in cols)
    assert long==ms.get('long',{}).get('n',0) and ms['regular']['n']+long==n
    entry=dict(first=round(statistics.median(s[0]for s in shown),3),second=round(statistics.median(s[1]for s in shown),3),
         roots=sum(ms['roots'].values()),active=sum(map(len,cols)),long=long,intervals=n,unassigned=sum(row.count(None)for row in cols),
         p95=r['stats']['frameGaps']['p95'],distinct=sum(map(len,distinct)),allThroughLast=sum(len(s['firstShown'])for s in rows))
    print(k,entry)
    table[k]=dict(**entry,distinctIndices=distinct)
(base/'table.json').write_text(json.dumps(table,indent=1))
