"""Read immutable recordings only. Pass first W36 evidence, second W36 evidence, historical live evidence, then the paced and resident runs."""
from pathlib import Path
import json,sys,hashlib
from analyze import analyze,nums
from history import run
home=Path(__file__).resolve().parent
def load(folder,name):
    return json.loads((folder/(name+'.json')).read_text())
def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def equal(a,b):
    a0=a['before'];b0=b['before'];a1=a['after'];b1=b['after']
    common=set(a['strictEyeIds'])&set(b['strictEyeIds'])
    def paired(g):
        return nums([r['sourceToDisplay'] for r in g['samples'] if r['i']%72 in common])
    return dict(aims=sum(i==j for i,j in zip(a['aims'],b['aims'])),
        poses=sum(i==j for i,j in zip(a['poses'],b['poses'])),prePose=a0['pose']==b0['pose'],
        postPose=a1['pose']==b1['pose'],postDirection=a1['direction']==b1['direction'],
        postState=[k for k in sorted(set(a1)|set(b1)) if k not in ['t','mem','candidate','pose'] and a1.get(k)!=b1.get(k)],
        eyePairs=len(common),sameIDsFrom=paired(a),sameIDsTo=paired(b))
def report(f1,f2,hist,pace=None,resident=None):
    prev={}
    for k in ('A1','B1','B2','A2'):
        g=run(hist/k/'motion.json')
        for m in g['modes']: del m['samples']
        prev[k]=g
    one,two=[load(path,'before') for path in [f1,f2]]
    changes=sorted(k for k in one.keys()|two.keys() if one.get(k)!=two.get(k))
    results={}
    arms=[('A1',f1),('B1',f1),('B2',f2),('C1',f2)]
    extra=[]
    if pace:
        three=load(pace,'before')
        extra=sorted(k for k in two.keys()|three.keys() if two.get(k)!=three.get(k))
        arms.append(('C2',pace))
    diffResident=[]
    if resident:
        four=load(resident,'before')
        diffResident=sorted(k for k in three.keys()|four.keys() if three.get(k)!=four.get(k))
        arms.append(('C3',resident))
    for key,src in arms:
        g=analyze(src,key)
        g['identity']=sha(src/'before.json')
        g['sources']={f:sha(src/f) for f in ['device.py','probe.py','LampMotion.swift','run.py','args.json','identity0.json']}
        g['rawFiles']={f:sha(src/key/f) for f in ['config.json','rig.json','started.json','done.json']}
        for n,m in enumerate(g['modes']):
            for r in [m['before'],m['after']]:
                assert r['first']==(n==0) and r['n']==n
            for item,s in zip(m['inputs'],m['aims']):
                hit=next((r for r in m['samples'] if r['i']%72==item['id']),None)
                item['screen']=hit['sourceToDisplay'] if hit else None
        results[key]=g
    comparisons={l+'-'+r:[equal(x,y) for x,y in zip(results[l]['modes'],results[r]['modes'])] for l,r in [('A1','B1'),('A1','B2'),('B2','C1'),('B1','C1'),('B2','C2'),('C1','C2'),('B2','C3'),('C2','C3')] if r in results}
    for key,pair in comparisons.items():print(key,[{k:v for k,v in r.items() if not isinstance(v,dict)} for r in pair])
    for key,g in results.items():
        for m in g['modes']:
            del m['aims'],m['poses']
    (home/'summary.json').write_text(json.dumps(dict(history=prev,results=results,changes=changes,changesPaced=extra,changesResident=diffResident,comparisons=comparisons),indent=1))
if __name__=='__main__':report(*[Path(p) for p in sys.argv[1:]])
