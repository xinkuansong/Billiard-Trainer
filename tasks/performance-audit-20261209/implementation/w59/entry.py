"""Resolve actual warmup swaps using the existing W59 recordings, not only the first nonzero presentedTime."""
from pathlib import Path
import sys,json
h=Path(__file__).resolve().parent
t=Path(sys.argv[1]).resolve()
result={}
for name in ('baseline','cached'):
    d=t/name
    src=d/'timing'
    out=d/'entry'
    out.mkdir(exist_ok=True)
    for f in src.glob('*.xml'):
        if not (out/f.name).exists():(out/f.name).symlink_to(f)
    original=json.loads((d/'state.json').read_bytes())
    raw=dict(original,samples=[dict(n=9,release=original['idle'],inputs=[dict(sent=original['start3D'])])])
    (out/'state.json').write_text(json.dumps(raw))
    # Same association as dragging, scoped to preparation. Use entry and settled timestamps as boundaries.
    code=(h/'join.py').read_text().replace('d=Path(sys.argv[1]).resolve()','d=Path(sys.argv[1]).resolve()').replace("raw['received']-.10","raw['entry']-.10")
    sys.argv[1]=str(out)
    exec(compile(code,str(h/'join.py'),'exec'),dict(__file__=str(h/'join.py')))
    p=json.loads((out/'pipeline.json').read_bytes())
    frames=json.loads((out/'display.json').read_bytes())['frames']
    shift=1000*(frames[0]['will']-raw['start3D'])
    check=[]
    for a in p['rows']:
        if not 0<=a['will']+shift<=400:continue
        b=frames[a['k']-1]
        check.append(dict(k=a['k'],size=[b['w'],b['h']],hits=a['candidates'],**{k:round(a[k]+shift,4) if a.get(k)!=None else None for k in ('will','ready','submit','end','compEnd','swap','receipt')}))
    print(name,check[:4])
    result[name]=check
(h/'entry.json').write_text(json.dumps(result,indent=1)+'\n')
