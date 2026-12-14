"""Merge disjoint validation sets. A restored image never counts as a new state."""
from check import checkSource,job
from make import *
rest='c5b187be38c94f79aa94017468beb1c6'
def charts(route):
    assert checkSource()==sealed('main.swift',rest).decode()
    for f in ['poses.bin','slots.bin']+[route+'-'+k+'.surface' for k in ['W','D','pre']]:
        assert sealed(f,job)==sealed(f,rest)
    assert 'Validation Enabled' in sealed(route+'.log',rest).decode()
    result=json.loads(sealed(route+'-remaining.json',rest))
    assert result['hashes']['restored']==result['hashes']['0']
    first=json.loads(sealed(route+'-image.json',job))
    stale=[x for x in result['rows']if x['mode']=='stale']
    assert len(stale)==1 and stale[0]['gt1']>0
    d=dict(control=stale[0],restored=result['hashes'],jobs=[job,rest])
    keys=['changed','peak','proxy','gt001','gt1','maxCode']
    for k,label in enumerate(['first','third']):
        frames={x['frame']:{t:x[t] for t in keys}for x in result['rows'] if x['mode']=='correct' and x['view']==k}
        assert len(frames)==54
        for name,x in first.items():
            if name.startswith(str(k)):
                i=int(name.split('-')[1])
                assert i not in frames
                frames[i]=dict(zip(keys,[x[q]for q in ['n','peak','proxy','over001','over1','codes']]))
        assert sorted(frames)==list(range(60))
        stats={key:(max if key in ['peak','maxCode'] else sum)(x[key] for x in frames.values())for key in keys}
        print(route,label,stats,'proxy fraction %',round(100*stats['proxy']/(60*2360*1640),4))
        d[label]=dict(totals=stats,frames=[frames[i] for i in range(60)])
    return d
if __name__=='__main__':
    out={k:charts(k)for k in ['W30','B3']}
    (here/'quality.json').write_text(json.dumps(out,indent=1,allow_nan=False)+'\n')
