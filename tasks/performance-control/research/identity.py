"""Audit same-shot identity separately from native display timing. Never normalize a pass."""
from pathlib import Path
import json, re, struct, hashlib
if not __debug__:
    raise RuntimeError('Assertions required')
root=Path(__file__).resolve().parents[3]
box=root/'output'
def job(tag):
    return box/('performance-daily-wave'+tag+'-20261214')
def read(p):
    return json.loads(p.read_bytes())
def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()
def f(bits):
    return struct.unpack('<f',struct.pack('<I',int(bits)))[0]
def pair(e):
    m=re.fullmatch(r'ballBall\(ballA: "(.*?)", ballB: "(.*?)"\)',e[1])
    return list(m.groups()) if m else None
def identity(e):
    # Classify occurrences for forensics only. Retain names, order and times separately.
    return sorted(pair(e)) if pair(e) else e[1]
def delta(x,y):
    if set(x)!=set(y): return None
    return {k:max(abs(f(a)-f(b))for a,b in zip(x[k],y[k]))for k in x if x[k]!=y[k]}
paths={'W65-A':job('65')/'rack/device/A','W65-B':job('65')/'rack/device/B',
       'W66':job('66')/'device/shot','W67':job('67')/'launch/device/shot'}
for tag in ('A1','B1','B2','A2'):
    folder=job('69')/'device'/tag
    paths['W69-'+tag]=folder
control=read(paths['W66']/'state.json')
ref=control['solved']
audit={}
for tag,path in paths.items():
    s=read(path/'state.json')
    if s.get('status')!='done':
        audit[tag]=dict(status=s.get('status'))
        continue
    v=s['solved']
    ev=v['events']
    assert s['keys65']==control['keys65']
    poses=s.get('initial') or [s['samples'][0]['nodes'][k] for k in s['keys65']]
    assert len(poses)>=16
    center=[k for k,p,q in zip(s['keys65'],poses,control['initial']) if p[12:15]!=q[12:15]]
    fields=['choice','cameraFOV','msaa','size','maxRate','closeup']
    changed=[k for k in fields if k in s and s.get(k)!=control.get(k)]
    changed.extend(k for k in ('camera','angle','direction','strike','free','fov','focus','firstContact','gain') if v.get(k)!=ref.get(k))
    primary=v['final']
    rows=dict(status='done',stateHash=sha(path/'state.json'),unrecorded=[k for k in fields if k not in s],centerDiff=center,inputDiff=changed,
        strictSolved=v==ref,strictNext=s['next']==control['next'],strictBallPoses=poses[:16]==control['initial'][:16],
        fieldsDifferent=[k for k in sorted(set(ref)|set(v)) if ref.get(k)!=v.get(k)],
        strictEvents=ev==ref['events'],typeAndParties=[identity(e) for e in ev]==[identity(e) for e in ref['events']],
        pairs=[dict(index=i+1,order=pair(e),timeBits=e[0]) for i,e in enumerate(ev) if pair(e)],
        firstIndexDifferent=next((i+1 for i,(a,b) in enumerate(zip(ev,ref['events'])) if a!=b),None),
        durationUs=(f(v['time'])-f(ref['time']))*1e6,
        finalDelta=delta(primary,ref['final']),pocketed=v['pocketed'],rule=s['samples'][-1].get('rule'))
    audit[tag]=rows
assert all(row['status']=='done' for row in audit.values())
def cross_pairs():
    from itertools import combinations
    data={k:read(p/'state.json') for k,p in paths.items() if k.startswith('W69-')}
    for a,b in combinations(data,2):
        l,r=data[a],data[b]
        def diff(x,y):
            return sorted(k for k in x.keys()|y.keys() if k not in x or k not in y or x[k]!=y[k])
        x,y=l['samples'][-1],r['samples'][-1]
        yield dict(left=a,right=b,solved=diff(l['solved'],r['solved']),next=diff(l['next'],r['next']),
                   board=diff(x['board'],y['board']),sameRule=x['rule']==y['rule'])
if __name__=='__main__':
    audit['W69-cross']=list(cross_pairs())
    print(json.dumps(audit,indent=2,ensure_ascii=False))
