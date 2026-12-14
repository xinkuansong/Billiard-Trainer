"""Compare the four arms. Join two sparse image deltas by pixel, preserving signs."""
from pathlib import Path
from statistics import median,mean
import numpy as np
import json,hashlib,math,sys
if not __debug__:raise RuntimeError('assertions required')
here=Path(__file__).resolve().parent
root=Path('output/local-test-runs')
j=root/'8243e7922fa146b49766ebb7c5f5c5dc'
run=root/sys.argv[1]
def raw(folder,k):
    b=(folder/'evidence'/k).read_bytes()
    assert hashlib.sha256(b).hexdigest()==json.loads((folder/'run.json').read_bytes())['evidence_sha256'][k]
    return b
def data(k):return json.loads(raw(run,k+'.json'))
def delta(d,k,h):
    b=raw(d,k)
    assert hashlib.sha256(b).hexdigest()==h
    v=np.frombuffer(b,'<u4').reshape(-1,3)
    assert np.all(v[1:,0]>v[:-1,0]) and np.all(v[:,0]<2360*1640)
    return v
flat=(run/'evidence/flat.metal').is_file()
probe=(run/'evidence/RESIDUAL.md').is_file()
def labels(label):
    return label.translate(str.maketrans('FMX','PRT')) if probe else label
pairs=[labels(k) for k in (['JF'] if flat else ['JF','JM','JX'])]
def timing(key,hashes):
    rows=data(key+'-timing')
    orders=['JJ','JFXM','FMJX','MXFJ','XJMF','JJ','XJMF','MXFJ','FMJX','JFXM','JJ']
    if flat:orders=['JJ','JF','FJ','FJ','JF','JJ','FJ','JF','JF','FJ','JJ']
    orders=list(map(labels,orders))
    assert len(rows)==sum(map(len,orders))
    groups=[]
    for i,order in enumerate(orders):
        g=[r for r in rows if r['group']==i]
        assert ''.join(r['arm'] for r in g)==order
        for r in g:
            h=hashes[r['arm']]
            assert r['first']==h[0] and r['tail']==h[-1] and r['thermal']<2
            for k in ['gpu','wall','encode']:assert len(r[k])==12 and min(r[k])>0
        groups.append((order,g))
    results={}
    for k in ['gpu','wall','encode']:
        res={}
        same=[100*(1-mean(g[1][k])/mean(g[0][k])) for order,g in groups if order=='JJ']
        res.update(aa=same,noise=median(map(abs,same)),ms={})
        for arm in ('JF' if flat else labels('JFMX')):
            times=sorted(t for order,g in groups if order!='JJ' for r in g if r['arm']==arm for t in r[k])
            assert len(times)==96
            res['ms'][arm]=[median(times),times[math.ceil(.95*len(times))-1]]
        for baseline,cand in (pairs if flat else pairs+[labels('FX'),labels('MX')]):
            forward=[];reverse=[]
            for order,g in groups:
                if order=='JJ':continue
                a,b=order.index(baseline),order.index(cand)
                (forward if a<b else reverse).append(100*(1-mean(g[b][k])/mean(g[a][k])))
            assert len(forward)==len(reverse)==4
            v=forward+reverse
            res[baseline+cand]=dict(median=median(v),positive=sum(t>0 for t in v),
                forward=median(forward),reverse=median(reverse),pairs=v)
        results[k]=res
    g=results['gpu']
    for pair in pairs:
        v=g[pair]
        v['pass']=v['median']>max(5,2*g['noise']) and min(v['forward'],v['reverse'])>0 and results['wall'][pair]['median']>=0
    print(key,'noise',round(g['noise'],2),*[f"{k} {g[k]['median']:.2f} / {results['wall'][k]['median']:.2f}" for k in pairs])
    return results
assert b'Validation Enabled' in raw(run,'validate.log')
if probe:
    out=dict(run=run.name,results={})
    for key in ('yaw','roll','spread','empty'):
        d=data(key+'-time')
        refs=data('W30-'+key)['frames']
        assert d['hashes']['J']==[r['b'] for r in refs]
        item={}
        for k in 'PRT':
            diff=[r['diff'] for r in d['frames'] if r['arm']==k]
            assert len(diff)==len(refs)
            item[k]=dict(peak=max(r['maximumChannelDifference'] for r in diff),
                        pixels=max(r['changedPixels'] for r in diff))
        if key!='empty':item['timing']=timing(key,d['hashes'])
        else:assert item['P']['pixels']==0
        out['results'][key]=item
    (here/'residual.json').write_text(json.dumps(out,indent=2)+'\n')
    sys.exit(0)
out=dict(run=run.name,layout=data('layout-time'),audit=data('audit'),private=data('private'),transient=data('transient'),results={})
for key in ('yaw','roll','spread','fade','edge','high','empty'):
    tag='W30-'+key
    ref=json.loads(raw(j,tag+'.json'))['frames']
    d=data(key+'-time')
    h=d['hashes']
    assert h['J']==[r['b'] for r in ref]
    if not flat:assert h['J']==h['M'] and h['F']==h['X']
    assert len(ref)==len(d['frames'])==len(h['F'])
    item={'frames':[]}
    last=None
    for i,(r,x) in enumerate(zip(ref,d['frames'])):
        assert x['frame']==r['i']==i and x['input']==r['input'] and x['J']==h['J'][i] and x['F']==h['F'][i]
        old=delta(j,f'{tag}-{i}.delta',r['delta'])
        new=delta(run,f'{key}-{i}.delta',x['delta'])
        ids=np.union1d(old[:,0],new[:,0])
        v=np.zeros((len(ids),3),'<u4')
        v[np.searchsorted(ids,old[:,0])]=old[:,[1,2,2]]
        p=np.searchsorted(ids,new[:,0])
        q,p1,p2=np.intersect1d(old[:,0],new[:,0],return_indices=True,assume_unique=True)
        assert np.array_equal(old[p1,2],new[p2,1])
        fresh=np.ones(len(new),bool);fresh[p2]=False
        v[p[fresh],:2]=new[fresh,1,None]
        v[p,2]=new[:,2]
        pix=v.view('u1').reshape(-1,3,4).astype('i2')
        err=pix[:,2]-pix[:,0]
        direct=pix[:,2]-pix[:,1]
        assert not err[:,3].any() and not direct[:,3].any()
        peak=int(np.abs(err).max(initial=0))
        count=int(np.any(err,axis=1).sum())
        assert peak<=3 and count<2360*1640*.05
        moving=0;two=0
        if last is not None:
            both=np.union1d(ids,last[0])
            dt=np.zeros((len(both),3),'i2')
            dt[np.searchsorted(both,ids)]=err[:,:3]
            dt[np.searchsorted(both,last[0])]-=last[1]
            moving=int(np.abs(dt).max(initial=0))
            two=int((np.abs(dt).max(axis=1)>1).sum())
        last=ids,err[:,:3]
        item['frames'].append(dict(foldChanged=len(new),foldPeak=int(np.abs(direct).max(initial=0)),vsOriginal=count,
            peak=peak,temporal=moving,temporalOverOne=two))
    if key in ('yaw','roll','spread'):item['timing']=timing(key,h)
    out['results'][key]=item
allframes=[r for d in out['results'].values() for r in d['frames']]
out['summary']={k:(sum if k in ('foldChanged','vsOriginal') else max)(r[k] for r in allframes) for k in allframes[0]}
print(len(allframes),out['summary'])
(here/(sys.argv[2]+'.json')).write_text(json.dumps(out,indent=2)+'\n')
