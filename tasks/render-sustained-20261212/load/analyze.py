"""Offline analysis only. Reuse the PID, timing, capture quality and SHA checks."""
import hashlib
from itertools import groupby
import json
from pathlib import Path
from statistics import mean
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
sys.path.insert(0, str(HERE.parent / 'four'))
from workload import BASE, GAME, check, read_run

read = lambda p: json.loads(p.read_bytes())
digest = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
archive = read(HERE.parent / 'four/workload.json')
labels = ['Device Utilization %', 'Renderer Utilization %', 'Tiler Utilization %', 'CoreAnimationFramesPerSecond']
keys = ['gpu', 'renderer', 'tiler', 'updates']
spans = {
    GAME: dict(session=(0, archive[GAME]['windows']['session']['hostBounds'][1]),
               first180=(0,180), middle=(60,150), tail=(210,320)),
    'aim-02': dict(selected=(19,59.8), before=(19,39), sustained=(39,57)),
    'shots-01': dict(selected=(2,47.8))
}

def identity():
    w = ROOT / 'tasks/performance-audit-20261209/implementation'
    a = read(ROOT / 'output/performance-daily-wave30-20261212/implementation/candidate.json')
    b = read(w/'w34/summary.json')
    c = read(w/'w35/summary.json')
    old = read(HERE.parent/'four/evidence.json')['simulator']['files']
    hashes = {k:v for k,v in a.items() if k.startswith('CuePhys/')}
    hashes[b['source']] = b['production']
    hashes.update(c['candidate'])
    check(len(hashes)==5 and all(digest(ROOT/p)==h for p,h in hashes.items()), 'W30/34/35 drift')
    matches = {}
    for name, row in old.items():
        path = 'CuePhys/Core/Physics/' + name + '.swift'
        matches[name] = row['frozen']==digest(ROOT/path)
    return dict(checked=hashes, matchingW22=matches)

def run(name):
    check(json.loads(json.dumps(read_run(name)))==archive[name], name+' capture changed')
    root = BASE / name
    meta = read(root/'metadata.json')
    zero = read(root/'operation-cue.json')['beginInstructionHostUnix'] if name==GAME else meta['startHostUnix']
    g,c = [],[]
    for x in map(json.loads,(root/'samples.jsonl').read_bytes().splitlines()):
        t,v = x['hostUnix']-zero,x['value']
        if x['kind']=='graphics' and x['hostUnix']-meta['startHostUnix']>1:
            g.append([t]+[v[key] for key in labels])
            check(all(0<=y<=100 for y in g[-1][1:4]),'invalid counter')
        if x['kind']=='cpu' and 'Processes' in v:
            z = dict(zip(meta['processAttributes'],v['Processes'][str(meta['pid'])]))
            c.append((t, v['EndMachAbsTime'], z['cpuTotalSystem']+z['cpuTotalUser']))
    def stats(rows):
        return dict(n=len(rows), **{k: round(mean(x[i] for x in rows),2) for i,k in enumerate(keys,1)},
                    updatesGE58=sum(x[4]>=58 for x in rows),
                    tilerGE50=sum(x[3]>=50 for x in rows))
    windows = {}
    for key,(lo,hi) in spans[name].items():
        rows=[x for x in g if lo<=x[0]<hi]
        cpu=[x for x in c if lo<=x[0]<hi]
        check(len(cpu)>1 and len(rows)>1,'empty window')
        duration=(cpu[-1][1]-cpu[0][1])*meta['machTimeInfo'][1]/meta['machTimeInfo'][2]/1e9
        pct=round(100*(cpu[-1][2]-cpu[0][2])/1e9/duration,2)
        s=stats(rows)
        if key in archive[name]['windows']:
            baseline=archive[name]['windows'][key]
            check(s['n']==baseline['nGraphics'] and pct==baseline['cpuPercentOneCore'],'window mismatch')
        s.update(bounds=[lo,hi],cpuOneCore=pct,cpuSpan=round(duration,3))
        busy=[x for x in rows if x[1]>=90]
        if busy:
            s['ge90']=stats(busy)
        s['longestRun']={}
        for level in (80,85,90):
            groups=[list(seq) for valid,seq in groupby(rows,lambda x:x[1]>=level) if valid]
            if groups:
                seq=max(groups,key=len)
                s['longestRun'][level]=dict(n=len(seq),first=round(seq[0][0],3),last=round(seq[-1][0],3),
                    maxHostGap=round(max((b[0]-a[0] for a,b in zip(seq,seq[1:])),default=0),3))
        windows[key]=s
    return windows,g

if __name__=='__main__':
    results = {name:run(name) for name in spans}
    if '--svg' in sys.argv:
        from plot import chart
        print(chart(results))
    else:
        print(json.dumps(dict(source=identity(),windows={k:v[0] for k,v in results.items()}),indent=2,allow_nan=False))
