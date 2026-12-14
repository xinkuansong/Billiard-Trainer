"""Compare spatial footprints only. Never infer hardware tiles or subtract times across launches."""
from probe import prior,folder,sealed,digest
from remainder import initial
from collections import Counter
import numpy as np, json,zlib
def regions(pose,job):
    def info(j,key):return json.loads(sealed('Lamps/'+pose+key+'.json',j))
    def frame(j,k):
        sha=k if k=='aligned' else next(v['sha']for v in info(j,'')['images']if v['arm']==k)
        b=zlib.decompress(sealed('Lamps/'+pose+'-'+sha+'.deflate',j),-15)
        if k!='aligned':assert digest(b)==sha
        return np.frombuffer(b,'u1').reshape(1640,2360,4).astype('i2')
    def diff(a,b):return np.abs(a-b).max(2)
    for j in (initial,prior):
        for k in ('w','h','camera','exposure','format','aa','hdr','gpu'):
            assert info(j,'-config')[k]==info(job,'-config')[k]
        assert info(j,'-start')['source']==info(job,'-start')['source']
        assert info(j,'-start')['lights']==info(job,'-start')['lights']
    ref=frame(job,'A')
    l,v=[diff(frame(job,k),ref)for k in 'LV']
    a=frame(initial,'A')
    p=diff(frame(initial,'P'),a)
    orig=frame(prior,'A')
    marker=frame(prior,'aligned')
    d=((marker[:,:,2]-marker[:,:,1])>64)&(diff(marker,frame(prior,'D'))>32)
    high=d&(marker[:,:,0]-marker[:,:,1]>64)
    n=lambda a:int(np.count_nonzero(a))
    stable=(diff(orig,ref)<=1)&(diff(a,ref)<=1)
    mat=info(job,'-inventory')['materials']
    out=dict(materials={k:dict(Counter(str(r[k])for r in mat)) for k in ('oldGate','alpha','alphaDefault','customProgram','depth','blend','opaque','wood','ball','cue')},
        selectedX=dict(Counter(r['name']for r in mat if r.get('X'))),
        changedAgt1=[n(diff(ref,b)>1) for b in [a,orig]])
    for name,keep,t in [('all',np.ones_like(stable),0),('stable',stable,8)]:
        bed=(p>t)&keep
        far,near=[(x>t)&keep for x in [l,v]]
        out[name]=dict(plane=n(bed),L=n(far),V=n(near),both=n(far&near),xorP=n(bed^(far|near)),
          D=n(d&keep),DandV=n(d&near),DandL=n(d&far),Donly=n(d&keep&~far&~near),
          Lmiss=n(far&~d),L64marked=n(far&high),L8marked=n(far&d&~high),
          VofP=n(near&bed)/n(bed),VofMiss=n(near&bed&~d)/n(bed&~d))
    out['blocks']={}
    for size in [4,8,16,32,64]:
        def blocks(z):
            pad=np.pad(z,[(0,(-s)%size)for s in z.shape])
            return pad.reshape(pad.shape[0]//size,size,-1,size).any((1,3))
        f,b=blocks(l>0),blocks(v>0)
        out['blocks'][size]=dict(total=n(f|b),mixed=n(f&b),onlyL=n(f&~b),onlyV=n(b&~f))
    print(pose,out['all'],out['stable'],out['blocks'][16],out['selectedX'],out['materials'])
    return out
if __name__=='__main__':
    job=json.loads((folder/'other.json').read_text())['job']
    result={p:regions(p,job)for p in ('third','first')}
    (folder/'regions.json').write_text(json.dumps(result,indent=1,ensure_ascii=False)+'\n')
