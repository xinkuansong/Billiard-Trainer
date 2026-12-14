"""Join already recovered producers with the original W54 positive application receipt pairs."""
import json,statistics as stats,hashlib
from pathlib import Path
h=Path(__file__).resolve().parent
def read(p):return json.loads(p.read_bytes())
s=h/'surfaces.json'
c=h/'composite.json'
t=h.parent/'w54/second.json'
planes,frames,second=read(s),read(c)['rows'],read(t)
def key(row):
    return [(z['surface'],z.get('writer'))for z in row['planes']]
result={'input':{p.name:hashlib.sha256(p.read_bytes()).hexdigest()for p in (s,c,t)},'groups':{},'starts':{}}
for name,ref in planes.items():
    assert ref['source']==second[name]['sha']
    rr=ref['rows']
    assert all(r['k']==i for i,r in enumerate(rr,1))
    assert all(r['planes'][0]['tag']=='RBLayer:root-layer'for r in rr)
    z=rr[1]['planes']
    assert all(p['completionBeforeRead'] for p in z)
    assert z[0]['writer']==second[name]['writer']
    result['starts'][name]=dict(firstFour=[r['passes']for r in rr[:4]],
        allLayersReadyBeforeSecond=round(second[name]['firstComposite']-max(p['completed']for p in z),5),
        total35=sum(r['passes']==35 for r in rr),
        same35=[r['k']for p,r in zip(rr,rr[1:]) if r['passes']==35 and key(p)==key(r)and all(m[1]for m in key(p))])
for r in frames:
    if r['k']<=2:continue
    rows=planes[r['kind']]['rows']
    prev,row=rows[r['k']-2:r['k']]
    assert row['passes']==r['passes']
    a,b=key(prev),key(row)
    if row['passes']!=35:kind='other'
    elif a[0]!=b[0]:kind='rootChanged'
    elif a==b and all(m[1]for m in a):kind='sameWriters'
    else:kind='unresolved35'
    group=result['groups'].setdefault(kind,[])
    group.append(r)
for kind,values in list(result['groups'].items()):
    summary=dict(n=len(values),long=sum(x['long'] for x in values),missed=sum(x['miss']>0 for x in values),
        deferred=sum(x['targetDeferred']for x in values),medianCost=round(stats.median(x['cost']for x in values),4),
        medianStartAhead=round(stats.median(x['firstAhead'] for x in values),4))
    result['groups'][kind]=dict(**summary,frames=[(x['kind'],x['k'])for x in values if kind!='other' or x['long']])
    print(kind,summary)
print(result['starts'])
(h/'attribution.json').write_text(json.dumps(result,indent=1)+'\n')
