"""Join the native V028 shards and audit each pair before computing any counts."""
import base64
import gzip
import itertools
import json
import math as m
import sys
from collections import Counter
from hashlib import sha256
from pathlib import Path

from audit import angle, require, vector
from distance import CT, CUT, TP, SPEED, X, Y, D

BLOCKS = list(itertools.product(CT,CUT,TP))
TIPS = list(itertools.product(SPEED,X,Y))
sha = lambda raw: sha256(raw).hexdigest()
read = lambda path: json.loads(path.read_bytes())


def ids(block):
    return ['_'.join(map(str,(*block,*tip))) for tip in TIPS]


def load_shards(e):
    root = Path((e/'location.txt').read_text().strip())
    build = sha((e/'sources.sha256').read_bytes()+(e/'toolchain.txt').read_bytes())
    seed,resume,done = (read(root/(name+'.json')) for name in ('seed','resume','matrix'))
    require(len({s['process'] for s in (seed,resume,done)})==3,'process reuse')
    require(seed['sha']==resume['sha'] and seed['count']==resume['fresh']==175 and resume['computed']==0,'resume')
    require(done['shards']==len(done['counts'])==192 and done['counts'][68]==0 and
            sum(done['counts'])==done['computed'] and set(done['counts'])<={0,175},'matrix ledger')
    require(all(s['build']==build and s['scan']==done['scan'] for s in (seed,resume,done)),'source binding')
    scan = done['scan']
    manifest = []
    with gzip.GzipFile(filename='',mode='wb',fileobj=(e/'matrix.jsonl.gz').open('wb'),mtime=0) as fp:
        for i,block in enumerate(BLOCKS):
            expected = ids(block)
            key = sha('/'.join([scan]+expected).encode())
            obj = read(root/scan/(key+'.json'))
            blob = base64.b64decode(obj['payload'],validate=True)
            require(obj['key']==key and sha(blob)==obj['sha'],key+' digest')
            rows = json.loads(blob)
            require([r['id'] for r in rows]==expected,'ordering '+key)
            manifest.append(dict(block=block,key=key,sha=obj['sha'],computed=done['counts'][i]))
            fp.write(blob+b'\n')
    (e/'shards.json').write_text(json.dumps(manifest,indent=2)+'\n')
    return root


def archive(folder):
    manifest = read(folder/'shards.json')
    require(len(manifest)==len(BLOCKS),'manifest count')
    data = {}
    with gzip.open(folder/'matrix.jsonl.gz','rb') as f:
        for i,(block,line) in enumerate(zip(BLOCKS,f,strict=True)):
            require(sha(line.rstrip(b'\n'))==manifest[i]['sha'] and list(block)==manifest[i]['block'],'shard digest')
            rows = json.loads(line)
            require([r['id'] for r in rows]==ids(block),'ordered IDs')
            for row in rows:
                data[row['id']] = row
    require(len(data)==33600,'ID coverage')
    return data


def shot_problem(r,s):
    if not s['settled'] or s['termination']!='settled' or s['outcome']=='technicalFailure':
        return 'termination'
    if not s.get('access') or not all(k in s for k in ('v0','shaft','offset')):
        return 'strike'
    if abs(angle(vector(r['C'],r['G']),s['shaft'])-s['offset'])>2e-6:
        return 'shaft'
    hits = [e for e in s['events'] if e[0]=='hit']
    pots = {e[1]:e[2] for e in s['events'] if e[0]=='pot'}
    if s['contacts']!=len(hits) or s['scratch']!=('cueBall' in pots) or s.get('pocket')!=pots.get('object'):
        return 'events'
    if s['direct']!=(s['outcome']=='success' and len(hits)==1):
        return 'verdict'
    if s['direct'] and (s['scratch'] or s['events'][0][0]!='hit' or pots.get('object')!='pocket_1'):
        return 'route'
    if not hits:
        return 'contact' if 'impact' in s or s['direct'] else None
    if s.get('first')!='object' or set(hits[0][1:])!={'cueBall','object'}:
        return 'contact'
    sn = s.get('snapshot',{})
    if (sn.get('time')!=s['time'] or sn.get('ball')!=s['first'] or
        sn.get('center')!=s['impact'] or sn.get('other')!=s['other']):
        return 'snapshot'
    gap = (m.dist(s['impact'],s['other'])-D)*1e6
    moved = m.dist(r['T'],s['other'])*1e6
    # Treat unverified separations as unknown even if the engine gives a pot verdict.
    if not ((abs(gap-10)<.11 and moved<.10) or (abs(gap-30)<.11 and abs(moved-15)<.20)):
        return 'gap'
    if not ('out' in s and 'targetVelocity' in s and abs(angle(s['out'],s['targetVelocity']))<1e-6):
        return 'departure'
    return None


