"""Compare two existing captures with the no-gesture W55 case. Count color pairs only, never change pass/fail."""
from phase import *
import numpy as np
from PIL import Image
box=root/'output/local-test-runs/81e2de549c7f4c2dbda1ee7ff773339c/evidence/result'
old=read(here.parent/'w55/diagnosis.json')['png']['control']
source=read(original)['runs']
def arr(p,digest):
    assert sha(p)==digest
    with Image.open(p) as im:
        assert im.mode=='RGBA'and 'srgb'in im.info
        return np.asarray(im,dtype=np.int16)
oldA,oldB=[arr(box/(k+'.png'),old[k]) for k in ('before','still')]
a,b,c,d=[arr(data/k/'start.png',source[k]['sources']['start.png']) for k in ('A1','A2','B1','B2')]
def pairs(a,b,mask):
    return Counter(map(tuple,np.hstack([a[mask],b[mask]]).tolist()))
x=pairs(oldA,oldB,(oldA!=oldB).any(2))
reverse={v[4:]+v[:4]for v in x}
def summary(mask):
    y=pairs(a,b,mask)
    return dict(n=sum(y.values()),same=sum(v for k,v in y.items()if k in x),reverse=sum(v for k,v in y.items() if k in reverse),
       reverseDistinct=sum(k in reverse for k in y),unique=len(y),alsoBothB=int((mask&(b==c).all(2)&(b==d).all(2)).sum()))
mask=(a!=b).any(2)
outside=mask.copy()
outside[1558:1737,726:914]=False
result=dict(W55=dict(changed=sum(x.values()),unique=len(x),source=old),W71=dict(start={k:v['sources']['start.png']for k,v in source.items()},
    fullSameArm=summary(mask),diagnosticOutside=summary(outside)))
print(result['W71']['fullSameArm'],result['W71']['diagnosticOutside'])
(here/'color.json').write_text(json.dumps(result,indent=1)+'\n')
