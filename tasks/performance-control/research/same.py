"""Check native same-game controls and report every changed pixel, without masking."""
import json, hashlib
from pathlib import Path
from collections import Counter
import numpy as np
from PIL import Image
if not __debug__: raise RuntimeError("assertions required")
def read(p):
    return json.loads(p.read_bytes())
def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()
def compare(left,right):
    dif=right-left
    mask=(dif!=0).any(2)
    y,x=np.nonzero(mask)
    # Never discard contiguous differences, alpha, borders, text or shaded areas.
    adj=mask & (np.pad(mask,1)[0:-2,1:-1] | np.pad(mask,1)[1:-1,0:-2] |
                np.pad(mask,1)[2:,1:-1] | np.pad(mask,1)[1:-1,2:])
    hist=Counter(tuple(row.tolist()) for row in dif[mask])
    result=dict(changed=len(y),touching4=int(adj.sum()),byChannel=np.count_nonzero(dif,axis=(0,1)).tolist(),
        peak=int(np.abs(dif).max()),over1=int((np.abs(dif)>1).any(2).sum()),
        distinctSteps=len(hist),steps=[[list(k),v] for k,v in hist.most_common(12)],
        signedSum=dif.sum((0,1)).tolist(),editedMaskSHA=hashlib.sha256(np.packbits(mask)).hexdigest())
    if len(y)<=500:
        result["points"]=[[int(i),int(j),left[j,i].tolist(),right[j,i].tolist()] for j,i in zip(y,x)]
    return result
def image(p):
    with Image.open(p) as im:
        assert im.size==(1640,2360) and im.mode=='RGBA'
        key={k:hashlib.sha256(v).hexdigest() if isinstance(v,bytes) else str(v)
                for k,v in im.info.items() if k in ('icc_profile','srgb','gamma','chromaticity')}
        return np.array(im,dtype=np.int16),key
def receipt(row,frozen):
    rid=row['receipt']
    events=row['events']
    g,=[e for e in events if e['event']=='get' and e['id']==rid]
    s,=[e for e in events if e['event']=='shown' and e['id']==rid]
    groups={}
    for e in sorted((e for e in events if e.get('start',0)>=row['start']),key=lambda v:v['start']):
        if e['event']=='will': groups[e['start']]=[e]
        elif e['event'] in ('get','did') and groups: groups[max(groups)].append(e)
    a,=[a for a in groups.values() if g in a]
    w=a[0]
    assert len(a)==3 and len({e['thread'] for e in a})==1
    d,=[e for e in a if e['event']=='did']
    assert s['time']>max(d['end'],g['time'])>row['start']
    assert w['poses']==frozen['poses'] and w['p']==d['p']==frozen['eye']
    assert w['m']==d['m']==frozen['modelEye'] and [g['width'],g['height']]==frozen['size']
    return s['time']
def group(p,ref):
    state=read(p/'state.json')
    out=dict(status=state['status'],stateSHA=sha(p/'state.json'),frames={},diff={})
    folders=list((p/'images').rglob('records.json'))
    if not folders: return out
    log,=folders
    root=log.parent
    meta=root/'frozen.json'
    scene=read(meta)
    mode=p.name
    assert scene['geometry']==ref['geometry'] and scene['fragment']==ref['fragment']
    assert sorted(scene['visible'])==sorted(ref['sparse' if mode=='sparse' else 'full'])
    assert len(scene['lights'])==2 and len(scene['slots'])==64
    out.update(recordSHA=sha(log),frozenSHA=sha(meta),visible=len(scene['visible']))
    seen=set()
    last=0
    for index,row in enumerate(read(log)):
        tag=row['tag']
        assert tag==['N','same','B','restore'][index]
        assert row['pid']==state['pid'] and row['mode']==mode and row['state']==sha(meta)
        assert row['surface']==ref['B' if tag=='B' else 'N']
        file=root/(tag+'.png')
        assert sha(file)==row['png']
        assert row['receipt'] not in seen and row['start']>last
        seen.add(row['receipt'])
        last=receipt(row,scene)
        arr,profile=image(file)
        out['frames'][tag]=dict(id=row['receipt'],shown=last,sha=row['png'],profile=profile)
        if tag=='N': base=arr
        else: out['diff'][tag]=compare(base,arr)
    out['stable']=len(out['frames'])==4 and not any(out['diff'][t]['changed'] for t in ['same','restore'])
    out['allExact']=out['stable'] and not out['diff']['B']['changed']
    return out
def run(root):
    ev=Path((root/'run.txt').read_text().strip())/'evidence'
    ref=read(ev/'frozen.json')
    assert ref['B']=='029ad2fb2a1e3866c1b30f747172a8bb9905183dd4d6d08cd34a8a92ffcc51c0'
    assert ref['N']=='8c41d7918fad9bff1a6a4c8d85fd4084bfd73035fca38c216dfcd9307060d2d6'
    return {k:group(root/'device'/k,ref) for k in ('low','third','sparse')
            if (root/'device'/k/'state.json').is_file()}
if __name__=='__main__':
    import sys
    data=run(Path(sys.argv[1]) if len(sys.argv)>1 else
             Path(__file__).resolve().parents[3]/'output/performance-daily-wave73-20261214')
    assert data
    print(json.dumps(data,indent=1,ensure_ascii=False,allow_nan=False))
