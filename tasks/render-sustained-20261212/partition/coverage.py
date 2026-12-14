"""Find the red or magenta diagnostic branch from paired raw BGRA8 frames. No extra rendering."""
from report import *
from aligned import aligned
def measure(job):
    assert aligned()[0].encode()==sealed('LampBench.swift',job)
    out=mobile(job)
    prev=json.loads((here/'mobile.json').read_bytes())
    for label in ['third','first']:
        rec=out[label]
        def info(k):return json.loads(sealed('Lamps/'+label+k+'.json',job))
        def raw(k):
            buf=zlib.decompress(sealed('Lamps/'+label+'-'+k+'.deflate',job),-15)
            return np.frombuffer(buf,'u1').reshape(1640,2360,4).astype('i2')
        geo=info('-geometry')
        assert geo['writer']==geo['code'] and 'bedWorld' in geo['writer']
        rec['geometry']=geo['writer']
        rec['sameInputs']={k:next(r['sha'] for r in rec['images'] if r['arm']==k)==next(r['sha']for r in prev[label]['images'] if r['arm']==k)for k in 'AGD'}
        assert all(rec['diff'][k+k][0][0]==0 for k in 'AGD')
        ref={a:raw(next(r['sha']for r in rec['images']if r['arm']==a))for a in 'AGD'}
        def count(a):return int(np.count_nonzero(a))
        diff=abs(ref['A']-ref['D'])
        rec['alpha']=count(diff[:,:,3])
        rec['meanAbs']=diff[:,:,:3].mean()
        rec['levels']={str(k):count(diff.max(2)>k)for k in (0,1,2,3,5,10,24,64)}
        for key,arm in [('without','G'),('aligned','D')]:
            a=raw(key)
            delta=abs(a-ref[arm]).max(2)
            hit=(a[:,:,2]-a[:,:,1]>64)&(delta>32)
            rec[key]=dict(hits=count(hit),fraction=hit.mean(),magenta=count(hit&(a[:,:,0]>a[:,:,1]+64)),
                          changed=[count(delta>v)for v in (8,32,64,96)],cells=np.rint(hit.reshape(41,40,59,40).mean((1,3))*100).astype(int).tolist())
        trial=info('')
        rec['steady']={k:np.median([np.mean(r['ms'][1:])for r in trial['samples']if r['arm']==k])for k in 'AGD'}
        print(label,rec['sameInputs'],rec['alpha'],rec['meanAbs'],rec['levels'])
        print(geo['code'][:310])
        for k in ['without','aligned']:print(k,{a:b for a,b in rec[k].items()if a!='cells'})
        print('steady',rec['steady'],'thermal',set(rec['thermal']))
        for k in ['AD','GD']:
            r=rec[k]
            print(k,r['speedPass'],np.round(np.array(r['pairs'])*100,2))
    return out
if __name__=='__main__':
    (here/'aligned.json').write_text(json.dumps(measure(sys.argv[1]),allow_nan=False,indent=1)+'\n')
