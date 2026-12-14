"""Read sealed frames and paired GPU spans. No trimming of first frame or outliers."""
from stage import *
import zlib
def compare(times,x,y,drift):
    a,b=[np.array(times[k]) for k in (x,y)]
    ratio=1-np.cumsum(b,1)/np.cumsum(a,1)
    gain=ratio[:,-1]
    orders=[np.median(gain[i::2])for i in (0,1)]
    if len(gain)==4:
        orders=[np.median(gain[i])for i in ([0,3],[1,2])]
    limit=max(.05,2*np.median(drift))
    ok=np.median(gain)>limit and min(orders)>0 and np.percentile(b,95)<=np.percentile(a,95)
    print(x,y,'gain/order/drift/limit%',np.round(100*np.array([np.median(gain),*orders,np.median(drift),limit]),2),bool(ok))
    return dict(gain=np.median(gain),orders=orders,pairs=gain.tolist(),prefixMedian=np.median(ratio,0).tolist(),
                prefixWorst=ratio.min(0).tolist(),limit=limit,speedPass=bool(ok))
def times(t):
    out={}
    for k,v in t.items():
        a=np.array(v)
        assert a.shape[1]==60 and np.isfinite(a).all() and a.min()>0
        out[k]=dict(total=np.median(a.sum(1)),first=np.median(a[:,0]),p50p95p99max=np.percentile(a,[50,95,99,100]).tolist())
        print(k,np.round([out[k]['total'],out[k]['first'],*out[k]['p50p95p99max']],4))
    return out
def mobile(job):
    read=lambda k:json.loads(sealed('Lamps/'+k+'.json',job))
    begin,end=read('started'),read('done')
    assert end['status']=='complete' and end['pid']==begin['pid']
    assert b'com.youbilliards.cuephys ' in sealed('after.txt',job) and b'lampcheck1212' not in sealed('after.txt',job)
    out=dict(job=job,os=begin['os'],seconds=end['time']-begin['time'])
    for label in ('third','first'):
        print(label)
        cfg,trial,sh,scene=[read(label+k) for k in ('-config','','-shader','-start')]
        assert all(d['pid']==begin['pid']for d in (cfg,trial,sh,scene))
        assert [cfg[k]for k in ('w','h','format','aa','hdr')]==[2360,1640,81,2,True]
        assert scene['recipe']=='liveReference' and scene['balls']==16 and len(scene['lights'])==2
        assert all(v['type']=='area' and v['intensity']>0 for v in scene['lights'])
        assert scene['source']==[sh['A']]==[digest(sealed('W30-W.surface','2d8c258a1b5f4254a69884a1d8257059'))]
        for k,v in shader('W30').items():assert digest(v.encode())==sh['G' if k=='W' else k]
        t={k:[] for k in 'AGD'};drift=[]
        assert len(trial['samples'])==20
        for i,order in enumerate(['AAGDA','ADGAA','AADGA','AGDAA']):
            group=trial['samples'][i*5:i*5+5]
            for j,row in enumerate(group):
                assert (row['pair'],row['side'],row['arm'])==(i,j,order[j]) and row['thermal']<2
            at=lambda k:np.array(group[k]['ms'])
            t['A'].append((at(0)+at(4))/2)
            for k in 'GD':t[k].append(at(order.index(k)))
            j=order.index('AA');drift.append(abs(1-at(j+1).sum()/at(j).sum()))
        raw={k:[r['ms']for r in trial['samples']if r['arm']==k]for k in 'AGD'}
        info=dict(config=cfg,shader=sh,drift=drift,images=trial['images'],timing=times(raw),
                  thermal=[r['thermal']for r in trial['samples']])
        for x,y in ['AG','AD','GD']:
            r=info[x+y]=compare(t,x,y,drift)
            r['speedPass']=bool(r['gain']>r['limit'] and min(r['orders'])>0 and np.percentile(raw[y],95)<=np.percentile(raw[x],95))
        assert ''.join(r['arm'] for r in trial['images'])=='AGDADGA'
        im={}
        for row in trial['images']:
            sha=row['sha'];k=row['arm']
            raw=zlib.decompress(sealed('Lamps/'+label+'-'+sha+'.deflate',job),-15)
            assert digest(raw)==sha and len(raw)==2360*1640*4
            im.setdefault(k,[]).append(np.frombuffer(raw,np.uint8).reshape(-1,4))
        def diff(a,b):
            e=np.abs(a.astype('i2')-b).max(1)
            return [int(e.max()),int(sum_((e>0))),int(sum_(e>1)),int(sum_(e>3))]
        sum_=np.count_nonzero
        info['diff']={x+y:[diff(im[x][i],im[y][j])for i,j in ([(0,-1)] if x==y else [(0,0),(-1,-1)])]for x,y in ['AA','GG','DD','AG','AD','GD']}
        print(info['diff']);out[label]=info
    return out
