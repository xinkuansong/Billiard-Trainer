"""Measure the spatial coherence of the marked branches, not hardware scheduling."""
from report import *
def group(hit,near,w,h,dx,dy):
    def counts(k):
        grid=np.pad(k,((dy,(-k.shape[0]-dy)%h),(dx,(-k.shape[1]-dx)%w)))
        return grid.reshape(grid.shape[0]//h,h,grid.shape[1]//w,w).sum((1,3))
    a,b=counts(hit),counts(near)
    assert a.sum()==hit.sum() and b.sum()==near.sum() and np.all(b<=a)
    full=a==w*h
    unique=full&((b==0)|(b==w*h))
    return [q[full].sum()/q.sum() for q in [a,b,a+7*b]]+[(a[unique]+7*b[unique]).sum()/(a+7*b).sum()]
def scan(job,label):
    trial=json.loads(sealed('Lamps/'+label+'.json',job))
    def pixels(k):
        return np.frombuffer(zlib.decompress(sealed('Lamps/'+label+'-'+k+'.deflate',job),-15),'u1').reshape(1640,2360,4).astype('i2')
    a=pixels('aligned')
    delta=abs(a-pixels(next(r['sha']for r in trial['images']if r['arm']=='D'))).max(2)
    out={}
    for threshold in [32,64,96]:
        hit=(a[:,:,2]-a[:,:,1]>threshold)&(delta>threshold//2)
        near=hit&(a[:,:,0]>a[:,:,1]+threshold)
        n=int(hit.sum());m=int(near.sum())
        out[threshold]=result=dict(hits=n,near=m,directions=8*n+56*m,nearWeight=8*m/(n+7*m))
        for w,h in [(2,2),(8,4),(16,16),(32,32)]:
            x=np.array([group(hit,near,w,h,dx,dy)for dx in [0,w//2] for dy in [0,h//2]])
            result[str(w)+'x'+str(h)]=[x.min(0).tolist(),x.max(0).tolist()]
        if threshold==64:print(label,n,m,result['directions'],result['nearWeight'],np.round([result[k][0]for k in ['2x2','8x4','16x16','32x32']],4))
    return out
if __name__=='__main__':
    job=json.loads((here/'aligned.json').read_bytes())['job']
    out=dict(job=job,columns=['hitShare','nearHitShare','directionShare','singleTierDirectionShare'])
    for k in ('third','first'):out[k]=scan(job,k)
    (here/'tiles.json').write_text(json.dumps(out,indent=1)+'\n')
