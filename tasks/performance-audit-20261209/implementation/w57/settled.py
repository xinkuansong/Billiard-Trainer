"""An independent check of the stable camera pose. Does not reclassify any unmatched input."""
from pathlib import Path
import json,sys,struct,hashlib
h=Path(__file__).resolve().parent
t=Path(sys.argv[1])
o=h/'gate' if t.name=='gate' else h
d=t/'timing'
def read(p):return json.loads(p.read_bytes())
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def value(v):return struct.unpack('f',struct.pack('I',v))[0]
s=read(d/'state.json')
a=read(o/'timing.json')
disp=read(d/'display.json')
assert a['source']==disp['raw']==sha(d/'state.json')
assert a['identity']==sha(d/'identity.json') and read(d/'identity.json')['display.json']==sha(d/'display.json')
out=[]
for sample,r in zip(s['samples'],a['runs'],strict=True):
    last=sample['inputs'][-1]
    target=sample['pressed']['worldPose']
    assert sample['mode']==r['mode']
    frames={x['idx']:x for x in disp['frames']if x['n']==sample['n']}
    offset={i:abs(value(v)-value(last['pose'][i]))for i,v in enumerate(target)if v!=last['pose'][i]}
    first=None
    for row in r['rows']:
        f=frames[row['k']]
        if not row.get('appMatch') or f['will']<=last['end']:continue
        if f['m']==f['didM']==target and f['p']==f['didP'] and f['m'][12:15]==f['p'][12:15]:
            first=dict(k=row['k'],swap=row['swap'],exactInput=row['input'])
            break
    line=dict(mode=r['mode'],aimSame=last['aim']==sample['pressed']['direction']==sample['after']['direction'],
        cameraSame=target==sample['after']['worldPose'],firstSettledPose=first,inputToSettledAbsDelta=offset)
    print(line)
    out.append(line)
(o/'settled.json').write_text(json.dumps(dict(source=sha(o/'timing.json'),rows=out),indent=1)+'\n')
