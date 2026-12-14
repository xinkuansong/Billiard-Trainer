"""Read-only validation of the material binding and the native research table."""
from pathlib import Path
import sys
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/'workload'))
from report12 import read, source, np, json

def publish(job):
    p=source(job)
    v=source('204f0d48e17b4a44b02bbed3553b3f94')
    assert (v/'s14-binding14.metal').read_bytes()==(p/'s14-binding14.metal').read_bytes()==(here/'binding14.metal').read_bytes()
    assert (v/'s14-binding14.swift').read_bytes()==(p/'s14-binding14.swift').read_bytes()==(here/'binding14.swift').read_bytes()
    assert (v/'validate.log').read_text().lower().count('validation enabled')==8
    b=read(v/'bind.json')
    for k,r in b.items():
        print(k,r['pbr'])
        assert r['coverage']['peak']==0
    x=read(p/'table14.json')
    assert x['stream']==read(here/'shading14.json')['input']
    assert len(x['rows'])==96 and all(len(r['gpu'])==len(r['cpu'])==12 and min(r['gpu'])>0 and r['thermal']<2 for r in x['rows'])
    visual=read(p/'visual.json')
    assert len(visual)==24
    out=dict(job=job,binding=v.parent.name,device=x['device'],material=b,frames=visual,hashes=x['hashes'],
             restore={k:x['hashes'][k+'0']==x['hashes'][k+'restore'] for k in 'WP'},
             loads=read(p/'cpu.json')[-3:],segments={})
    assert all(c<750 and n==0 for c,n in out['loads'])
    print('restore',out['restore'],'max',[(k,max(r[k]for r in visual))for k in ['peak','changed','over01','over05','alpha','temp']if k!='temp'],
          'temporal',max(r['temp'] or 0 for r in visual))
    for segment in [0,1]:
        gains=[];noise=[];sample={k:[] for k in 'WP'};cpu={k:[] for k in 'WP'}
        for i in range(12):
            rows=[r for r in x['rows'] if r['round']==i and r['segment']==segment]
            assert ''.join(r['tag'] for r in rows)==('WWPW' if i%2==0 else 'WPWW')
            a=np.array([np.mean(r['gpu']) for r in rows])
            j=2-i%2
            gains.append(1-2*a[j]/(a[j-1]+a[j+1]))
            if j==2:noise.append(abs(1-a[1]/a[0]))
            else:noise.append(abs(1-a[3]/a[2]))
            for r in rows:
                sample[r['tag']].extend(r['gpu'])
                cpu[r['tag']].extend(r['cpu'])
        summary=lambda d:{k:np.percentile(v,[50,95]).tolist() for k,v in d.items()}
        s=dict(gain=np.median(gains),order=[np.median(gains[p::2])for p in range(2)],wins=sum(int(v>0)for v in gains),
               noise=np.median(noise),threshold=max(.05,np.median(noise)*2),gpu=summary(sample),encode=summary(cpu),pairs=gains,ww=noise)
        out['segments'][('five','three')[segment]]=s
        print(segment,s['gain'],s['order'],s['wins'],s['threshold'],s['gpu'])
    (here/'table14.json').write_text(json.dumps(out,allow_nan=False,indent=1)+'\n')

if __name__=='__main__':publish(sys.argv[1])
