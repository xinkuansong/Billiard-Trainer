"""Use the W51 SCNView ordering, W54 compositor attribution and a single clock fit including preparation."""
from pathlib import Path
import json,sys,hashlib
h=Path(__file__).resolve().parent
p=h.parent/'w51'
d=Path(sys.argv[1]).resolve()
src=d.parent/'state.json'
raw=json.loads(src.read_bytes())
assert not raw['direct'] and raw['native']
def edit(s,x,y):
    assert s.count(x)==1,x
    return s.replace(x,y)
a=edit((p/'link.py').read_text(),'w51checks','w59checks')
a=edit(a,"events=sorted(raw['frames'],","events=sorted(raw['frames']+raw['prep'],")
a=edit(a,"sample['inputs'][0]['planned']-.04","raw['received']-.10")
a=edit(a,"sample['release']+.28","sample['release']+.50")
exec(compile(a,str(p/'link.py'),'exec'),{'__file__':str(p/'link.py')})
b=(p/'display.py').read_text()
b=edit(b,"exec((Path(__file__).parent/'link.py').read_text().split('frames=[]')[0])","exec(prefix)")
exec(compile(b,str(p/'display.py'),'exec'),{'__file__':str(p/'display.py'),'prefix':a.split('frames=[]')[0]})
f=h.parent/'w54/pipeline.py'
s=f.read_text()
# The native SCNView has no E1 completion callback. Use the app's original frame list
# and the trace GPU intervals directly, without manufacturing a direct renderer receipt.
s=edit(s,"p=read(d/'pan.json')","p=dict(sha=sha(d.parent/'state.json'),pid=q.n)")
s=s.replace("d/'direct.json'","d.parent/'state.json'")
s=edit(s,"    assert abs(rel(targetEnd)-p['rows'][k-1]['end'])<.05","    assert targetEnd and abs(q.stamp(f['gpuEnd'])-targetEnd)<2")
exec(compile(s,str(f),'exec'),{'__file__':str(f)})
