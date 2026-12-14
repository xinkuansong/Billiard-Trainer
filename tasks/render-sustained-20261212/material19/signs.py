"""Check topology only. FP GPU images are separately read back."""
from itertools import product
from collections import Counter
from probe import codes,folder
import json
def original(ds):
    out=[]
    for i,a in enumerate(ds):
        j=(i+1)%4
        b=ds[j]
        if a>=0:out.append(i)
        if (a>=0)!=(b>=0):out.append(('intersection',i,j))
    return list(zip(out,out[1:]+out[:1])) if len(out)>=3 else []
def check():
    f=codes()['fast']
    assert 'all(hemi19<0.0)' in f and 'all(hemi19>=0.0)' in f
    assert f.count('lengthC>0.0000001')==4 and f.count('atan2(')==4
    indices=[f.index(f'normalize(v[{i}]),b=normalize(v[{(i+1)%4}])')for i in range(4)]
    assert indices==sorted(indices)
    paths=Counter()
    for ds in product([-1,0,1],repeat=4):
        expected=original(ds)
        if max(ds)<0:mode='below';actual=[]
        elif min(ds)>=0:mode='above';actual=[(0,1),(1,2),(2,3),(3,0)]
        else:mode='original';actual=original(ds)
        assert actual==expected
        paths[mode]+=1
    print(dict(paths))
    assert paths==dict(below=1,above=16,original=64)
if __name__=='__main__':check()
