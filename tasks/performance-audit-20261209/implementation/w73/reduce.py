"""Validate every W73 stage, including the two N controls. No masks or pixel tolerance."""
from pathlib import Path
import sys,hashlib,json,collections
import numpy as np
from PIL import Image
if not __debug__:raise RuntimeError('assertions required')
h=Path(__file__).resolve().parent
read=lambda p:json.loads(p.read_bytes())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def save(p,v):p.write_text(json.dumps(v,indent=1,ensure_ascii=False,allow_nan=False)+'\n')
def image(path):
    with Image.open(path)as im:
        assert im.size==(1640,2360) and im.mode=='RGBA'
        return np.asarray(im,dtype=np.int16)
def pixels(x,y):
    delta=np.abs(x-y)
    rows,cols=np.where(np.any(delta>0,axis=2))
    return dict(changed=len(rows),alpha=int(np.count_nonzero(delta[:,:,3])),peak=int(delta.max()),over1=int((delta.max(2)>1).sum()),
        bbox=[int(cols.min()),int(rows.min()),int(cols.max()),int(rows.max())] if len(rows) else [],
        first=[[int(i),int(j),x[j,i].tolist(),y[j,i].tolist()]for j,i in zip(rows[:20],cols[:20])])
def collect(p,f):
    s=read(p/'state.json');mode=p.name;pid=s['pid']
    assert pid==read(p/'launch.json')['result']['process']['processIdentifier'] and read(p/'args.json')==f['launch'][mode]
    folder=p/'images'
    if not(folder/'records.json').exists() and folder.is_dir():
        child=list(folder.glob('*/records.json'))
        if len(child)==1:folder=child[0].parent
    out=dict(status=s['status'],pid=pid,stateSHA=sha(p/'state.json'),partial={str(x.relative_to(folder)):sha(x)for x in folder.rglob('*')if x.is_file()},frames=[],diff={})
    save(p/'result.json',out)
    if s['status']!='quality captured':return out
    assert s['mode']==mode and s['arm']==pid and s['size']==[1640,2360] and s['msaa'] and s['maxRate']==60 and not s['closeup']
    assert s['solved']==s['next']and s['solved']['complete']and s['solved']['current']and not s['buttonStart']and not s['buttonEnd']
    assert s['start69']==s['final69'] and s['start69']['shas']==[f['N']]
    base=read(folder/'frozen.json');records=read(folder/'records.json')
    assert len(records)==4 and len(base['keys'])==16 and len(base['lights'])==2
    expected=f['sparse'if mode=='sparse'else'full']
    assert sorted(base['visible'])==sorted(expected) and base['size']==s['size']
    assert base['slots']==s['start69']['slotBits'] and len(base['slots'])==64
    assert all(base[k]==f[k]for k in ('geometry','fragment'))
    assert all(u['active']and u['charging']==1 and u['thermal']==0 and not u['lowPower'] for u in s['samples'])
    a,b=s['samples'][1:3]
    assert a['phase']=='ready' and b['phase']=='restored' and a['first']==(mode=='low')
    for u in (a,b):
        assert u['attached']and not u['playing']and not u['moving']and u['target']=='_1'and u['velocity']==2
        assert u['board']==expected and u['pose']==base['modelEye'] and u['shot']==0
    assert a['aim']==b['aim'] and a['nodes']==b['nodes']
    ids=set()
    for row,tag in zip(records,['N','same','B','restore']):
        file=folder/(tag+'.png')
        assert row['tag']==tag and row['surface']==f['B' if tag=='B'else'N']
        assert row['mode']==mode and row['pid']==pid and row['state']==sha(folder/'frozen.json')and row['png']==sha(file)
        events=row['events'];rid=row['receipt']
        assert rid not in ids
        ids.add(rid)
        def get(k):return sorted([q for q in events if q['event']==k and q.get('start',row['start'])>=row['start']],key=lambda u:u.get('start',0))
        g,=[e for e in get('get')if e['id']==rid]
        t,=[e['time']for e in get('shown')if e['id']==rid]
        w=max([e for e in get('will')if e['start']<=g['start']],key=lambda u:u['start'])
        until=min([e['start']for e in get('will')if e['start']>w['start']],default=float('inf'))
        d,=[e for e in get('did')if w['start']<=e['start']<until]
        assert sum(w['start']<=e['start']<until for e in get('get'))==1 and t>max(d['end'],g['time'])
        assert g['thread']==d['thread']==w['thread'] and w['poses']==base['poses']
        assert w['m']==d['m']==base['modelEye'] and w['p']==d['p']==base['eye']
        assert [g['width'],g['height']]==s['size']
        out['frames'].append(dict(tag=tag,receipt=rid,shown=t,zero=sum(e['time']==0 for e in get('shown')),sha=sha(file)))
        x=image(file)
        if tag=='N':ref=x
        else:out['diff'][tag]=pixels(ref,x)
    out['sameAndRestored']=all(out['diff'][k]['changed']==0 for k in ['same','restore'])
    out['exact']=out['sameAndRestored']and out['diff']['B']['changed']==0
    if mode=='third':
        x,y,z=[s[t]for t in ['beforeToggle','in2D','back3D']]
        fields=['scene','table','material','camera','reflection','viewport']
        out['reuse']={k: x[k]==z[k] and x[k]!='nil' for k in fields}
        out['toggleDiff']=[k for k in s['returned'].keys()|s['next'].keys()if s['returned'].get(k)!=s['next'].get(k)]
        assert y['mode']in ['topDown2D','topDown2DRotated']and z['mode']==x['mode']=='perspective3D'
        assert all(item['attached'] and item['board']==expected for item in [x,y,z])
        assert z['surface']==x['surface']==f['N'] and s['afterToggle']['shas']==[f['N']]
        out['originAfter']=z['origin']
    save(p/'result.json',out)
    return out
if __name__=='__main__':
    p=Path(sys.argv[1]);print(collect(p,read(h/'frozen.json'))['status'])
