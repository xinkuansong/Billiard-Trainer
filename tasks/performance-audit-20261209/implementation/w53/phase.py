"""Where does a single long interval change the number of presented frames outstanding?
Anchor on nextDrawable return for both native and direct; never substitute a callback arrival for presentation.
"""
from pathlib import Path
import json,hashlib,statistics as st,collections
K=Path(__file__).resolve().parent
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
pan=read(K/'pan.json')
fixed=read(K/'fixed.json')
out={}
def dist(a):return dict(n=len(a),median=round(st.median(a),4),min=min(a),max=max(a)) if a else None
def elapsed(a,b):return round((a-b)*1000,5)
def maprow(k,f):
    g,s=f[k]
    prev,ps=f.get(k-1,(None,None))
    older=[(i,t)for i,(_,t) in f.items() if i<k and t and t>g]
    r=dict(k=k,age=elapsed(s,g),prior=len(older))
    if ps:
        r.update(showGap=elapsed(s,ps),readyGap=elapsed(g,prev),added=elapsed(s,g)-elapsed(ps,prev))
        assert abs(r['added']-(r['showGap']-r['readyGap']))<.0001
    for j in (2,3,4,5):
        if k-j in f and f[k-j][1]:
            r['behind'+str(j)]=elapsed(g,f[k-j][1])
    return r
for label in ('native','W51','W52C','W53'):
    src=Path('output/performance-daily-wave51-20261213/gesture/native.json')if label=='native'else Path(pan[label]['path'])
    assert sha(src)==(read(K.parent/'w51/gesture.json')['native']['raw'] if label=='native'else pan[label]['sha'])
    r=read(src)
    events=lambda key:sorted((z for z in r['frames']if z['event']==key),key=lambda z:z['id'])
    gs=events('get');ws=events('will')
    if label=='native':
        assert len(gs)+1==len(ws) and all(w['start']<=g['start']<=g['time']<=v['start'] for g,w,v in zip(gs,ws,ws[1:]))
    times={z['id']:z['time'] for z in events('shown')}
    f={i+1:(g['time'],times[g['id']])for i,g in enumerate(gs)}
    start=next(e['t']for e in r['events'] if e['type']=='pan')
    rows=[maprow(i,f) for i,(g,s)in f.items()if start<=s<r['release']]
    longs=[a for a in rows if a.get('showGap',0)>25]
    assert len(longs)==1
    k=longs[0]['k']
    depth=3 if label=='native' else 2
    before=[a for a in rows if a['k']<k]
    after=[a for a in rows if a['k']>=k]
    shifted=[a for a in rows if a['k']>=k+depth]
    lag='behind'+str(depth);extra='behind'+str(depth+1)
    entry=dict(source=str(src),hash=sha(src),switch=longs[0],firstExtra=shifted[0],
        before=dist([a['age']for a in before]),after=dist([a['age']for a in after]),
        oldLag=dist([a[lag]for a in before if lag in a]),shiftLag=dist([a[lag]for a in shifted]),
        extraLag=dist([a[extra]for a in shifted]),counts=collections.Counter(a['prior'] for a in shifted),
        last=rows[-1]['age'],rows=rows)
    out[label]=entry
    print(label,k,entry['before']['median'],entry['after']['median'],entry['switch']['readyGap'],entry['switch']['added'],entry['firstExtra']['readyGap'],entry['firstExtra'][lag],entry['shiftLag'],entry['extraLag'],entry['counts'])
for name in ('direct','trial','handoff','equal'):
    p=Path(fixed[name]['path'])/'display.json'
    assert sha(p)==fixed[name]['hashes']['display.json']
    fs=read(p)['frames']
    rows=[]
    for n in (1,2,3):
        f={g['idx']:(g['ready'],g['swapTime'])for g in fs if g['n']==n and g.get('confirmed')}
        for i in fixed[name]['rows']:
            k=i['idx']
            if i['n']!=n or i['kind']!='long':continue
            assert {k-1,k,k+1,k+2}<=set(f)
            hit=maprow(k,f)
            after=maprow(k+2,f)
            assert hit['showGap']>25
            rows.append(dict(n=n,k=k,hit=hit,after=after))
    out[name+'Fixed']=dict(rows=rows,afterReady=dist([a['after']['behind2']for a in rows]),gap=dist([a['after']['readyGap']for a in rows]))
    print(name,out[name+'Fixed']['afterReady'],out[name+'Fixed']['gap'])
(K/'phase.json').write_text(json.dumps(out,separators=(',',':'))+'\n')
