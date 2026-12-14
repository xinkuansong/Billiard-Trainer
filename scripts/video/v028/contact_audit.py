"""Account for contact ambiguities without substituting a later velocity into the official result."""
import json
import math as m
import sys
from collections import Counter
from pathlib import Path
from matrix import archive, read, classify, shot_problem, D, require


def details(s):
    snap=s['snapshot']
    v=snap['targetFrames']
    return dict(t=s['time'],gap_um=(m.dist(s['impact'],s['other'])-D)*1e6,
                firstZero=bool(v and v[0][1:]==[0,0]),sameTime=bool(v and v[0][0]==v[-1][0]==s['time']),
                laterVelocity=bool(v and m.hypot(*v[-1][1:])>0),
                absent='out' not in s,velocityFrames=v,centers=snap['cueFrames'])


def summary(folder):
    data=archive(folder)
    trials=read(folder/'replay.json')['cases']
    flag=Counter()
    hist=Counter()
    ambiguity=Counter()
    gaps=[]
    missing=[]
    for r in data.values():
        for k in 'AB':
            if k not in r: continue
            s=r[k]
            hist[(k,s['termination'],s['outcome'])]+=1
            if not s.get('contacts'):
                flag[k+'NoHit']+=1
                continue
            if 'snapshot' not in s:
                flag[k+'NoSnapshot']+=1
                continue
            if 'out' not in s:
                missing.append(r['id']+'/'+k)
                require(classify(r)[0]=='unknown','unmarked missing departure')
            reason=shot_problem(r,s)
            if reason:
                d=details(s)
                ambiguity[(k,reason,d['absent'],d['firstZero'],d['sameTime'],d['laterVelocity'])]+=1
                gaps.append(d['gap_um'])
    out=dict(histogram=[[*keys,n] for keys,n in sorted(hist.items())],flags=flag,
             ambiguity=[[*keys,n] for keys,n in sorted(ambiguity.items())],missing=len(missing),
             gapRange=[min(gaps),max(gaps)],W2=details(next(r['A'] for r in trials if r['id']=='30_30_0_20_30_0')))
    return out


if __name__=='__main__':
    print(json.dumps(summary(Path(sys.argv[1])),indent=2))
