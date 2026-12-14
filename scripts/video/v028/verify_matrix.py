"""Reconstruct every grid cell and replay comparison without launching the app."""
import copy
import json
import math as m
import sys
from collections import Counter
from pathlib import Path
from matrix import BLOCKS, archive, classify, ids, read, require, select, sha, D, angle, vector


def projected(r, key, eye):
    # V014 rig heights and vertical FOV, 1920 x 1080, no crop. Aim along each actual shaft.
    h,back,fov = (.18,.9,26) if eye else (1.1,1.65,44)
    c,g = r['C'],r['G']
    ux,uz = r[key]['shaft']
    length = m.dist(c,g)
    pitch = m.atan2(h-D/2 if eye else h, back+length/2 if eye else back)
    f = 540/m.tan(m.radians(fov/2))
    coords = {}
    for k in 'CTGP':
        x,z = vector(c,r[k])
        along = back+x*ux+z*uz
        side = z*ux-x*uz
        down = h-(D/2 if k!='P' else 0)
        depth = along*m.cos(pitch)+down*m.sin(pitch)
        y = down*m.cos(pitch)-along*m.sin(pitch)
        radius = .07 if k=='P' else D/2
        # Conservative pinhole bound using all three dimensions of an enclosing cube.
        px,py = 960+f*side/depth,540+f*y/depth
        margin = f*radius*(1+max(abs(side),abs(y))/depth)/(depth-radius)
        coords[k]=[round(px,2),round(py,2),round(f*radius/depth,2)]
        require(depth>radius and margin<min(px,1920-px,py,1080-py),r['id']+' crop '+k)
    return coords


def verify(folder):
    meta = read(folder/'run.json')
    scan = meta['matrix']['scan']
    manifest = (folder/'sources.sha256').read_bytes()
    require(sha(manifest)==meta['manifestSHA'] and
            sha(manifest+meta['toolchain'].encode())==meta['matrix']['build'],'build manifest')
    stamps = [meta[k] for k in ['seed','resume','matrix']]
    require(len({r['process'] for r in stamps})==3,'test processes')
    require(stamps[0]['sha']==stamps[1]['sha'] and stamps[1]['computed']==0 and stamps[1]['fresh']==175,'resume')
    require(all(r['scan']==scan and r['build']==stamps[0]['build'] for r in stamps),'stale source')
    require(all(s['result']=='Passed' and s['passedTests']==s['totalTestCount']==1 and
                s['failedTests']==s['skippedTests']==0 for s in meta['tests']),'native results')
    for i,part in enumerate(read(folder/'shards.json')):
        expected = sha('/'.join([scan]+ids(BLOCKS[i])).encode())
        require(part['key']==expected and part['computed']==stamps[2]['counts'][i],'shard key')
    data = archive(folder)
    status = {i:classify(r) for i,r in data.items()}
    replay = read(folder/'replay.json')
    require(replay['scan']==scan and replay['build']==stamps[0]['build'] and
            all(r['process']!=replay['process'] for r in stamps),'replay process')
    cases = replay['cases']
    require([r['id'] for r in cases]==select(data) and replay['picksSHA']==sha(json.dumps(select(data)).encode()),'picks')
    for row in cases:
        ident = row['id']
        if ident in data:
            require({k:v for k,v in row.items() if not k.startswith('frames')}==data[ident],ident+' replay fields')
        for k in 'AB':
            f,s = row['frames'+k],row[k]
            require(f['settled'] and f['offset']==s['offset'] and f['shaft']==s['shaft'] and f['direct']==s['direct'],ident+' shaft')
            times = f['eventTimes']
            require(len(times)==len(s['events']) and times==sorted(times) and 0<=times[0]<=times[-1]<=f['duration']+1e-5,ident+' times')
            require(times[next(j for j,v in enumerate(s['events']) if v[0]=='hit')]==s['time'],ident+' first time')
            for name,p in [('cueBall','C'),('object','T')]:
                frames = f[name]
                ts = [v['t'] for v in frames]
                require(ts==sorted(ts) and ts[0]==0 and ts[-1]<=f['duration']+1e-5,ident+' frames')
                require(m.dist(frames[0]['p'][::2],row[p])<1e-6,ident+' origin')
            velocities = [v['v'][::2] for v in f['object'] if v['t']==s['time']]
            require(s.get('targetVelocity') in velocities,ident+' impulse')
    ref = data['60_30_100_20_0_0']['B']
    require(len(replay['frozen'])==3 and replay['frozen'][1]==ref and
            all(s['shaft']==ref['shaft'] and s['offset']==ref['offset'] and s['settled'] for s in replay['frozen']),'frozen shaft')
    require(any(r['A']['direct'] and r['B']['direct'] and abs(r['B']['offset'])>.00001 for r in cases),'both direct')
    return data,status,cases


if __name__=='__main__':
    folder = Path(sys.argv[1])
    data,status,cases = verify(folder)
    print(Counter(status.values()))
    for r in cases:
        print(r['id'],classify(r),r['A']['outcome'],r['B']['outcome'],round(m.degrees(r['B']['offset']),4))
    for tag,mutate in [('scratch',lambda r:r['B'].update(scratch=True)),
                       ('incomplete',lambda r:r['A'].update(settled=False)),
                       ('replay',lambda r:r.update(replay=False)),
                       ('record',lambda r:r['B'].pop('out')),
                       ('hit',lambda r:r['A'].update(first='wrong'))]:
        r = copy.deepcopy(data['60_30_100_20_0_0'])
        mutate(r)
        require(classify(r)[0]=='unknown',tag)
    print('negative controls passed')
