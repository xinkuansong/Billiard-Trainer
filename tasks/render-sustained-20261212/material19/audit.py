"""Read sealed samples a second way. Check frame pairing against block order."""
from probe import folder,sealed
import json,numpy as np
from remainder import labels,initial
def load(s):return json.loads((folder/(s+'.json')).read_bytes())
def audit(a,b):
    for name,r in [('cloth',a),('other',b)]:
        tags='NPSITBWOFXU' if r['job']==initial else labels
        for pose in ['third','first']:
            s=r[pose]
            samples=json.loads(sealed('Lamps/'+pose+'.json',r['job']))['samples']
            windows=np.array([v['time']for v in samples]).reshape(8,len(tags),16,4)
            bytag={t:[]for t in tags}
            for i,blocks in enumerate(windows):
                flags=set()
                for j,block in enumerate(blocks):
                    idx=4*(i*len(tags)+j)
                    rr=samples[idx:idx+4];t=rr[0]['tag']
                    assert t not in flags
                    flags.add(t)
                    assert all(x['tag']==t and x['block']==j and x['round']==i for x in rr)
                    flat=np.repeat([x['arm']for x in rr],4)
                    elapsed=block[:,1]-block[:,0]
                    assert (elapsed>0).all() and (flat=='A').sum()==(flat==t).sum()==8
                    bytag[t].append(1-elapsed[flat==t].sum()/elapsed[flat=='A'].sum())
                assert flags==set(tags)
            for t,v in bytag.items():
                np.testing.assert_allclose(v,s['timings'][t]['pairs'],atol=1e-12,rtol=0)
            print(name,pose,windows.size//4,'frames verified')
            for t in ('PIS' if name=='cloth' else 'NTBWOFXULV'):
                u=s['timings'][t]
                print(t,'gain/order1/order2/warm/late/dropMin/dropMax',*[round(z*100,2)for z in [u['gain'],*u['order'],u['other'],u['late'],min(u['removeOne']),max(u['removeOne'])]],'p95',*[round(z[1],2)for z in u['pcts']])
if __name__=='__main__':audit(load('cloth'),load('other'))
