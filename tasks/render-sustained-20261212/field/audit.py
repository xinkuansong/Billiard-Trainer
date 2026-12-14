"""Screen a single paired offline run. Per-frame observations are not independent runs."""
import hashlib,json,sys
from pathlib import Path
from statistics import median

first,second = map(Path,sys.argv[1:])
def digest(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()
def data(p):
    return json.loads(p.read_text())
report = data(first/'report.json')
for name,sha in report['files'].items():
    assert digest(first/name)==sha
for path,sha in data(second/'input.json').items():
    assert digest(Path(path))==sha
assert all(not any(r['guardChanges'].values()) and r['hits']==r['previousHits'] for r in report['rows'])
assert not any(t['fallbackChanged'] for r in report['rows'] for t in r['comparisons'].values())
summary = dict(field=str(first), scene=str(second),sha={str(p):digest(p) for p in
    [first/'manifest.json',first/'report.json',second/'scene.json',second/'input.json']}, tests=[])
for r in data(second/'scene.json'):
    tag = r['route']+'-'+r['pose']
    assert r['valid'] and r['control']['magenta']==0
    pixels = [c['delta']['changedPixels'] for c in r['comparisons']]
    assert all(c['noise']['changedPixels']==0 and c['delta']['maximumChannelDifference']<=1
               and (c['frame']==0 or c['ballControl']>0) for c in r['comparisons'])
    a,b=[(second/(tag+'-'+k+'.bgra8')).read_bytes() for k in 'ab']
    assert len(a)==len(b)==1400*800*4 and a[3::4]==b[3::4]
    assert sum(x!=y for x,y in zip(a,b))==r['comparisons'][0]['delta']['changedChannels']
    pairs,noise,base,new = [],[],[],[]
    assert len(r['timings'])==16
    for i in range(8):
        aa,bb=r['timings'][i*2:i*2+2]
        assert [aa['arm'],bb['arm']]==[i%2,1-i%2]
        assert aa['noise']==bb['noise']==(i in (0,7))
        assert aa['pair']==bb['pair']==i and min(aa['ms']+bb['ms'])>0
        a,b = sorted((aa,bb),key=lambda r:r['arm'])
        x,y = median(a['ms']),median(b['ms'])
        change=100*(1-y/x)
        if a['noise']:
            noise.append(change)
        else:
            base.append(x)
            new.append(y)
            pairs.append(change)
    threshold = max(5,2*median(map(abs,noise)))
    gain = median(pairs)
    ba,ab = median(pairs[::2]),median(pairs[1::2])
    summary['tests'].append(dict(tag=tag,changedPixels=pixels,aaPct=noise,pairsPct=pairs,
        baseMS=median(base),newMS=median(new),gainPct=gain,ab=ab,ba=ba,threshold=threshold,
        clearsOfflineScreen=gain>threshold and min(ab,ba)>0))
assert len(summary['tests'])==6
print(json.dumps(summary,indent=2))
