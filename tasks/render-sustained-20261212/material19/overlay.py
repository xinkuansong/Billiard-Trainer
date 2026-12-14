"""Cross-check visible changes at identical camera metadata. No timing across sessions."""
from probe import folder,prior,sealed,digest
from remainder import initial
import numpy as np,json,zlib
def compare(pose):
    def info(job,key):return json.loads(sealed('Lamps/'+pose+key+'.json',job))
    def raw(job,key):
        data=zlib.decompress(sealed('Lamps/'+pose+'-'+key+'.deflate',job),-15)
        if len(key)==64:assert digest(data)==key
        return np.frombuffer(data,'u1').reshape(1640,2360,4).astype('i2')
    def frame(job,arm):
        sha=next(r['sha']for r in info(job,'')['images'] if r['arm']==arm)
        return raw(job,sha)
    a=info(initial,'-config');b=info(prior,'-config')
    assert all(a[k]==b[k]for k in ('w','h','camera','exposure','format','aa','hdr','gpu'))
    assert info(initial,'-start')['source']==info(prior,'-start')['source']
    old=frame(prior,'A');base=frame(initial,'A')
    ref=np.abs(old-base).max(2)
    plane=np.abs(frame(initial,'P')-base).max(2)
    marked=raw(prior,'aligned')
    signal=np.abs(marked-frame(prior,'D')).max(2)
    def count(v):return int(v.sum())
    result=dict(baselineDelta=[count(ref>x)for x in (0,1,8,32)],maxBase=int(ref.max()))
    for t in [32,64,96]:
        hit=(marked[:,:,2]-marked[:,:,1]>t)&(signal>t//2)
        p=plane>0
        both=hit&p
        strict=(ref<=1)&(plane>8)
        result[t]=dict(visible=count(hit),plane=count(p),common=count(both),
          hitOfPlane=count(both)/count(p),planeOfHit=count(both)/count(hit),
          robustArea=count(strict),robustHitFraction=count(strict&hit)/count(strict))
    print(pose,result['baselineDelta'],result['maxBase'],result[64])
    return result
if __name__=='__main__':
    out={k:compare(k)for k in ['first','third']}
    (folder/'overlay.json').write_text(json.dumps(out,indent=1)+'\n')