def desktop(job,route):
    orig='8a871307f1ec4f07b03ea481211fd786' if route=='W30' else '3e1a1e5fcb6241e49405ffd974d4f13b'
    def read(k):
        return json.loads(sealed(route+k+'.json',job if k in ('','-cpu') else orig))
    assert sealed('main.swift',job).decode()==source()
    for k,v in shader(route).items():
        assert v.encode()==sealed(route+'-'+k+'.surface',job)==sealed(route+'-'+k+'.surface',orig)
    assert b'Validation Enabled' in sealed(route+'check.log',orig)
    assert all(x<750 and not y for x,y in read('-cpu')[-3:])
    a=read('');v=read('-remaining')
    assert len(a['rows'])==64 and all(r['thermal']<2 for r in a['rows'])
    assert all(a[key]==digest(sealed(f+'.bin',base))for key,f in [('frames','slots'),('poses','poses')])
    assert v['hashes']['restored']==v['hashes']['0'] and len(v['rows'])==121
    out=dict(job=job,images=orig,device=a['device'],size=a['size'],storage=read('-mem'),hashes=v['hashes'],stale=[r for r in v['rows']if r['mode']=='stale'])
    for i,label in enumerate(('first','third')):
        print(route,label)
        t={'W':[],'D':[]};drift=[]
        for k in range(8):
            u=[r for r in a['rows']if r['view']==i and r['round']==k]
            order=''.join(r['tag']for r in u)
            assert order==('WDWW' if k%2 else 'WWDW')
            b=np.array([r['gpu']for r in u]);j=order.index('D')
            t['W'].append((b[j-1]+b[j+1])/2)
            t['D'].append(b[j])
            j=order.index('WW');drift.append(abs(1-b[j+1].sum()/b[j].sum()))
        raw={k:[r['gpu']for r in a['rows']if r['view']==i and r['tag']==k]for k in 'WD'}
        im=[r for r in v['rows']if r['mode']=='correct' and r['view']==i]
        assert sorted(r['frame'] for r in im)==list(range(60))
        res=dict(timing=times(raw),counts=read('-count'+str(i)),drift=drift,peak=max(r['peak']for r in im),
                 code=max(r['maxCode']for r in im),gt1=sum(r['gt1']for r in im),gt001=sum(r['gt001']for r in im),
                 cpuFirst={k:np.median([r['cpu'][0]for r in a['rows']if r['view']==i and r['tag']==k]) for k in 'WD'})
        res.update(compare(t,'W','D',drift))
        res['speedPass']=bool(res['gain']>res['limit'] and min(res['orders'])>0 and res['timing']['D']['p50p95p99max'][1]<=res['timing']['W']['p50p95p99max'][1])
        print(res['speedPass'],res['peak'],res['code'],res['gt001'])
        out[label]=res
    return out
if __name__=='__main__':
    for k in sys.argv[2:]:
        job=sys.argv[1]
        data=mobile(job) if k=='mobile' else desktop(job,k)
        (here/(k+'.json')).write_text(json.dumps(data,indent=1,allow_nan=False)+'\n')
