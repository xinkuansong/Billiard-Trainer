"""Extend the existing four-frame compositor records through release without assuming a screen swap."""
from pathlib import Path
import json,sys,statistics
h=Path(__file__).resolve().parent
source=h.parent/'w45/reads.py'
code=source.read_text().split('    first=[]')[0]
code=code.replace('0<=ts(r,\'start\')<200','0<=ts(r,\'start\')<a["release"]+300')
code=code.replace("ts(r,'timestamp')<260","ts(r,'timestamp')<a['release']+340")
code+="""
    seen=load('reads')['frames']
    m=load('metrics')
    issues=[f for f in o['frames']if 0<f['issue']<a['release']]
    assert [r['seq']for r in seen]==[r['seq']for r in issues[:4]]
    laterReads=[]
    for f in issues[4:]:
        entry=dict(seq=f['seq'],issue=f['issue'],firstRead=None,ui=None)
        laterReads.append(entry)
        key,sid=next((k,s)for k,(seq,s)in draw.items()if seq==f['seq'])
        assert sum(seq==f['seq']for seq,s in draw.values())==1
        w,=[r for r in writes if r['cmd']==key and r['layer']=='3D' and r['surface']==sid]
        nxt=next((r for r in writes if r['surface']==sid and r['t']>w['t']),None)
        if not nxt:
            entry['reason']='no next write'
            continue
        for pair,group in reads.items():
            hit=[r for r in group if r['layer']=='3D'and r['surface']==sid and w['t']<r['t']<nxt['t']]
            if not hit:continue
            match,=hit
            view,=[r for r in group if r['layer']=='UI']
            assert match['t']==view['t']
            last=max((x for x in writes if x['surface']==view['surface']and x['t']<match['t']),key=lambda r:r['t'])
            entry.update(firstRead=match['t'],ui=ui.get(last['cmd']),group=pair)
            break
        if entry['firstRead']is None:entry['reason']='no paired read before reuse'
    cohort=[dict(seq=r['seq'],issue=r['issue'],firstRead=r['firstRead'],ui=r['reads'][0]['root']if r['reads']else None)for r in seen]+laterReads
    valid=[r for r in cohort if r['firstRead'] is not None]
    assert all(x['firstRead']<y['firstRead']for x,y in zip(valid,valid[1:]))
    def summarize(rows):
        if not rows:return None
        return dict(n=len(rows),median=round(statistics.median(rows),5),p95=round(sorted(rows)[(len(rows)*95-1)//100],5),peak=round(max(rows),5))
    same=[(x,y)for x,y in zip(cohort,cohort[1:])if x['firstRead'] is not None and y['firstRead'] is not None]
    summary=dict(inputs=m['input'],draws=len(issues),found=len(valid),currentEye=sum(f['commitAtSample']in f['eye']for f in issues),
        noEye=[f['seq']for f in issues if f['commitAtSample']not in f['eye']],pairs=len(same),
        reuse=sum(x['ui']==y['ui'] and x['ui']is not None for x,y in same),missingUI=sum(r['ui']is None for r in valid),
        gaps=summarize([y['firstRead']-x['firstRead']for x,y in same]),
        after90=summarize([y['firstRead']-x['firstRead']for x,y in same if x['issue']>=90]))
    print(mode,summary)
    (out/'sustained.json').write_text(json.dumps(dict(sha=m['motion'],summary=summary,frames=cohort),indent=1)+'\\n')
"""
exec(compile(code,str(source),'exec'),dict(__file__=str(h/'reads.py'),statistics=statistics))
