"""Check hashes and motion, including signed changes between adjacent image deltas."""
from pathlib import Path
import sys, json, hashlib, numpy as np
from statistics import median,mean
from collections import Counter
if not __debug__:
    raise RuntimeError("assertions required")
here=Path(__file__).resolve().parent
runs=Path('output/local-test-runs')
old=runs/'ebffee573e61491fa5bcc3a20ba81b78'
mac=runs/sys.argv[1]
def read(run, name):
    buf = (run / "evidence" / name).read_bytes()
    hashes = json.loads((run / "run.json").read_bytes())["evidence_sha256"]
    assert hashlib.sha256(buf).hexdigest() == hashes[name]
    return json.loads(buf)


def motion(key):
    result = read(mac, key + ".json")
    frames = result["frames"]
    assert all(f["a"] == f["back"] for f in frames)
    stats = dict(frames=len(frames), device=result["gpu"],
                 pixels=max(f["diff"]["changedPixels"] for f in frames),
                 peak=max(f["diff"]["maximumChannelDifference"] for f in frames))
    if key.split("-")[1] not in ("yaw", "spread", "roll"):
        return stats
    rows = read(mac, key + "-time.json")
    assert len(rows) == 18 and len(frames) == 12
    stats["thermal"] = dict(Counter(r["thermal"] for r in rows))
    for field in ["gpu", "wall", "encode"]:
        deltas = dict(AA=[], AB=[], BA=[])
        for i, order in enumerate(["AA","AB","BA","AB","AA","BA","AB","BA","AA"]):
            pair = rows[2*i:2*i+2]
            for r, arm in zip(pair, order.lower()):
                assert r["pair"] == i and r["aa"] == (order == "AA")
                assert r["first"] == frames[0][arm] and r["tail"] == frames[-1][arm]
                assert len(r[field]) == 12 and min(r[field]) > 0
            if order != "AA":
                assert [r["arm"] for r in pair] == ([0,1] if order == "AB" else [1,0])
            a,b = [mean(r[field]) for r in (pair[::-1] if order == "BA" else pair)]
            deltas[order].append(100 * (1 - b/a))
        gains = deltas["AB"] + deltas["BA"]
        costs = {}
        for arm in [0,1]:
            times = sorted(x for r in rows if r["arm"] == arm and not r["aa"] for x in r[field])
            assert len(times) == 72
            costs["AB"[arm]] = dict(median=median(times),p95=times[68])
        stats[field] = dict(ms=costs,gain=median(gains), noise=median(map(abs,deltas["AA"])),
                            ab=median(deltas["AB"]), ba=median(deltas["BA"]),
                            positive=sum(d > 0 for d in gains), pairs=deltas)
    g = stats["gpu"]
    stats["pass"] = (g["gain"] >= 5 and g["gain"] > 2*g["noise"] and
                     min(g["ab"], g["ba"]) > 0 and stats["wall"]["gain"] >= 0)
    return stats


"""Process all six three-arm permutations; no cherry-picking."""
def triple(tag):
    info=read(mac,tag+'.json')
    h=read(mac,tag.replace("W30-","H-")+'.json')
    rows=read(mac,tag+'-time.json')
    assert len(rows)==24 and [r['input'] for r in h['frames']]==[r['input'] for r in info['frames']]
    stats=dict(frames=len(info['frames']),device=info['gpu'],thermal=dict(Counter(r['thermal'] for r in rows)),
               peak=max(f['diff']['maximumChannelDifference'] for f in info['frames']),
               pixels=max(f['diff']['changedPixels'] for f in info['frames']))
    groups=[]
    pos=0
    for j,order in enumerate(['AA','AHJ','HJA','JAH','AA','JHA','AJH','HAJ','AA']):
        block=rows[pos:pos+len(order)]
        pos+=len(order)
        for r,arm in zip(block,order):
            assert (r['pair'],r['arm'],r['aa'])==(j,arm,order=='AA')
            frames=(h if arm=='H' else info)['frames']
            key='a' if arm=='A' else 'b'
            assert r['first']==frames[0][key] and r['tail']==frames[-1][key]
            for k in ['gpu','wall','encode']:
                assert len(r[k])==12 and min(r[k])>0
        groups.append((order,block))
    for field in ['gpu','wall','encode']:
        aa=[100*(1-mean(b[1][field])/mean(b[0][field])) for o,b in groups if o=='AA']
        costs={}
        for arm in 'AHJ':
            v=sorted(t for r in rows if r['arm']==arm and not r['aa'] for t in r[field])
            assert len(v)==72
            costs[arm]=dict(median=median(v),p95=v[68])
        results=dict(ms=costs,AA=aa,noise=median(map(abs,aa)))
        for ref,candidate in ['AH','AJ','HJ']:
            normal=[];rev=[]
            for order,block in groups:
                if order=='AA':continue
                a,b=order.index(ref),order.index(candidate)
                (normal if a<b else rev).append(100*(1-mean(block[b][field])/mean(block[a][field])))
            both=normal+rev
            results[ref+candidate]=dict(gain=median(both),ab=median(normal),ba=median(rev),
                                      positive=sum(t>0 for t in both),pairs=both)
        results.update(results['AJ'])
        stats[field]=results
    g=stats['gpu']
    stats['pass']=(g['gain']>max(5,2*g['noise']) and min(g['ab'],g['ba'])>0 and stats['wall']['gain']>=0)
    print(tag, 'AH/HJ',round(g['AH']['gain'],3),round(g['HJ']['gain'],3),g['HJ']['positive'],round(g['HJ']['ab'],2),round(g['HJ']['ba'],2))
    return stats

