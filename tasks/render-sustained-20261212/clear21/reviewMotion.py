"""Independent offline R21-02 check. Does not call the device reducer."""
from pathlib import Path
import hashlib,sys,json,zlib
import numpy as np
if not __debug__: raise ValueError('assertions required')
here=Path(__file__).resolve().parent
sha=lambda b:hashlib.sha256(b).hexdigest()
def review(job):
    root=Path('output/local-test-runs')/job
    digests=json.loads((root/'run.json').read_bytes())['evidence_sha256']
    def get(k):
        data=(root/'evidence'/k).read_bytes()
        assert sha(data)==digests[k]
        return data
    def data(k):return json.loads(get(k+'.json'))
    pid=data('launch')['result']['process']['processIdentifier']
    def lamp(k):
        obj=data('Lamps/'+k)
        assert pid==obj['pid']
        return obj
    assert lamp('done')['status']=='complete' and b'uninstalled' in get('remove.txt')
    assert b'com.youbilliards.cuephys ' in get('after.txt') and b'lampcheck1212' not in get('after.txt')
    x=json.loads(get('ResponseProbe.bin'))
    mode=x['mode']
    for f,h in json.loads((here/'prepared21.json').read_bytes())[mode].items():assert sha(get(f))==h
    s=lamp('scene21')
    assert [s[k] for k in ('w','h','samples','format')]==[1640,2360,4,81]
    assert s['sha']==sha(x['shaders']['N'].encode()) and s['mode']==mode
    m=lamp('images')
    a=lamp('result')
    assert m['hashes']==a['hashes'] and len(m['frames'])==48
    diff=[]
    pictures=[]
    movie=[e['id'] for e in x['frames']]
    assert len(movie)==len(set(movie))==8
    bits=lambda a:np.array(a,'<u4').view('<f4')
    for i,f in enumerate(x['frames']):
        marks={e['stage']:e for e in m['frames'] if e['id']==f['id']}
        assert set(marks)=={'A','N','M','B','restored','final'}
        for k,r in marks.items():
            assert r['hash']==m['hashes'][k+'-'+str(f['id'])]
            assert r['projection']==s['projection'] and min(r['errors'])<1
            assert np.max(abs(bits(r['pose'])-bits(f['camera'])))<.000005
            expected=np.array([f['values'][x['keys'].index(key)] for key in s['keys']])
            assert np.max(abs(expected.flatten()-r['slots']))<.000005
        assert len({marks[k]['hash'] for k in ['A','N','restored','final']})==1
        def img(k):
            raw=zlib.decompress(get('Lamps/'+k+'-'+str(f['id'])+'.deflate'),-15)
            assert sha(raw)==marks[k]['hash']
            return np.frombuffer(raw,'u1').reshape(-1,4)
        ref=img('A')
        d=img('B').astype('i2')-ref
        tag=img('M').astype('i2')
        valid=abs(tag[:,:3]-ref[:,:3]).max(1)>32
        blue,green,red,_=tag.T
        n64=int((valid&(np.minimum(blue,red)-green>64)).sum())
        n8=int((valid&(green-np.maximum(blue,red)>64)).sum())
        assert not d[:,3].any() and n64>0 and n8>0
        change=np.flatnonzero(d.any(1))
        diff.append({int(j):tuple(map(int,d[j])) for j in change})
        pictures.append(dict(id=f['id'],marker64=n64,marker8=n8,changed=len(change),peak=int(abs(d).max())))
    keys=set.union(*(set(t) for t in diff))
    repeated=[]
    for k in sorted(keys):
        hits=[r for r,v in enumerate(diff) if k in v]
        if len(hits)>1:
            repeated.append(dict(x=k%1640,y=k//1640,frames=hits,delta=[diff[r][k] for r in hits]))
    adjacent=[len(v.keys()&u.keys()) for v,u in zip(diff,diff[1:])]
    rows=a['samples']
    assert len(rows)==64
    times=np.array([r['time'] for r in rows])
    assert times.shape==(64,8,5)
    gs,ge,issue,done,entry=times.reshape(-1,5).T
    assert np.all((entry<=issue)&(issue<=gs)&(gs<ge)&(ge<=done)) and np.all(done[:-1]<=entry[1:])
    gpu=(ge-gs)*1000
    started=lamp('started')['time']
    groups=[]
    for j,row in enumerate(rows):
        assert row['round']==j//8 and row['side']==j%4 and row['ids']==movie
        groups.extend([(row['round'],row['pair']+row['arm'],k,j>0 and rows[j-1]['arm']!=row['arm']) for k in range(8)])
    rnd,arms,idx,switched=map(np.array,zip(*groups))
    def dist(y):
        if len(y)==0:return None
        return [int(len(y)),float(np.median(y)),float(np.sort(y)[int(np.ceil(len(y)*.95))-1]),int((y>30).sum())]
    sections={}
    for name,sel in [('all',rnd>=0),('first6',rnd<6),('last2',rnd>=6)]:
        sections[name]={}
        for tag in ['B','N']:
            base=sel&(arms==tag+'A')
            cand=sel&(arms==tag+tag)
            delta=[]
            sign=[]
            for i in np.unique(rnd[sel]):
                assert (base&(rnd==i)).sum()==(cand&(rnd==i)).sum()==16
                order=''.join(r['arm'] for r in rows if r['round']==i and r['pair']==tag)
                assert order in ('A'+tag*2+'A',tag+'AA'+tag)
                sign.append(order[0]=='A')
                delta.append(100*(1-gpu[cand&(rnd==i)].sum()/gpu[base&(rnd==i)].sum()))
            def arm(mask):
                p=dist(gpu[mask])[2]
                return dict(all=dist(gpu[mask]),first=dist(gpu[mask&(idx==0)]),
                    afterSwitch=dist(gpu[mask&(idx==0)&switched]),rest=dist(gpu[mask&(idx>0)]),
                    sameMaterialRest=dist(gpu[mask&(idx>0)&~switched]),
                    p95OrAbove=np.flatnonzero(mask&(gpu>=p)).tolist(),
                    cpuToRender=dist(1000*(issue-entry)[mask]),wall=dist(1000*(done-entry)[mask]))
            sections[name][tag]=dict(reference=arm(base),candidate=arm(cand),roundPct=delta,
                medianPct=float(np.median(delta)),driftPct=float(np.median(np.abs(delta))),
                orderPct=[float(np.median(np.array(delta)[np.array(sign)==q])) for q in [True,False]])
    assert abs(sections['all']['B']['medianPct']-data('summary21')['timing']['B']['pairedPct'])<1e-7
    out=dict(job=job,pid=pid,mode=mode,pictures=pictures,coordinates=len(keys),adjacent=adjacent,repeated=repeated,
            thermal=sorted(set(row['thermal'] for row in rows)),sections=sections,
            startsAfterLaunch=(gs[::64]-started).tolist(),startsAfterGPU=(gs[::64]-gs[0]).tolist(),
            gpuSeconds=float(ge[-1]-gs[0]),packetMedian=np.median(gpu.reshape(64,8),1).tolist())
    (here/('review-'+mode+'.json')).write_text(json.dumps(out,indent=2)+'\n')
    print(mode,pid,len(keys),adjacent,len(repeated),sum(len(r['frames'])==8 for r in repeated),len([r for r in repeated if len(set(r['delta']))>1]))
    for name,d in sections.items():
        print(name)
        for tag,t in d.items():
            print(tag,'pair/drift',round(t['medianPct'],3),round(t['driftPct'],3))
            for side in ('reference','candidate'):
                print(*(str([round(y,3) for y in (t[side][k] or [])]) for k in ['all','afterSwitch','rest']))
if __name__=='__main__':review(sys.argv[1])
