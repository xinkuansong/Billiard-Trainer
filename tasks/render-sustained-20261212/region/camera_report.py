"""Recompute A16 camera crossover, fixed pose, 6 AJ and 3 AA pairs."""
from report13 import source,read,here,np,json,hashlib
p=source('c11a5bd0cb114036a955d924c6a3adcb')
evidence=read(here/'transfer13.json')
out=dict(job=p.parent.name,load=read(p/'cpu.json')[-3:])
for k,h in evidence['verifiedProgram']['inputs'].items():
    assert hashlib.sha256((p/k).read_bytes()).hexdigest()==h
for key in ['third','first']:
    a=read(p/('W30-'+key+'.json'))
    rows=read(p/('W30-'+key+'-time.json'))
    assert len(a['frames'])==1 and len(rows)==18
    f=a['frames'][0]
    assert f['a']==f['back'] and f['visible']==5
    pairs=dict(AA=[],AJ=[],JA=[])
    values=dict(A=[],J=[])
    for i,order in enumerate(['AA','AJ','JA','JA','AA','AJ','AJ','JA','AA']):
        x,y=rows[i*2:i*2+2]
        for arm,r in zip(order,[x,y]):
            assert r['pair']==i and r['arm']==arm and len(r['gpu'])==8 and min(r['gpu'])>0 and r['thermal']<2
            assert r['first']==r['tail']==f['a' if arm=='A' else 'b']
            if order!='AA':values[arm].extend(r['gpu'])
        if order=='JA':x,y=y,x
        pairs[order].append(100*(1-sum(y['gpu'])/sum(x['gpu'])))
    t=pairs['AJ']+pairs['JA']
    limit=max(5.,2*np.median(np.abs(pairs['AA'])))
    raw=(p/('W30-'+key+'-a.bgra8')).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==f['a']
    image=np.frombuffer(raw,np.uint8).reshape(1640,2360,4)
    green=image[:,:,1].astype('i2')-np.maximum(image[:,:,0],image[:,:,2])
    obj=out[key]=dict(host=a['gpu'],gain=np.median(t),wins=sum(v>0 for v in t),threshold=limit,pairs=pairs,
        passTiming=bool(np.median(t)>limit and min(np.median(pairs[k]) for k in ['AJ','JA'])>0),
        ms={k:[np.median(v),sorted(v)[45]] for k,v in values.items()},green=float((green>=50).mean()),marked=a['markedFar']+a['markedNear'],image=f)
    print(key,obj)
(here/'camera.json').write_text(json.dumps(out,indent=1,allow_nan=False)+'\n')