def load(p):
    b=(mac/'evidence'/p).read_bytes()
    assert hashlib.sha256(b).hexdigest()==json.loads((mac/'run.json').read_bytes())['evidence_sha256'][p]
    return b
out={}
for file in sorted((mac/'evidence').glob('*-yaw.json')):
    route=file.name.split('-')[0]
    if route=='H': continue
    for key in ['yaw','roll','spread','fade','edge','high','empty']:
        tag=route+'-'+key
        data=read(mac,tag+'.json')
        before=read(old,tag+'.json')['frames']
        is_joint = (mac/'evidence/plane.bin').exists()
        if is_joint and key in ['yaw','roll','spread']:
            stats=triple(tag)
        else:
            stats=motion(tag)
        if is_joint:
            stats['markedPlane']=data['markedNear']+data['markedFar']
        else:
            stats.update({k:data[k] for k in ('markedNear','markedFar')})
        assert len(before)==stats['frames']
        errors=Counter()
        changed=0
        previous=None
        temporalPeak=two=0
        for frame,orig in zip(data['frames'],before):
            assert frame['a']==frame['back'] and frame['a']==orig['a'] and frame['input']==orig['input'],(tag,frame['i'])
            blob=load(f"{tag}-{frame['i']}.delta")
            assert hashlib.sha256(blob).hexdigest()==frame['delta']
            raw=np.frombuffer(blob,'<u4').reshape(-1,3)
            assert len(raw)==frame['diff']['changedPixels']
            assert np.all(raw[1:,0]>raw[:-1,0])
            pix=raw[:,1:].copy().view('u1').reshape(-1,2,4).astype('i2')
            diff=pix[:,1]-pix[:,0]
            assert np.all(diff[:,3]==0) and np.abs(diff).max(initial=0)==frame['diff']['maximumChannelDifference']
            changed+=len(diff)
            errors.update(dict(zip(*[map(int,x) for x in np.unique(diff[:,:3],return_counts=True)])))
            dense=np.zeros((2360*1640,3),'i1')
            dense[raw[:,0]]=diff[:,:3]
            if previous is not None:
                t=np.abs(dense-previous)
                temporalPeak=max(temporalPeak,int(t.max()))
                if temporalPeak>1:two=max(two,int((t.max(axis=1)>1).sum()))
            previous=dense
        stats.update(changed=changed,histogram=dict(errors),maxTemporal=temporalPeak,maxTwoPixels=two)
        out[tag]=stats
        if 'pass' in stats:
            g=stats['gpu']
            print(tag,*(round(g[f],2) for f in ['gain','noise','ab','ba']),g['positive'],
                  [round(v,3) for r in g['ms'].values() for v in r.values()],round(stats['wall']['gain'],2),
                  stats['pass'],stats['thermal'])
print('Frames, changed, peak, temporal peak, two',
      sum(s['frames'] for s in out.values()),sum(s['changed'] for s in out.values()),
      *[max(s[k] for s in out.values()) for k in ['peak','maxTemporal','maxTwoPixels']])
report=dict(run=mac.name,results=out)
(here/(sys.argv[2]+'.json')).write_text(json.dumps(report,indent=2)+'\n')
