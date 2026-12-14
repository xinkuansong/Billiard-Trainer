"""Offline, index-only thought experiment. Run from the repo root. W27 UUID only."""
from contextlib import redirect_stdout
from hashlib import sha256
from io import StringIO
from pathlib import Path
import json
import runpy
import struct

with redirect_stdout(StringIO()):
    r = runpy.run_path(str(Path(__file__).resolve().parents[1]/'w27/map_capture.py'))
cmd, u, trace = (r[k] for k in ('cmd','u','trace'))
identity = {}
passes = []
for ix, start in enumerate(r['starts']):
    rowset = {a['offset']:a for a in r['passes'][ix]['identified']}
    encoder = u(cmd[start][3],32)
    streams = {}
    seen = []
    for pos,tag,sig,d in cmd[start+1:]:
        if u(d)!=encoder:
            break
        if tag==-16279:
            pipeline = u(d,8)
        if tag==-16278:
            streams[u(d,24)] = (u(d,8),u(d,16))
        if tag==-16277:
            n=int(sig.split(b'@')[1].split(b't')[0])
            first=u(d,8+16*n)
            assert u(d,16+16*n)==n
            for j in range(n):
                streams[first+j] = (u(d,8+j*8),u(d,8+8*n+8*j))
        if pos not in rowset:
            continue
        a=rowset[pos]
        assert tag==-16248 and r['pipelines'][pipeline].decode()==a['pipeline']
        desc=struct.unpack('<476Q', r['block'](r['pipelines'][pipeline]))
        assert desc[3]==desc[97]==31
        # Cross-check the empirical pipeline layout with vertexBuffer reflection records.
        layout={desc[100+i*3]:(desc[98+i*3],desc[99+i*3],i)
                for i in range(31) if desc[98+i*3]}
        expected={18:(30,0,0),19:(30,0,1),20:(29,0,6)}
        if a['indices']!=48429:
            expected[21]=(31,0,2)
        assert layout==expected
        flags={}
        for _,t,_,e in r['res']:
            if t==-12272 and e[:8]==struct.pack('<Q',pipeline) and e[12:].startswith(b'vertexBuffer.'):
                flag,slot,_,_,_,width=struct.unpack_from('<6I',e,44)
                assert width==desc[4+3*slot] and flag in (0,1)
                flags[slot]=flag
        assert flags.keys()==layout.keys()
        bindings=[]
        for slot, stride in zip(sorted(layout),[12,12,8,16]):
            handle,offset=streams[slot]
            assert not offset and stride==desc[4+3*slot]
            bindings.append((r['indices'][handle].decode(),stride))
        key=a['indices']
        value=(a['material'],a['indexResource'],bindings)
        assert identity.setdefault(key,value)==value
        seen.append(dict(count=key,flags=flags,vertexFunction=desc[1]))
    assert len(seen)==4 and seen[0]['vertexFunction']==seen[2]['vertexFunction']
    passes.append(seen)
assert passes[:2]==passes[2:]
assert all(a['flags'].get(21,0)==int(a['count']==58830) for p in passes for a in p)

def groups(ids,k):
    return sum(len(set(ids[i:i+k])) for i in range(0,len(ids),k))

def compare(ids,streams):
    first={}
    mapping={}
    for i in set(ids):
        record=tuple(b[i*w:(i+1)*w] for b,w in streams)
        assert all(len(s)==w for s,(_,w) in zip(record,streams))
        mapping[i]=first.setdefault(record,i)
    # Remap to the first occurrence in index order and compare the expanded bytes.
    canonical={}
    out=[canonical.setdefault(mapping[i],i) for i in ids]
    for b,w in streams:
        assert all(b[j*w:(j+1)*w]==b[canonical[i]*w:(canonical[i]+1)*w] for j,i in mapping.items())
    return dict(unique=len(set(out)),per96=groups(out,96),per384=groups(out,384))

summary=[]
hashes={}
def read(name):
    data=(trace/name).read_bytes()
    hashes[name]=sha256(data).hexdigest()
    return data

for count,(material,index,bindings) in identity.items():
    ids=struct.unpack_from('<%dI'%count,read(index))
    streams=[(read(name),width) for name,width in bindings]
    exact=compare(ids,streams)
    conditional=compare(ids,streams[:3]) if material!='TaiNi' and len(streams)==4 else exact
    summary.append(dict(name=material,count=count,index=index,bindings=bindings,
        original=dict(unique=len(set(ids)),per96=groups(ids,96),per384=groups(ids,384)),
        allStreams=exact,ifTangentUnused=conditional))
totals={k:{m:sum(row[k][m] for row in summary) for m in ('unique','per96','per384')}
    for k in ('original','allStreams','ifTangentUnused')}
print(json.dumps(dict(capture=r['meta']['(uuid)'],passes=passes,draws=summary,totals=totals,sha256=hashes),indent=2))
