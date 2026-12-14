"""Reconcile the strict trial's XCTest failures with the per-pair diagnostic rerun."""
import base64
from collections import Counter
import json
import math
from pathlib import Path
import re
import struct
import sys

from matrix import archive, read, sha, require, classify, BLOCKS, ids, D


def compare(first,second):
    location = Path((first/'location.txt').read_text().strip())
    info = read(location/'matrix.json')
    scan = info['scan']
    new = archive(second)
    raw = (first/'Matrix.log').read_text()
    messages = [s for s in raw.splitlines() if 'error: -[' in s]
    mismatch,changes = [],[]
    def pair(v): return struct.pack('ff',*v)
    actual = Counter()
    for line in messages:
        coords = re.findall(r'\[([-0-9.e+]+), ([-0-9.e+]+)\]',line)
        require(len(coords)==2 and '.swift:96:' in line,'unrecognised failure '+line)
        actual[tuple(pair(list(map(float,v))) for v in coords)] += 1
    expected = Counter()
    count = 0
    for block in BLOCKS:
        key = sha('/'.join([scan]+ids(block)).encode())
        wrapper=read(location/scan/(key+'.json'))
        payload=base64.b64decode(wrapper['payload'],validate=True)
        require(sha(payload)==wrapper['sha'] and wrapper['key']==key,'original digest')
        group=json.loads(payload)
        require([r['id'] for r in group]==ids(block),'original IDs')
        for old in group:
            r=new[old['id']]
            count+=1
            for k in 'AB':
                if k not in r: continue
                s=r[k]
                sn=s.get('snapshot')
                if sn and sn['center']!=s['impact']:
                    require(classify(r)[0]=='unknown','mismatch not quarantined')
                    n=2 if k=='B' and 'replay' in r else 1
                    expected[pair(s['impact']),pair(sn['center'])]+=n
                    mismatch.append(dict(id=r['id'],side=k,checks=n,time=s['time'],
                                         impact=s['impact'],presentation=sn['center'],
                                         distanceMicrons=math.dist(sn['center'],s['impact'])*1e6))
                s.pop('snapshot',None)
            if r!=old:
                changes.append(r['id'])
    require(count==33600,'first matrix incomplete')
    print(json.dumps(dict(compared=count,changed=changes,strictFailures=len(messages),
                          matchedFailures=actual==expected,pairs=mismatch),ensure_ascii=False,indent=2))
    require(actual==expected,'failure mapping')
    require(not changes,'changed physics rows')


if __name__=='__main__':
    compare(Path(sys.argv[1]),Path(sys.argv[2]))
