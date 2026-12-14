"""W71 whole-image differences and localization. No tolerance or masked pass."""
import json
import numpy as np
from PIL import Image
from aim import box,report,read,digest
if not __debug__:raise RuntimeError('Assertions required')
tags=['A1','B1','B2','A2']
def collect():
    states=[]
    for tag in tags:
        assert digest(box/tag/'state.json')==report[tag]['sources']['state.json']
        v=read(box/tag/'state.json')
        assert v['keys65'][-1]=='cueBall'
        states.append(v)
    base=states[0]
    cue=[]
    for s in states:
        assert s['keys65']==base['keys65']
        for u in [s,base]:assert len(u['initial'])==18
        for i,k in enumerate(s['keys65']):
            for a,b in [(s['initial'][i],base['initial'][i]),
                       (s['samples'][-1]['nodes'][k],base['samples'][-1]['nodes'][k])]:
                assert (a==b or k=='cueBall') and a[12:15]==b[12:15]
        cue.append(tuple(s['initial'][15]))
    assert len(set(cue))==4
    out={}
    y,x=np.mgrid[:2360,:1640]
    rect=(x>=726)&(x<=913)&(y>=1558)&(y<=1736)
    for when in ['start','end']:
        key=when+'.png'
        out[when]={}
        frames={}
        for name in tags:
            path=box/name/key
            assert digest(path)==report[name]['sources'][key]
            frames[name]=np.asarray(Image.open(path)).astype('i2')
            assert frames[name].shape==(2360,1640,4)
        for left,right in [('A1','B1'),('A2','B2'),('A1','A2'),('B1','B2')]:
            dif=np.abs(frames[left]-frames[right]).max(2)
            outside=dif[~rect]
            out[when][left+right]=dict(changed=int((dif>0).sum()),peak=int(dif.max()),
                outside=int((outside>0).sum()),peakOutside=int(outside.max()),
                over1Outside=int((outside>1).sum()),over4Outside=int((outside>4).sum()))
    return out
if __name__=='__main__':
    print(json.dumps(collect(),indent=2))
