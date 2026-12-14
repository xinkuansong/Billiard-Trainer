"""Count distinct returns from nextDrawable within the same aim and its individual stages."""
from pathlib import Path
from collections import Counter
import sys,statistics as st,json,hashlib
K=Path(__file__).resolve().parent
I=K.parent
J=Path('output/local-test-runs/abf7892a59d5458b81b013d8943e6427/evidence')
read=lambda p:json.loads(p.read_bytes())
def hist(x):return dict(sorted(Counter(x).items()))
def med(x):return round(st.median(x),3) if x else None
def measure(path,sha,custom=False):
    assert hashlib.sha256(path.read_bytes()).hexdigest()==sha
    e=read(path)['events']
    g=sorted((x for x in e if x['k']=='get' and x['custom']==custom),key=lambda t:t['t'])
    assert all(a['end']<=b['t'] for a,b in zip(g,g[1:]))
    out={'path':str(path.relative_to(Path.cwd()) if path.is_absolute() else path),'sha256':sha}
    for n in (0,1):
        x=[a for a in e if a['k']=='input' and a['n']==n]
        assert len(x)==72
        def span(l,r):
            gs=[v for v in g if l<=v['end']<=r]
            return dict(count=len(gs),ids=[v['j'] for v in gs],ms=round((r-l)*1000,5),
                inside=any(v['t']<=r<v['end'] for v in g),
                overlaps=any(v['t']<=l<v['end'] for v in g),
                tail=round(1000*(r-gs[-1]['end']),5) if gs else None)
        rows=[]
        for a in x:
            row={'i':a['i'],'aim':span(a['start'],a['end']),'cpu':a.get('cpu')}
            for v in e:
                if v['k']=='ready' and v['i']==a['i'] and v['n']==n:
                    row['late']=span(v['due'],v['t'])
                if v['k']=='span' and v['main'] and v['name'] in ('sight','cameraCommit') and a['start']<=v['t']<=v['end']<=a['end']:
                    assert v['name'] not in row
                    row[v['name']]=span(v['t'],v['end'])
            rows.append(row)
        stat={}
        for key in ['aim','late','sight','cameraCommit']:
            data=[r[key] for r in rows if key in r]
            if not data:continue
            tail=[s['tail'] for s in data if s['count']]
            stat[key]=dict(hist=hist(s['count'] for s in data),inside=sum(s['inside']for s in data),
                median=med([s['ms']for s in data]),tail=med(tail),within1=sum(v<=1 for v in tail),
                byCount={c:med([s['ms'] for s in data if s['count']==c]) for c in set(s['count']for s in data)})
        if not n and 'sight'in stat:
            stat['successive']=sum(bool(r['sight']['ids'] and r['cameraCommit']['ids'] and
                     r['sight']['ids'][-1]<r['cameraCommit']['ids'][0]) for r in rows)
        out[str(n)]=dict(stat=stat,rows=rows)
    return out
out={}
for k in ['A1','B1','B2','A2']:
    f=k+'/motion.json'
    out['J'+k]=measure(J/f,read(J.parent/'run.json')['evidence_sha256'][f])
for k in ['B2','C1','D1']:
    rec=(read(I/'w36/summary.json')['results'][k] if k!='D1' else read(I/'w37/D1.json')['result'])
    p=Path(rec['raw'])/'motion.json'
    if not p.exists():p=Path('output/local-test-runs')/p.parents[2].name/'evidence'/k/'motion.json'
    out[k]=measure(p,rec['sha256'],k=='C1')
for k in out:
    for n in '01':
        s=out[k][n]['stat']
        print(k,n,s['aim']['hist'],s['aim']['within1'],s['aim']['tail'],s.get('successive'),*( (s[f]['hist'],s[f]['median']) for f in ('sight','cameraCommit') if f in s))
(K/'crossings.json').write_text(json.dumps(out,separators=(',',':'))+'\n')
