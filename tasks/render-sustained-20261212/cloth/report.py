"""Check the archived states and paired speed. Never pools timings across routes."""
from make import *
def run(job,route):
    src=(old/'report.py').read_text()
    src=src[src.index('def read(p):'):src.index("if __name__")]
    # Camera is fixed so the 24 slot states are the only moving inputs.
    exec(src,globals())
    path=Path('output/local-test-runs')/job/'evidence'
    assert driver()==sealed('main.swift',job).decode()
    assert pack(route)[1]==sealed(route+'-pre.surface',job).decode()
    assert (path/(route+'check.log')).read_text().count('Validation Enabled')>0
    analyze(job,route)
    rec=read(here/(route+'.json'))
    setup=read(path/(route+'time-base.json'))
    check=read(path/(route+'check-base.json'))
    raw=read(path/(route+'.json'))
    assert all(rec['restore'].values())
    assert all(len(set(rec['reference'][i:i+12]))==12 for i in (0,12))
    edits=np.load(path/(route+'-edits.npz'))
    sample=np.load(path/(route+'-check.npz'))
    same={k:np.array_equal(edits[k],sample[k]) for k in sample.files}
    out=dict(prepare=setup,checkMatch=check['sha']==setup['sha'],sameEdits=same,metrics={})
    rows=raw['rows']
    cold=setup['gpu'][0]
    warm=float(np.median(setup['gpu'][1:]))
    print(route,'prepare',setup['hits'],setup['size'],cold,warm,out['checkMatch'],sum(same.values()))
    for arm in 'FDS':
        for h,name in enumerate(['five','three']):
            g=rec['arms'][arm][name]
            savings=[];base=[]
            for r in range(12):
                t=[p for p in rows if p['segment']==h and p['round']==r]
                j=[p['tag'] for p in t].index(arm)
                ref=.5*(np.mean(t[j-1]['gpu'])+np.mean(t[j+1]['gpu']))
                base.append(ref)
                savings.append(ref-np.mean(t[j]['gpu']))
            saved=float(np.median(savings))
            frames=rec['arms'][arm]['frames'][h*12:h*12+12]
            m=dict(speedPass=bool(g['gain']>g['threshold'] and min(g['direction'])>0 and g['gpu'][arm][1]<=g['gpu']['W'][1]),
                   savedMs=saved,peak=max(f['peak'] for f in frames),proxy=max(f['codes'] for f in frames),
                   over1=sum(f['gt1'] for f in frames),changed=sum(f['changed'] for f in frames),
                   warmFrames=int(warm//saved)+1 if saved>0 else None,coldFrames=int(cold//saved)+1 if saved>0 else None,
                   net12=float(np.median((np.array(savings)-warm/12)/np.array(base))))
            out['metrics'][arm+name]=m
            print(arm,name,round(saved,4),m['warmFrames'],round(m['net12']*100,2),m['speedPass'],m['proxy'],m['over1'])
    (here/(route+'-cost.json')).write_text(json.dumps(out,indent=1,allow_nan=False)+'\n')
if __name__=='__main__':
    for route in sys.argv[2:] or ('W30','B3'):run(sys.argv[1],route)