def classify(r):
    ct,cut,tp,speed,x,y = map(int,r['id'].split('_'))
    c,t,p = (r[k] for k in 'CTP')
    outside = any(abs(v)>limit-D/2 for pos in (c,t) for v,limit in zip(pos,(1.27,.635)))
    reason = r.get('exclude')
    if outside or x*x+y*y>2500:
        require(reason==('table' if outside else 'tip'),r['id']+' constraints')
    if reason:
        require(reason not in ('table','tip') or outside or x*x+y*y>2500,'false exclusion')
        return ('unknown' if reason in ('angle','distance') else 'excluded',reason)
    g = r['G']
    require(abs(m.dist(c,t)-ct/100)<1e-6 and (tp==0 or abs(m.dist(t,p)-tp/100)<1e-5),r['id']+' distances')
    require(abs(m.dist(g,t)-D)<1e-6 and abs(angle(vector(g,t),vector(t,p)))<2e-6,'ghost')
    require(abs(m.degrees(angle(vector(t,p),vector(c,g)))-cut)<.001 and abs(r['measured']-abs(cut))<.05,'cut')
    if r.get('replay')!=True or r['A'].get('offset')!=0:
        return 'unknown','replay'
    problems = [k+'_'+issue for k in 'AB' if (issue:=shot_problem(r,r[k]))]
    if problems:
        return 'unknown','+'.join(problems)
    return 'valid',('1' if r['A']['direct'] else '0')+('1' if r['B']['direct'] else '0')


def select(data):
    # Prefer a repeatable half-ball layout and one-variable comparisons.
    picks = ['60_30_100_20_0_0','60_0_100_20_0_0','60_30_60_20_0_0']
    for x,y in [(0,30),(0,-30),(-30,0),(30,0)]:
        picks.append(f'60_30_100_20_{x}_{y}')
    picks.extend(f'60_30_100_{v}_0_0' for v in [12,30])
    picks.extend(f'{c}_30_100_20_0_-30' for c in [30,90,120])
    picks.extend(f'{c}_30_100_20_-30_0' for c in [30,90,120])
    picks.extend(f'{c}_30_100_20_0_0' for c in [30,90,120])
    picks.extend(['60_25_100_20_0_0','60_35_100_20_0_0','60_30_30_20_0_0'])
    picks = [i for i in picks if classify(data[i])[0]=='valid']
    # Extra controls are outside the matrix. A negative angle holds out a reverse cut.
    picks += ['60_-30_100_20_0_0','30_30_0_20_30_0','90_30_0_20_0_0','90_30_0_20_0_-30','120_30_0_20_0_-30']
    return picks


if __name__=='__main__':
    e = Path(sys.argv[1])
    if '--select' in sys.argv:
        root = load_shards(e)
        data = archive(e)
        picks = select(data)
        (root/'picks.json').write_text(json.dumps(picks))
        print('candidates',picks)
    else:
        data = archive(e)
    print(Counter(classify(r) for r in data.values()))
