"""Evaluate acquisition overlap only. Read finished runs from the rendering research; never launch or modify them."""
from pathlib import Path
import sys,json,hashlib,statistics
def load(path):return json.loads(path.read_text())
def measure(root):
    out={'directory':str(root),'runs':{},'pairs':{}}
    original={}
    for key in ['A1','B1','B2','A2']:
        d=root/key
        if not (d/'motion.json').is_file():continue
        status=load(d/'done.json')
        assert status['pid']==load(root/(key+'-launch.json'))['result']['process']['processIdentifier']==load(d/'started.json')['pid']
        assert status['status']=='complete'
        assert load(d/'rig.json')['baseline']==(key[0]=='A')
        config=load(d/'config.json')
        ev=load(d/'motion.json')['events']
        view=[r for r in ev if r['k']=='get']
        assert all(not r['custom'] and (r['w'],r['h'],r['format'])==(2360,1640,81) for r in view)
        assert config['aa']==2 and config['app']==0
        plan=load(d/'shader.json')
        entry=dict(pid=status['pid'],charging=config['charging'],thermal=config['thermal'],sha=hashlib.sha256((d/'motion.json').read_bytes()).hexdigest(),modes=[])
        for n in (0,1):
            rows=[r for r in ev if r['k']=='input' and r['n']==n]
            assert [r['i'] for r in rows]==list(range(n*72,n*72+72)) and all(r['enabled'] for r in rows)
            states=[r for r in ev if r['k'] in ['before','after'] and r['n']==n]
            assert len(states)==2 and all(r['shaderOK'] and r['foreground'] and r['inWindow'] and r['visible'] and r['first']==(n==0) and set(r['surfaces'])=={plan[key[0]]} for r in states)
            original[key,n]=(rows,states)
            rel=next(r['t'] for r in ev if r['k']=='release' and r['n']==n)
            # The other session covers interval union. Test a different question:
            # if the API starts during acquisition, how often does it outlast that acquisition?
            joined=[]
            for x in rows:
                hits=[v for v in view if v['t']<=x['start']<v['end']]
                assert len(hits)<=1
                if not hits:continue
                v=hits[0]
                joined.append(dict(input=x['i']%72+1,leftMs=1000*(v['end']-x['start']),callMs=1000*(x['end']-x['start']),
                                   durationMs=1000*(v['end']-v['t']),cpuMs=x['cpu'],returnedAfter=x['end']>=v['end']))
            long=[a for a in joined if a['leftMs']>1 and a['durationMs']>5]
            entry['modes'].append(dict(totalMs=1000*(rel-rows[0]['wake']),during=len(joined),
                after=sum(r['returnedAfter'] for r in joined),long=len(long),longAfter=sum(r['returnedAfter'] for r in long),
                leftMedian=statistics.median([r['leftMs'] for r in long]) if long else 0,perInput=joined))
        out['runs'][key]=entry
    for i in '12':
        a,b='A'+i,'B'+i
        if a not in out['runs'] or b not in out['runs']:continue
        out['pairs'][i]=[]
        for n in (0,1):
            (x,u),(y,v)=original[a,n],original[b,n]
            comp={k:sum(f[k]==g[k] for f,g in zip(x,y)) for k in ('delta','aim','pose')}
            comp['beforeDiff']=[k for k in ['pose','balls','paths','pathXYZ','lines','pending','first','detail','hdr','exposure','stick'] if u[0][k]!=v[0][k]]
            comp['afterDiff']=[k for k in ['pose','balls','paths','pathXYZ','lines','pending','first','detail','hdr','exposure','stick'] if u[1][k]!=v[1][k]]
            out['pairs'][i].append(comp)
            print(a,b,n,comp)
    for k,v in out['runs'].items():
        for n,row in enumerate(v['modes']): print(k,n,v['charging'],v['thermal'],[round(x,2) for y,x in row.items() if y!='perInput'])
    return out
if __name__=='__main__':
    out=measure(Path(sys.argv[1]))
    if len(out['runs'])==4:(Path(__file__).parent/'cloth.json').write_text(json.dumps(out,indent=1))
