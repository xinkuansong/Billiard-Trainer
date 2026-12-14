"""Package only W54 immutable measurements. Inventory and workspace lifecycle stay separate."""
import sys,hashlib,collections,statistics as st,json,plistlib,math
from pathlib import Path
h=Path(__file__).resolve().parent
home=Path(sys.argv[1])
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
out={};screen=None
base=home/'stills/gesture'
ref=read(base/'direct.json')
def metrics(a):
    v=sorted(a)
    return dict(count=len(v),median=round(st.median(v),3),p95=round(v[math.ceil(len(v)*.95)-1],3)) if v else None
for kind in ('system','stills','feedback','core'):
    d=home/kind/'gesture'
    p=read(d/'pan.json')
    r=read(d/'direct.json')
    link=read(d/'pipeline.json')
    checks=read(d/'summary.json')
    assert checks['passedTests']==1 and checks['failedTests']==checks['skippedTests']==0
    assert r['pid']==p['pid'] and link['source']==p['sha']==sha(d/'direct.json')
    assert (d/'before.txt').read_bytes()==(d/'after.txt').read_bytes()
    assert read(d/'args.json')==read(base/'args.json')
    if kind!='system':
        a,b=(plistlib.loads((d/(n+'.xctestrun')).read_bytes())for n in ('original','screen'))
        key='PreferredScreenCaptureFormat'
        assert a['CuePhysUITests'][key]=='screenRecording'
        a['CuePhysUITests'][key]='screenshots'
        assert a==b
        if screen:assert screen==b
        screen=b
    else:
        assert (d/'binary.txt').read_bytes()==(base/'binary.txt').read_bytes()
    match={k:r[k]==ref[k]for k in ('before','after','scale','rate','closeup','msaa','bounds')}
    aims=lambda rec:[e for e in rec['events']if e['type']=='aim']
    match.update({k:sum(x[k]==y[k]for x,y in zip(aims(r),aims(ref)))for k in ('aim','delta','pose')})
    ds=read(d/'deadlines.json')['rows']
    ss=[a for a in link['rows']if a['k']in link['steady']]
    records=[a for a in link['rows'] if a['candidates']==1]
    assert not any(a.get('appMatch') is False for a in records)
    assert all(a['appMatch'] for a in ss)
    rel=next(z['time']for z in r['frames']if z['event']=='will')
    note=[[round((t-rel)*1000,3),int(j),int(n)] for t,j,n in r.get('observations54',[])]
    obs=collections.Counter((j,n)for t,j,n in note)
    res=dict(pid=p['pid'],os=checks['devicesAndConfigurations'][0]['device']['osVersion'],env=p['env'],end=p['end'],
        n=p['accepted'],shown=p['during'],matched=p['directions'],long=p['long'],input=p['groups']['matched']['metrics']['inputToPresent'],age=p['lateAge'],
        directionGap=p['directionGaps'],first=p['firstMs'],last=p['latest'],held=p['lastKept'],rest=p['idle'],solved=p['solved'],released=p['released'],zero=p['zero'],missing=p['missing'],
        confirmed=len(records),positive=sum(bool(a.get('appMatch'))for a in records),
        scopeEvents=note,sameAsStills=match,roots=ds[0].get('rootsThisWindow') if ds else None,
        passes=collections.Counter(a.get('passes') for a in ds),extra=sum(bool(a['extra']) for a in ss),steady=len(ss),
        ms={u+'-'+v:metrics([a[u]-a[v] for a in ss])for u,v in [('goal','will'),('swap','will'),('end','will'),('compEnd','end'),('swap','compEnd')]},
        hashes={i:sha(d/i) for i in ('direct.json','state.json','display.json','pipeline.json','deadlines.json','pan.json','sources.json','summary.json','device.log','record.log','args.json','binary.txt')})
    out[kind]=res
    print(kind,p['accepted'],p['directions'],p['long'],res['roots'],res['passes'],obs,p['lateAge'],res['input'],match['after'],match['aim'])
(h/'result.json').write_text(json.dumps(out,indent=1)+'\n')
